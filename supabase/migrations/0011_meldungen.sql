-- Fehlermeldungen und Wünsche aus der App. Geschrieben wird nur über die Funktion `melden` (mit Tagesgrenze).
create table if not exists public.meldungen (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  art text not null check (art in ('fehler', 'wunsch')),
  text text not null check (char_length(text) between 10 and 4000),
  version text,
  geraet text,
  gesendet boolean not null default false,
  created_at timestamptz not null default now()
);
create index if not exists meldungen_user on public.meldungen (user_id, created_at);
alter table public.meldungen enable row level security;
drop policy if exists "own" on public.meldungen;
create policy "own" on public.meldungen for select using (user_id = (select auth.uid()));
