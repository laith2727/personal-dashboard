-- Speicher-Schutz: höchstens 10 Dateien je Nutzer, Aufräumen verwaister Dateien, veröffentlichte Einträge bleiben veröffentlicht.
drop policy if exists "medien_hochladen" on storage.objects;
create policy "medien_hochladen" on storage.objects for insert to authenticated
  with check (
    bucket_id = 'content-medien'
    and (storage.foldername(name))[1] = auth.uid()::text
    and (select count(*) from storage.objects o
         where o.bucket_id = 'content-medien'
           and (storage.foldername(o.name))[1] = auth.uid()::text) < 10
  );

-- Dateien, die älter als 7 Tage sind und auf die kein Planer-Eintrag zeigt. Löschen übernimmt die Funktion `social` über die Storage-API.
create or replace function public.verwaiste_medien() returns table(pfad text)
language sql security definer set search_path = public, storage as $$
  select o.name from storage.objects o
  where o.bucket_id = 'content-medien'
    and o.created_at < now() - interval '7 days'
    and not exists (select 1 from content_plan c where c.medien_pfad = o.name)
  limit 500
$$;
revoke execute on function public.verwaiste_medien() from public, anon, authenticated;

select cron.unschedule('medien-aufraeumen')
  where exists (select 1 from cron.job where jobname = 'medien-aufraeumen');
-- Die Adresse zeigt auf dieses Projekt; bei einer eigenen Installation anpassen.
select cron.schedule('medien-aufraeumen', '15 3 * * *', $job$
  select net.http_post(
    url := 'https://rcpgwkucmtuzwvfvqiub.supabase.co/functions/v1/social',
    headers := jsonb_build_object('Content-Type', 'application/json',
      'x-cron-secret', (select wert from public.app_geheim where name = 'cron')),
    body := '{"action":"medien_aufraeumen"}'::jsonb,
    timeout_milliseconds := 60000);
$job$);

create or replace function public.content_plan_publish_reset() returns trigger
language plpgsql set search_path = public as $$
begin
  if tg_op = 'UPDATE' and old.publish_status = 'ok' then
    -- Veröffentlichtes bleibt veröffentlicht, auch wenn ein Bildschirm mit altem Stand speichert
    new.publish_status := 'ok'; new.status := 'veroeffentlicht';
    new.medien_pfad := null; new.medien_typ := null;
    new.auto_veroeffentlichen := old.auto_veroeffentlichen;
    return new;
  end if;
  if new.publish_status = 'ok' then
    return new; -- Abschluss durch den Server
  end if;
  if new.medien_pfad is not null and new.medien_pfad not like new.user_id::text || '/%' then
    raise exception 'Ungültiger Medienpfad';
  end if;
  if not new.auto_veroeffentlichen then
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
