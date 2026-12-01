-- Prüft den Status-Trigger von content_plan. Ausführen im SQL-Editor; endet mit einer Meldung "OK" oder dem Fehler.
-- Alles wird am Ende zurückgerollt.
do $$
declare u uuid; c uuid; s text; st text;
begin
  select id into u from auth.users limit 1;
  insert into content_plan(user_id,titel,geplant_fuer,medien_pfad,medien_typ,auto_veroeffentlichen)
    values (u,'T',now()+interval '1 day',u||'/x.mp4','video',true) returning id into c;
  select publish_status into s from content_plan where id=c;
  if s is distinct from 'wartet' then raise exception 'neu: erwartet wartet, war %', s; end if;

  update content_plan set publish_status='verarbeitung', ig_container_id='1' where id=c;
  select publish_status into s from content_plan where id=c;
  if s <> 'verarbeitung' then raise exception 'Serverstatus ging verloren: %', s; end if;

  update content_plan set publish_status='ok', status='veroeffentlicht', medien_pfad=null, medien_typ=null where id=c;
  update content_plan set status='idee', medien_pfad=u||'/alt.mp4', titel='neu' where id=c;
  select publish_status, status into s, st from content_plan where id=c;
  if s <> 'ok' or st <> 'veroeffentlicht' then raise exception 'Veröffentlichtes wurde verändert: % %', s, st; end if;

  begin
    insert into content_plan(user_id,titel,medien_pfad) values (u,'X','fremd/y.mp4');
    raise exception 'fremder Pfad wurde akzeptiert';
  exception when raise_exception then
    if sqlerrm <> 'Ungültiger Medienpfad' then raise; end if;
  end;
  raise exception 'OK: alle Prüfungen bestanden';
end $$;
