// Conditional on U-7/T-5. The explicit flag defaults to disabled.
const table = "/rest/v1/account_deletion_receipts";
const receiptFormat = /^[a-f0-9]{64}$/;
const uuidFormat = /^[a-f0-9]{8}(?:-[a-f0-9]{4}){3}-[a-f0-9]{12}$/i;
const replies = {
  confirmed: () => reply(200, "confirmed"),
  pending: () => reply(202, "pending"),
  rejected: () => reply(403, "rejected"),
  unavailable: () => reply(503, "unavailable"),
};

function reply(status: number, result: string): Response {
  return Response.json({ result }, {
    status,
    headers: { "Cache-Control": "no-store" },
  });
}

function config() {
  const url = Deno.env.get("SUPABASE_URL");
  const publicKey = Deno.env.get("SUPABASE_ANON_KEY");
  const adminKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!url || !publicKey || !adminKey) throw new Error("Missing configuration");
  return { url, publicKey, adminKey };
}

function request(path: string, key: string, body?: unknown, options: {
  bearer?: string;
  method?: string;
  prefer?: string;
} = {}) {
  return fetch(config().url + path, {
    method: options.method ?? "GET",
    headers: {
      "apikey": key,
      "Authorization": "Bearer " + (options.bearer ?? key),
      "Content-Type": "application/json",
      ...(options.prefer ? { Prefer: options.prefer } : {}),
    },
    body: body === undefined ? undefined : JSON.stringify(body),
    signal: AbortSignal.timeout(8000),
  });
}

async function hashReceipt(receipt: string): Promise<string> {
  const digest = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(receipt));
  return Array.from(new Uint8Array(digest), (byte) => byte.toString(16).padStart(2, "0")).join("");
}

function receiptPath(hash: string): string {
  return table + "?receipt_hash=eq." + hash;
}

async function confirm(hash: string): Promise<Response> {
  const result = await request(receiptPath(hash), config().adminKey, {
    account_id: null, confirmed: true,
  }, { method: "PATCH" });
  return result.ok ? replies.confirmed() : replies.pending();
}

async function status(hash: string): Promise<Response> {
  const result = await request(receiptPath(hash), config().adminKey);
  if (!result.ok) return replies.unavailable();
  const [receipt] = await result.json();
  if (!receipt || Date.parse(receipt.expires_at) <= Date.now()) return reply(404, "unknown");
  if (receipt.confirmed === true) return replies.confirmed();

  const accountId = receipt.account_id;
  if (typeof accountId !== "string" || !uuidFormat.test(accountId)) return replies.unavailable();
  const user = await request("/auth/v1/admin/users/" + accountId, config().adminKey);
  if (await userIsMissing(user)) return confirm(hash);
  return user.ok ? replies.pending() : replies.unavailable();
}

async function userIsMissing(response: Response): Promise<boolean> {
  if (response.status !== 404) return false;
  const error = await response.json();
  return error.error_code === "user_not_found" || error.code === "user_not_found";
}

async function caller(bearer: string) {
  const verified = await request("/auth/v1/user", config().publicKey, undefined, { bearer });
  if (verified.status >= 500) throw new Error("Verification unavailable");
  if (!verified.ok) return null;
  const user = await verified.json();
  if (typeof user.id !== "string" || !uuidFormat.test(user.id) || typeof user.email !== "string") {
    return null;
  }
  return { id: user.id as string, email: user.email as string };
}

async function reauthenticate(user: { id: string; email: string }, password: string) {
  const proof = await request("/auth/v1/token?grant_type=password", config().publicKey, {
    email: user.email, password,
  }, { method: "POST" });
  if (proof.status >= 500) throw new Error("Identity verification unavailable");
  if (!proof.ok) return null;
  const session = await proof.json();
  if (session.user?.id !== user.id || typeof session.access_token !== "string") return null;
  return session.access_token as string;
}

async function reserve(hash: string, accountId: string): Promise<boolean> {
  const result = await request(table + "?on_conflict=receipt_hash", config().adminKey, {
    receipt_hash: hash, account_id: accountId,
  }, { method: "POST", prefer: "resolution=ignore-duplicates,return=representation" });
  if (!result.ok) throw new Error("Receipt reservation unavailable");
  const [inserted] = await result.json();
  if (inserted) return inserted.account_id === accountId;
  const existing = await request(receiptPath(hash), config().adminKey);
  if (!existing.ok) throw new Error("Receipt lookup unavailable");
  const [receipt] = await existing.json();
  return receipt?.account_id === accountId && Date.parse(receipt.expires_at) > Date.now();
}

async function removeAccount(req: Request, hash: string, password: string): Promise<Response> {
  const authorization = req.headers.get("Authorization") ?? "";
  const match = /^Bearer ([A-Za-z0-9_.-]+)$/i.exec(authorization);
  if (!match) return replies.rejected();
  const user = await caller(match[1]);
  if (!user) return replies.rejected();
  const freshToken = await reauthenticate(user, password);
  if (!freshToken) return replies.rejected();

  try {
    if (!await reserve(hash, user.id)) return replies.rejected();
    const deleted = await request("/auth/v1/admin/users/" + user.id, config().adminKey, {
      should_soft_delete: false,
    }, { method: "DELETE" });
    if (deleted.ok || await userIsMissing(deleted)) return confirm(hash);
    return replies.pending();
  } finally {
    // A password verification creates its own session. Make a best-effort
    // attempt to revoke it even when deletion fails.
    try {
      await request("/auth/v1/logout?scope=local", config().publicKey, undefined, {
        bearer: freshToken, method: "POST",
      });
    } catch (_) {
      // Never log tokens or credentials. The new token is never returned.
    }
  }
}

async function boundedBody(req: Request): Promise<Record<string, unknown> | null> {
  if (!req.body) return null;
  const reader = req.body.getReader();
  const decoder = new TextDecoder();
  let bytes = 0;
  let text = "";
  try {
    while (true) {
      const { done, value } = await reader.read();
      if (done) break;
      bytes += value.byteLength;
      if (bytes > 4096) {
        await reader.cancel();
        return null;
      }
      text += decoder.decode(value, { stream: true });
    }
    const value = JSON.parse(text + decoder.decode());
    return value && typeof value === "object" && !Array.isArray(value) ? value : null;
  } catch (_) {
    return null;
  } finally {
    reader.releaseLock();
  }
}

Deno.serve(async (req) => {
  if (Deno.env.get("REP_RANK_ACCOUNT_DELETION_ENABLED") !== "true") return reply(404, "disabled");
  if (req.method !== "POST" || new URL(req.url).search) return reply(400, "invalid");
  const body = await boundedBody(req);
  if (!body || typeof body.receipt !== "string" || !receiptFormat.test(body.receipt)) {
    return reply(400, "invalid");
  }
  const hash = await hashReceipt(body.receipt);
  try {
    if (body.action === "status" && Object.keys(body).length === 2) return await status(hash);
    if (body.action === "delete" && Object.keys(body).length === 4 &&
        body.confirmation === "DELETE" && typeof body.password === "string" &&
        body.password.length > 0 && body.password.length <= 1024) {
      return await removeAccount(req, hash, body.password);
    }
    return reply(400, "invalid");
  } catch (_) {
    return replies.unavailable();
  }
});
