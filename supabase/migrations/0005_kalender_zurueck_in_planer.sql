-- Änderungen an einem verknüpften Kalender-Eintrag gehen zurück in den Content-Planer.
-- Planer -> Kalender läuft über die App (planInKalender); es entsteht keine Schleife,
-- weil content_plan keinen Trigger zurück hat und nur bei echten Änderungen geschrieben wird.
create or replace function public.kalender_in_planer() returns trigger
language plpgsql security definer set search_path = public as $$
declare
  neuer_titel text := nullif(btrim(regexp_replace(new.titel, '^Posten:\s*', '')), '');
begin
  update content_plan c set
    titel = coalesce(neuer_titel, c.titel),
    geplant_fuer = new.datum_zeit,
    projekt_id = new.projekt_id,
    kunde_id = new.kunde_id,
    status = case
      when new.erledigt and c.status <> 'veroeffentlicht' then 'veroeffentlicht'
      when not new.erledigt and c.status = 'veroeffentlicht' then 'geplant'
      else c.status end
  where c.kalender_id = new.id
    and c.user_id = new.user_id
    and (c.titel is distinct from coalesce(neuer_titel, c.titel)
      or c.geplant_fuer is distinct from new.datum_zeit
      or c.projekt_id is distinct from new.projekt_id
      or c.kunde_id is distinct from new.kunde_id
      or (new.erledigt and c.status <> 'veroeffentlicht')
      or (not new.erledigt and c.status = 'veroeffentlicht'));
  return new;
end $$;
revoke execute on function public.kalender_in_planer() from public, anon, authenticated;

drop trigger if exists kalender_in_planer_trg on kalender;
create trigger kalender_in_planer_trg after update of titel, datum_zeit, projekt_id, kunde_id, erledigt
  on kalender for each row execute function public.kalender_in_planer();
