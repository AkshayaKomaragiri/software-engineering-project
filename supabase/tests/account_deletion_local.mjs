import assert from "node:assert/strict";
import { execFileSync } from "node:child_process";
import { createHash, randomBytes } from "node:crypto";
import { test } from "node:test";

const api = "http://127.0.0.1:55321";
const publicKey = process.env.REP_RANK_PROVIDER_PUBLIC_KEY;
const database = "supabase_db_rep-rank-verify-dbda7af";
const password = "Local-" + randomBytes(24).toString("hex");
const unique = randomBytes(10).toString("hex");

const receipt = () => randomBytes(32).toString("hex");
const uuid = /^[a-f0-9]{8}(?:-[a-f0-9]{4}){3}-[a-f0-9]{12}$/i;
const target = "/functions/v1/delete-my-account";

async function call(path, { token, method = "GET", body } = {}) {
  return fetch(api + path, {
    method,
    headers: {
      apikey: publicKey,
      ...(token ? { Authorization: "Bearer " + token } : {}),
      ...(body === undefined ? {} : {
        "Content-Type": "application/json",
        Prefer: "return=representation",
      }),
    },
    body: body === undefined ? undefined : JSON.stringify(body),
    signal: AbortSignal.timeout(45_000),
  });
}

function sql(query) {
  return execFileSync("docker", ["exec", database, "psql", "-X", "-At",
    "-v", "ON_ERROR_STOP=1", "-U", "postgres", "-d", "postgres", "-c", query],
  { encoding: "utf8", timeout: 10_000 }).trim();
}

async function signup(tag) {
  const response = await call("/auth/v1/signup", {
    method: "POST",
    body: { email: "rr-delete-" + unique + "-" + tag + "@example.com", password },
  });
  assert.equal(response.status, 200, "local fixture signup");
  const session = await response.json();
  assert.ok(uuid.test(session.user?.id), "generated account UUID");
  assert.ok(typeof session.access_token === "string", "fixture has ordinary token");
  return { id: session.user.id, access: session.access_token, refresh: session.refresh_token };
}

async function insert(table, token, body) {
  const response = await call("/rest/v1/" + table, { token, method: "POST", body });
  assert.equal(response.status, 201, "owner can insert " + table);
  return (await response.json())[0];
}

async function seed(account, exercise) {
  await insert("workout_goal", account.access, { user_id: account.id, workout_goal: 4 });
  const session = await insert("workout_sessions", account.access, { user_id: account.id });
  const log = await insert("exercise_log", account.access, {
    session_id: session.session_id, exercise_id: exercise,
  });
  const set = await insert("set_log", account.access, {
    exercise_log_id: log.exercise_log_id, weight: 100, repetitions: 5,
  });
  for (const id of [session.session_id, log.exercise_log_id, set.set_log_id]) assert.ok(uuid.test(id));
  return { session: session.session_id, log: log.exercise_log_id, set: set.set_log_id };
}

function deletion(token, body) {
  return call(target, { token, body, method: "POST" });
}

async function expectResult(response, status, result) {
  assert.equal(response.status, status);
  assert.equal((await response.json()).result, result);
}

function counts(account, tree) {
  return sql(`select
    (select count(*) from auth.users where id = '${account.id}'),
    (select count(*) from public.profiles where user_id = '${account.id}'),
    (select count(*) from public.workout_goal where user_id = '${account.id}'),
    (select count(*) from public.workout_sessions where session_id = '${tree.session}'),
    (select count(*) from public.exercise_log where exercise_log_id = '${tree.log}'),
    (select count(*) from public.set_log where set_log_id = '${tree.set}');`);
}

test("local account deletion endpoint", async (t) => {
  assert.ok(publicKey, "load only the disposable stack's public key");
  assert.equal(sql("select current_database()"), "postgres", "fixed local container");
  const a = await signup("a");
  const b = await signup("b");
  const exercise = sql("insert into public.exercises (exercise_name) values ('Deletion Fixture') returning exercise_id;");
  const exerciseId = exercise.split(/\r?\n/)[0];
  assert.ok(uuid.test(exerciseId));
  const treeA = await seed(a, exerciseId);
  const treeB = await seed(b, exerciseId);
  const cap = receipt();
  const input = { action: "delete", confirmation: "DELETE", password, receipt: cap };

  await t.test("confirmation, identity proof and caller-only request shape", async () => {
    await expectResult(await deletion(undefined, input), 403, "rejected");
    await expectResult(await deletion("invalid.fixture.bearer", input), 403, "rejected");
    await expectResult(await deletion(a.access, { ...input, password: "incorrect-fixture" }), 403, "rejected");
    await expectResult(await deletion(a.access, { ...input, confirmation: "cancel" }), 400, "invalid");
    await expectResult(await deletion(a.access, { ...input, userId: b.id }), 400, "invalid");
    const urlTarget = await call(target + "?userId=" + b.id, {
      token: a.access, body: input, method: "POST",
    });
    await expectResult(urlTarget, 400, "invalid");
    assert.equal(counts(a, treeA), "1|1|1|1|1|1");
    assert.equal(counts(b, treeB), "1|1|1|1|1|1");
  });

  await t.test("verified caller hard deletion cascades, leaves other account and catalog", async () => {
    await expectResult(await deletion(a.access, input), 200, "confirmed");
    assert.equal(counts(a, treeA), "0|0|0|0|0|0");
    assert.equal(counts(b, treeB), "1|1|1|1|1|1");
    assert.equal(sql("select count(*) from public.exercises where exercise_id = '" + exerciseId + "'"), "1");
    assert.equal(sql("select count(*) from auth.sessions where user_id = '" + a.id + "'"), "0");
  });

  await t.test("receipt recovers a lost acknowledgment without exposing or changing identity", async () => {
    await expectResult(await deletion(undefined, { action: "status", receipt: cap }), 200, "confirmed");
    await expectResult(await deletion(undefined, { action: "status", receipt: receipt() }), 404, "unknown");
    await expectResult(await deletion(b.access, input), 403, "rejected");
    const clientTable = await call("/rest/v1/account_deletion_receipts?select=*", { token: b.access });
    assert.equal(clientTable.ok, false, "ordinary role cannot read deletion journal");
    assert.equal(counts(b, treeB), "1|1|1|1|1|1");
  });

  await t.test("pending reservation reconciles only after Auth proves the user is absent", async () => {
    const pending = receipt();
    const hash = createHash("sha256").update(pending).digest("hex");
    const add = (accountId) => sql(`insert into public.account_deletion_receipts
      (receipt_hash, account_id) values ('${hash}', '${accountId}');`);
    add(a.id);
    await expectResult(await deletion(undefined, { action: "status", receipt: pending }), 200, "confirmed");

    const existing = receipt();
    const existingHash = createHash("sha256").update(existing).digest("hex");
    sql(`insert into public.account_deletion_receipts (receipt_hash, account_id)
      values ('${existingHash}', '${b.id}');`);
    await expectResult(await deletion(undefined, { action: "status", receipt: existing }), 202, "pending");
    assert.equal(counts(b, treeB), "1|1|1|1|1|1");
  });

  await t.test("pre-deletion token and refresh cannot regain private access", async () => {
    const stale = await call("/auth/v1/user", { token: a.access });
    assert.equal(stale.ok, false);
    const refreshed = await call("/auth/v1/token?grant_type=refresh_token", {
      method: "POST", body: { refresh_token: a.refresh },
    });
    assert.equal(refreshed.ok, false);
    const read = await call("/rest/v1/workout_sessions?select=session_id", { token: a.access });
    if (read.ok) assert.deepEqual(await read.json(), []);
    else assert.ok([401, 403].includes(read.status), "stale token rejected");
    const recreate = await call("/rest/v1/workout_sessions", {
      token: a.access, method: "POST", body: { user_id: a.id },
    });
    assert.equal(recreate.ok, false, "stale token cannot recreate private workout");
    const bRead = await call("/rest/v1/workout_sessions?select=session_id", { token: b.access });
    assert.equal(bRead.status, 200, "B still has authorized access");
    const rows = await bRead.json();
    assert.ok(rows.some((row) => row.session_id === treeB.session));
  });
});
