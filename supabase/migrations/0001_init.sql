-- Personal Dashboard: vollständiges Datenbankschema (Supabase / Postgres)
-- Im SQL-Editor ausführen oder mit `supabase db push` einspielen.

-- ========== Basistabellen ==========
create table if not exists kunden (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  name text not null,
  unternehmen text,
  instagram_handle text,
  email text,
  telefon text,
  notizen text,
  created_at timestamptz not null default now()
);

create table if not exists projekte (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  kunde_id uuid references kunden(id) on delete set null,
  titel text not null,
  projekt_typ text not null check (projekt_typ in ('foto', 'video', 'gespraech', 'kombi')),
  status text not null default 'konzept'
    check (status in ('konzept', 'shooting', 'post_production', 'erledigt')),
  shotlist_daten jsonb not null default '[]'::jsonb,
  budget numeric(12,2),
  deadline date,
  liefer_link text,
  notizen text,
  checkliste jsonb not null default '[]'::jsonb,
  created_at timestamptz not null default now()
);

create table if not exists kalender (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  projekt_id uuid references projekte(id) on delete set null,
  typ text not null default 'task' check (typ in ('task', 'event')),
  titel text not null,
  datum_zeit timestamptz not null,
  erledigt boolean not null default false,
  google_event_id text,
  google_updated timestamptz,
  updated_at timestamptz not null default now(),
  created_at timestamptz not null default now()
);

create table if not exists finanzen (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  typ text not null check (typ in ('einnahme', 'ausgabe')),
  betrag numeric(12,2) not null check (betrag >= 0),
  kategorie text,
  beschreibung text,
  datum date not null default current_date,
  projekt_id uuid references projekte(id) on delete set null,
  kunde_id uuid references kunden(id) on delete set null,
  created_at timestamptz not null default now()
);

create table if not exists dokumente (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  typ text not null check (typ in ('angebot', 'rechnung')),
  nummer text not null,
  kunde_id uuid references kunden(id) on delete set null,
  projekt_id uuid references projekte(id) on delete set null,
  status text not null default 'entwurf'
    check (status in ('entwurf', 'gesendet', 'angenommen', 'abgelehnt', 'bezahlt', 'storniert')),
  datum date not null default current_date,
  faellig_am date,
  positionen jsonb not null default '[]'::jsonb,
  ust_satz numeric(5,2) not null default 0,
  notizen text,
  created_at timestamptz not null default now(),
  unique (user_id, nummer)
);

create table if not exists equipment (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  name text not null,
  kategorie text,
  hersteller text,
  seriennummer text,
  kaufdatum date,
  kaufpreis numeric(12,2),
  status text not null default 'verfuegbar'
    check (status in ('verfuegbar', 'verliehen', 'reparatur', 'verkauft')),
  notizen text,
  created_at timestamptz not null default now()
);

create table if not exists zeiten (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  projekt_id uuid references projekte(id) on delete set null,
  beschreibung text,
  start timestamptz not null default now(),
  ende timestamptz,
  stundensatz numeric(8,2),
  created_at timestamptz not null default now()
);

create table if not exists locations (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  name text not null,
  adresse text,
  maps_url text,
  kontakt text,
  kosten numeric(12,2),
  notizen text,
  created_at timestamptz not null default now()
);

create table if not exists vertraege (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  typ text not null check (typ in ('foto_auftrag', 'video_auftrag', 'model_release', 'property_release')),
  titel text not null,
  kunde_id uuid references kunden(id) on delete set null,
  projekt_id uuid references projekte(id) on delete set null,
  status text not null default 'entwurf' check (status in ('entwurf', 'gesendet', 'unterschrieben')),
  partei_name text,
  ort text,
  inhalt text not null default '',
  unterschrift_gegenpartei text,
  unterschrift_ich text,
  unterschrieben_am timestamptz,
  created_at timestamptz not null default now()
);

create table if not exists ki_chats (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  titel text not null default 'Neuer Chat',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists ki_nachrichten (
  id uuid primary key default gen_random_uuid(),
  chat_id uuid not null references ki_chats(id) on delete cascade,
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  rolle text not null check (rolle in ('user', 'assistant')),
  inhalt text not null,
  created_at timestamptz not null default now()
);

create table if not exists ki_nutzung (
  user_id uuid not null references auth.users(id) on delete cascade,
  tag date not null default current_date,
  anzahl int not null default 0,
  primary key (user_id, tag)
);

-- ========== Profil ==========
create table if not exists profiles (
  user_id uuid primary key default auth.uid() references auth.users(id) on delete cascade,
  plan text not null default 'free' check (plan in ('free', 'pro')),
  firmenname text,
  inhaber text,
  adresse text,
  plz_ort text,
  steuernummer text,
  ust_id text,
  iban text,
  bic text,
  email text,
  telefon text,
  kleinunternehmer boolean not null default true,
  rechnungs_prefix text not null default 'R',
  created_at timestamptz not null default now()
);

-- ========== Integrationen (Tokens nur per service_role lesbar) ==========
create table if not exists instagram_insights (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null unique default auth.uid() references auth.users(id) on delete cascade,
  access_token text,
  insta_username text,
  follower_count int not null default 0,
  reach_impressions jsonb not null default '{}'::jsonb,
  updated_at timestamptz default now(),
  created_at timestamptz not null default now()
);

create table if not exists google_verbindungen (
  user_id uuid primary key default auth.uid() references auth.users(id) on delete cascade,
  refresh_token text not null,
  google_email text,
  calendar_id text not null default 'primary',
  last_sync timestamptz,
  created_at timestamptz not null default now()
);

create table if not exists kalender_feeds (
  user_id uuid primary key default auth.uid() references auth.users(id) on delete cascade,
  token text not null unique default replace(gen_random_uuid()::text || gen_random_uuid()::text, '-', ''),
  created_at timestamptz not null default now()
);

-- ========== Missbrauchsschutz-Grenzen ==========
create table if not exists plan_limits (
  feature text primary key,
  free_limit int not null check (free_limit >= 0)
);

insert into plan_limits (feature, free_limit) values
  ('kunden', 2000),
  ('projekte', 2000),
  ('dokumente_pro_monat', 500),
  ('ki_nachrichten_pro_tag', 30),
  ('ki_aufrufe_pro_tag_pro', 30)
on conflict (feature) do nothing;

-- ========== Indizes ==========
create index if not exists kunden_user_idx on kunden(user_id);
create index if not exists projekte_user_idx on projekte(user_id);
create index if not exists projekte_kunde_idx on projekte(kunde_id);
create index if not exists kalender_user_datum_idx on kalender(user_id, datum_zeit);
create index if not exists kalender_projekt_idx on kalender(projekt_id);
create unique index if not exists kalender_google_event_idx
  on kalender(user_id, google_event_id) where google_event_id is not null;
create index if not exists finanzen_user_datum_idx on finanzen(user_id, datum desc);
create index if not exists finanzen_projekt_idx on finanzen(projekt_id);
create index if not exists finanzen_kunde_idx on finanzen(kunde_id);
create index if not exists dokumente_user_idx on dokumente(user_id, datum desc);
create index if not exists dokumente_kunde_idx on dokumente(kunde_id);
create index if not exists dokumente_projekt_idx on dokumente(projekt_id);
create index if not exists equipment_user_idx on equipment(user_id);
create index if not exists zeiten_user_start_idx on zeiten(user_id, start desc);
create index if not exists zeiten_projekt_idx on zeiten(projekt_id);
create index if not exists locations_user_idx on locations(user_id);
create index if not exists vertraege_user_idx on vertraege(user_id, created_at desc);
create index if not exists vertraege_kunde_idx on vertraege(kunde_id);
create index if not exists vertraege_projekt_idx on vertraege(projekt_id);
create index if not exists ki_chats_user_idx on ki_chats(user_id, updated_at desc);
create index if not exists ki_nachrichten_chat_idx on ki_nachrichten(chat_id, created_at);
create index if not exists ki_nachrichten_user_idx on ki_nachrichten(user_id);

-- ========== Row Level Security: jeder sieht nur eigene Daten ==========
do $$
declare t text;
begin
  foreach t in array array[
    'kunden', 'projekte', 'kalender', 'finanzen', 'dokumente',
    'equipment', 'zeiten', 'locations', 'vertraege', 'ki_chats'
  ] loop
    execute format('alter table %I enable row level security', t);
    execute format('create policy %I on %I for select using ((select auth.uid()) = user_id)', t || '_select_own', t);
    execute format('create policy %I on %I for insert with check ((select auth.uid()) = user_id)', t || '_insert_own', t);
    execute format('create policy %I on %I for update using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id)', t || '_update_own', t);
    execute format('create policy %I on %I for delete using ((select auth.uid()) = user_id)', t || '_delete_own', t);
  end loop;
end $$;

alter table ki_nachrichten enable row level security;
create policy "ki_nachrichten_select_own" on ki_nachrichten for select using ((select auth.uid()) = user_id);
create policy "ki_nachrichten_insert_own" on ki_nachrichten for insert with check (
  (select auth.uid()) = user_id
  and exists (select 1 from ki_chats c where c.id = chat_id and c.user_id = (select auth.uid()))
);
create policy "ki_nachrichten_delete_own" on ki_nachrichten for delete using ((select auth.uid()) = user_id);

alter table ki_nutzung enable row level security;
create policy "ki_nutzung_select_own" on ki_nutzung for select using ((select auth.uid()) = user_id);

alter table plan_limits enable row level security;
create policy "plan_limits_read" on plan_limits for select to authenticated using (true);

alter table profiles enable row level security;
create policy "profiles_select_own" on profiles for select using ((select auth.uid()) = user_id);
create policy "profiles_insert_own" on profiles for insert with check ((select auth.uid()) = user_id and plan = 'free');
create policy "profiles_update_own" on profiles for update using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);
revoke update on profiles from anon, authenticated;
grant update (firmenname, inhaber, adresse, plz_ort, steuernummer, ust_id, iban, bic, email, telefon, kleinunternehmer, rechnungs_prefix)
  on profiles to authenticated;

alter table kalender_feeds enable row level security;
create policy "feeds_select_own" on kalender_feeds for select using ((select auth.uid()) = user_id);
create policy "feeds_insert_own" on kalender_feeds for insert with check ((select auth.uid()) = user_id);
create policy "feeds_delete_own" on kalender_feeds for delete using ((select auth.uid()) = user_id);

-- Instagram: Client darf nur lesen; access_token ist für Clients nicht lesbar.
alter table instagram_insights enable row level security;
create policy "insights_select_own" on instagram_insights for select using ((select auth.uid()) = user_id);
revoke all on instagram_insights from anon, authenticated;
grant select (user_id, insta_username, follower_count, reach_impressions, updated_at, created_at)
  on instagram_insights to authenticated;

create or replace view instagram_insights_public
with (security_invoker = true) as
select user_id, insta_username, follower_count, reach_impressions, updated_at, created_at
from instagram_insights;
grant select on instagram_insights_public to authenticated;

-- Google: Refresh-Token nur per service_role (Edge Function) lesbar.
alter table google_verbindungen enable row level security;
create policy "google_select_own" on google_verbindungen for select using ((select auth.uid()) = user_id);
create policy "google_delete_own" on google_verbindungen for delete using ((select auth.uid()) = user_id);
revoke all on google_verbindungen from anon, authenticated;
grant select (user_id, google_email, calendar_id, last_sync, created_at) on google_verbindungen to authenticated;
grant delete on google_verbindungen to authenticated;

-- ========== Funktionen und Trigger ==========
create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  insert into public.profiles (user_id, email) values (new.id, new.email) on conflict do nothing;
  return new;
end $$;
revoke execute on function public.handle_new_user() from public, anon, authenticated;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created after insert on auth.users
  for each row execute function public.handle_new_user();

create or replace function public.touch_updated_at()
returns trigger language plpgsql set search_path = '' as $$
begin
  if (new.titel, new.datum_zeit, new.typ, new.erledigt, new.projekt_id)
     is not distinct from (old.titel, old.datum_zeit, old.typ, old.erledigt, old.projekt_id) then
    new.updated_at = old.updated_at;
  else
    new.updated_at = now();
  end if;
  return new;
end $$;

drop trigger if exists kalender_touch on kalender;
create trigger kalender_touch before update on kalender
  for each row execute function public.touch_updated_at();

create or replace function public.enforce_free_limit()
returns trigger language plpgsql set search_path = '' as $$
declare
  feat text := tg_argv[0];
  lim int;
  cnt int := 0;
begin
  select free_limit into lim from public.plan_limits where feature = feat;
  if lim is null then
    return new;
  end if;

  if feat = 'kunden' then
    select count(*) into cnt from public.kunden where user_id = new.user_id;
  elsif feat = 'projekte' then
    select count(*) into cnt from public.projekte where user_id = new.user_id;
  elsif feat = 'dokumente_pro_monat' then
    select count(*) into cnt from public.dokumente
      where user_id = new.user_id and created_at >= date_trunc('month', now());
  elsif feat = 'ki_nachrichten_pro_tag' then
    if new.rolle <> 'user' then
      return new;
    end if;
    select count(*) into cnt from public.ki_nachrichten
      where user_id = new.user_id and rolle = 'user' and created_at >= date_trunc('day', now());
  end if;

  if cnt >= lim then
    raise exception 'LIMIT:%', feat;
  end if;
  return new;
end $$;
revoke execute on function public.enforce_free_limit() from public, anon, authenticated;

drop trigger if exists limit_kunden on kunden;
create trigger limit_kunden before insert on kunden
  for each row execute function public.enforce_free_limit('kunden');
drop trigger if exists limit_projekte on projekte;
create trigger limit_projekte before insert on projekte
  for each row execute function public.enforce_free_limit('projekte');
drop trigger if exists limit_dokumente on dokumente;
create trigger limit_dokumente before insert on dokumente
  for each row execute function public.enforce_free_limit('dokumente_pro_monat');
drop trigger if exists limit_ki on ki_nachrichten;
create trigger limit_ki before insert on ki_nachrichten
  for each row execute function public.enforce_free_limit('ki_nachrichten_pro_tag');

-- Serverseitiger KI-Tageszähler (wird von der Edge Function "api" aufgerufen)
create or replace function public.bump_ki_usage(p_user uuid)
returns int language plpgsql security definer set search_path = '' as $$
declare
  lim int;
  cnt int;
begin
  select free_limit into lim from public.plan_limits where feature = 'ki_nachrichten_pro_tag';

  insert into public.ki_nutzung (user_id, tag, anzahl) values (p_user, current_date, 1)
  on conflict (user_id, tag) do update set anzahl = public.ki_nutzung.anzahl + 1
  returning anzahl into cnt;

  if lim is not null and cnt > lim then
    raise exception 'LIMIT:ki_nachrichten_pro_tag';
  end if;
  return cnt;
end $$;
revoke execute on function public.bump_ki_usage(uuid) from public, anon, authenticated;
