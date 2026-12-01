-- Automatisches Veröffentlichen aus dem Content-Planer (Instagram)
create extension if not exists pg_cron with schema pg_catalog;
create extension if not exists pg_net with schema extensions;

alter table content_plan
  add column if not exists medien_pfad text,
  add column if not exists medien_typ text check (medien_typ in ('video', 'bild')),
  add column if not exists auto_veroeffentlichen boolean not null default false,
  add column if not exists publish_status text check (publish_status in ('wartet', 'verarbeitung', 'ok', 'fehler')),
  add column if not exists publish_fehler text,
  add column if not exists ig_container_id text,
  add column if not exists ig_media_id text,
  add column if not exists publish_sperre_bis timestamptz,
  add column if not exists veroeffentlicht_am timestamptz;

create index if not exists content_plan_faellig_idx on content_plan (geplant_fuer)
  where auto_veroeffentlichen and publish_status in ('wartet', 'verarbeitung');

-- Gemeinsames Geheimnis für den Zeitplan-Aufruf; nur der Service-Schlüssel darf lesen.
create table if not exists app_geheim (name text primary key, wert text not null);
alter table app_geheim enable row level security;
revoke all on app_geheim from anon, authenticated;
insert into app_geheim (name, wert) values ('cron', encode(extensions.gen_random_bytes(32), 'hex'))
  on conflict (name) do nothing;

-- Adresse der Edge Functions dieses Projekts (für den Zeitplan). Eigene Installation: vor dem Zeitplan anpassen, z. B.
--   update app_geheim set wert = 'https://<PROJEKT>.supabase.co/functions/v1' where name = 'functions_url';
insert into app_geheim (name, wert) values ('functions_url', 'https://<PROJEKT>.supabase.co/functions/v1')
  on conflict (name) do nothing;

-- Status wird zurückgesetzt, wenn Nutzer Schalter, Termin oder Medium ändern (bereits Veröffentlichtes nie).
create or replace function public.content_plan_publish_reset() returns trigger
language plpgsql set search_path = public as $$
begin
  if new.publish_status = 'ok' or (tg_op = 'UPDATE' and old.publish_status = 'ok') then
    return new;
  end if;
  if new.medien_pfad is not null and new.medien_pfad not like new.user_id::text || '/%' then
    raise exception 'Ungültiger Medienpfad';
  end if;
  if not new.auto_veroeffentlichen then
    -- nur zurücksetzen, wenn der Nutzer den Schalter ausschaltet; „Jetzt veröffentlichen“ behält seinen Status
    if tg_op = 'INSERT' or old.auto_veroeffentlichen then
      new.publish_status := null; new.publish_fehler := null; new.ig_container_id := null;
    end if;
  elsif tg_op = 'INSERT'
     or old.auto_veroeffentlichen is distinct from new.auto_veroeffentlichen
     or old.geplant_fuer is distinct from new.geplant_fuer
     or old.medien_pfad is distinct from new.medien_pfad then
    new.publish_status := 'wartet'; new.publish_fehler := null; new.ig_container_id := null;
    new.publish_sperre_bis := null;
  end if;
  return new;
end $$;
drop trigger if exists content_plan_publish_reset_trg on content_plan;
create trigger content_plan_publish_reset_trg before insert or update on content_plan
  for each row execute function public.content_plan_publish_reset();

-- Speicher für Medien: öffentlich lesbar (Instagram muss die Datei abrufen), Pfad enthält die Nutzer-ID und eine Zufalls-ID.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('content-medien', 'content-medien', true, 52428800, array['video/mp4', 'video/quicktime', 'image/jpeg'])
on conflict (id) do update set file_size_limit = excluded.file_size_limit, allowed_mime_types = excluded.allowed_mime_types;

drop policy if exists "medien_hochladen" on storage.objects;
create policy "medien_hochladen" on storage.objects for insert to authenticated
  with check (bucket_id = 'content-medien' and (storage.foldername(name))[1] = auth.uid()::text);
drop policy if exists "medien_loeschen" on storage.objects;
create policy "medien_loeschen" on storage.objects for delete to authenticated
  using (bucket_id = 'content-medien' and (storage.foldername(name))[1] = auth.uid()::text);

-- Alle 5 Minuten fällige Beiträge veröffentlichen
select cron.unschedule('instagram-veroeffentlichen')
  where exists (select 1 from cron.job where jobname = 'instagram-veroeffentlichen');
select cron.schedule('instagram-veroeffentlichen', '*/5 * * * *', $job$
  select net.http_post(
    url := (select wert from public.app_geheim where name = 'functions_url') || '/social',
    headers := jsonb_build_object('Content-Type', 'application/json',
      'x-cron-secret', (select wert from public.app_geheim where name = 'cron')),
    body := '{"action":"publish_due"}'::jsonb,
    timeout_milliseconds := 120000);
$job$);
