-- A receipt permits status recovery after Auth has removed the caller's account.
-- The endpoint only stores a hash and releases no identity or account data.
create table public.account_deletion_receipts (
  receipt_hash text primary key check (receipt_hash ~ '^[a-f0-9]{64}$'),
  account_id uuid,
  confirmed boolean not null default false,
  expires_at timestamptz not null default (now() + interval '7 days'),
  check (confirmed = (account_id is null))
);

alter table public.account_deletion_receipts enable row level security;
revoke all on public.account_deletion_receipts from public, anon, authenticated;
grant select, insert, update, delete on public.account_deletion_receipts to service_role;
