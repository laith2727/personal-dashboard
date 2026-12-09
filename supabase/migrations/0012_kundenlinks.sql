-- Links für Kunden: Kontaktformular, Rechnung zum Unterschreiben und kurze Galerielinks.
-- Der Betrachter ist nicht angemeldet und kommt nur über die Funktion `kunde` an genau eine Zeile.
create table if not exists public.kundenlinks (
  id text primary key check (id ~ '^[A-Za-z0-9]{10,40}$'),
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  art text not null check (art in ('kontakt', 'rechnung', 'galerie')),
  bezug text not null default '',
  inhalt jsonb not null default '{}' check (octet_length(inhalt::text) < 6000000),
  antwort jsonb check (octet_length(antwort::text) < 700000),
  beantwortet_at timestamptz,
  created_at timestamptz not null default now(),
  laeuft_ab timestamptz
);
create index if not exists kundenlinks_user on public.kundenlinks (user_id);
alter table public.kundenlinks enable row level security;
drop policy if exists "own" on public.kundenlinks;
create policy "own" on public.kundenlinks for all
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));

-- Registrieren darf sich jeder: der Speicher je Konto bleibt begrenzt.
create or replace function public.kundenlinks_grenze() returns trigger language plpgsql set search_path = '' as $$
begin
  if (select count(*) from public.kundenlinks where user_id = new.user_id) >= 300
     or (select coalesce(sum(pg_column_size(inhalt)), 0) from public.kundenlinks where user_id = new.user_id) > 40000000 then
    raise exception 'Zu viele offene Kundenlinks. Ziehen Sie nicht mehr benötigte zurück.';
  end if;
  return new;
end $$;
drop trigger if exists kundenlinks_grenze on public.kundenlinks;
create trigger kundenlinks_grenze before insert on public.kundenlinks
  for each row execute function public.kundenlinks_grenze();
