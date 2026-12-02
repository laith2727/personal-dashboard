-- Eigene Links, Textbausteine, Ziele, Serienrechnungen, Belege, Moodboard-Bilder und Anzeige-Einstellungen
create table if not exists extras (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users on delete cascade default auth.uid(),
  art text not null,
  bezug text,
  daten jsonb not null default '{}'::jsonb check (pg_column_size(daten) < 3000000),
  created_at timestamptz not null default now()
);
create index if not exists extras_user_art_idx on extras (user_id, art, bezug);
alter table extras enable row level security;
drop policy if exists "own" on extras;
create policy "own" on extras for all using (user_id = auth.uid()) with check (user_id = auth.uid());

alter table kunden add column if not exists adresse text;
alter table kunden add column if not exists plz_ort text;
alter table zeiten add column if not exists abgerechnet text;
alter table dokumente add column if not exists mahnstufe int not null default 0;
alter table locations add column if not exists koordinaten text;
