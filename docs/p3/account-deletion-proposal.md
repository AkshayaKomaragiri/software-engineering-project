# Account deletion proposal

**Decision pending.** U-7 proposes privacy acceptance with deletion contingent on readiness. T-5 leaves the deletion mechanism open and proposes a PostgreSQL function as one option. This document proposes an authenticated backend handler and leaves both team decisions open.

## Backend contract

Use a dedicated Supabase Edge Function with a privileged Auth Admin client held exclusively in backend configuration. Expose one authenticated operation such as `POST /delete-my-account`. Require recent reauthentication for a high-impact action. Verify the fresh, caller-supplied provider session with Supabase Auth and derive the UUID from the verified user object. Reject any body fields that select a user or change execution scope. Apply rate limiting and keep audit metadata free of credentials, JWTs, private workout values and email addresses.

The client uses its own ordinary bearer token. Public and authenticated database roles need no new delete permission over `auth.users`. The backend Admin client gets only the permissions required by the selected Supabase deployment mechanism. Keep its administrative credential outside Flutter, build defines and test devices. Do not expose an unrestricted service-role proxy. If the team selects T-5’s SQL alternative, use a reviewed definer function with a restricted search path, fully qualified relations, a verified caller UUID, explicit execute grants, and an audited ownership role. Approve only one mechanism.

Use a hard Auth Admin deletion. The actual foreign keys cascade from `auth.users` to `profiles`, then down to `workout_goal` and `workout_sessions`, `exercise_log`, and `set_log`. The shared catalog remains. Verify deployed foreign keys and any extra storage dependencies before enabling the operation. Revoke usable sessions under the Auth provider’s supported behavior. A previously issued access token may otherwise remain valid until expiry. Verify that removed-account tokens cannot read or recreate private rows after deletion before enabling the feature.

## Device sequencing and retries

1. Record a durable local pending-deletion marker scoped to project and account UUID. Close private routes and reject new writes. Stop sync, cancel retry timers and await in-flight jobs. Close SQLite and clear in-memory private state before submitting the backend request.
2. Submit authenticated deletion only after the user explicitly confirms and reauthenticates. On a definite rejection, preserve the account’s local data and allow recovery. On timeout or uncertain completion, keep the scope locked and the marker intact. Retry only with authorized proof or a backend receipt bound to this operation and identity. An expired token or generic 401 by itself is insufficient proof of deletion.
3. After authoritative confirmation, delete only the account-scoped SQLite file and its companion files through the storage owner’s API. Remove privacy receipts for that project/account, clear local session persistence, and complete logout. If local cleanup fails, retain the marker and retry local cleanup on restart. Keep other accounts’ local files and receipts intact.
4. Decide separately how to handle offline copies on other devices, backups, and any privacy retention claims. This client cannot erase a disconnected device’s copy. Revocation and an integrated cleanup policy are release prerequisites.

## Acceptance and security checks

- Anonymous, expired and malformed tokens are denied. A verified user cannot supply B’s UUID in the body or path, and even an authenticated request invoking deletion affects only the verified caller.
- On an isolated stack, create disposable A and B with sessions, profiles, goals, and workout trees. Delete A, verify full target cascade, verify B’s data and the catalog remain, and assert that A’s old token cannot reopen or recreate private data.
- Simulate concurrent logout, account switch, pending sync, backend failure, lost acknowledgment, restart before SQLite deletion, and a filesystem deletion failure. Verify that pending deletion prevents new work, retry is safe, and B’s local file and policy receipt remain.
- A conditional implementation and disposable verification are recorded in [implementation and verification](account-deletion-implementation.md). No production deployment or real-account deletion was performed. Gate implementation on U-7/T-5 approval, final privacy text, and the sync and storage owners’ cleanup contracts.
