create table if not exists public.legal_table (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  document_type text not null,
  document_version text not null,
  accepted_at timestamptz not null,
  unique (user_id, document_type, document_version)
);

alter table public.legal_table enable row level security;
grant select, insert on public.legal_table to authenticated;

create policy "Read own legal receipts"
  on public.legal_table for select to authenticated
  using ((select auth.uid()) = user_id);

create policy "Insert own legal receipts"
  on public.legal_table for insert to authenticated
  with check ((select auth.uid()) = user_id);
