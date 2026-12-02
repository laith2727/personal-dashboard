-- Konto der App mit Gerätespeicher: nur Einstellungen (Speicherort, öffentliche Kennungen der eigenen Zugänge).
-- Die Daten selbst liegen beim Nutzer (Gerät und eigenes Google Drive).
create table if not exists public.konto_daten (
  user_id uuid primary key default auth.uid() references auth.users(id) on delete cascade,
  daten jsonb not null default '{}'::jsonb,
  updated_at timestamptz not null default now()
);
alter table public.konto_daten enable row level security;
drop policy if exists "own" on public.konto_daten;
create policy "own" on public.konto_daten for all
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
