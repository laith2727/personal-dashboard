-- Kalender-Einträge mit Kunde, Ort, Beschreibung, Ende und Ganztägig;
-- Instagram-Verbindung kann vom Nutzer getrennt (gelöscht) werden.
-- (Auf bestehenden Installationen nach 0001_init.sql ausführen.)

alter table kalender
  add column if not exists kunde_id uuid references kunden(id) on delete set null,
  add column if not exists ort text,
  add column if not exists notizen text,
  add column if not exists ende timestamptz,
  add column if not exists ganztaegig boolean not null default false;

create index if not exists kalender_kunde_idx on kalender(kunde_id);

create or replace function public.touch_updated_at()
returns trigger language plpgsql set search_path = '' as $$
begin
  if (new.titel, new.datum_zeit, new.typ, new.erledigt, new.projekt_id,
      new.kunde_id, new.ort, new.notizen, new.ende, new.ganztaegig)
     is not distinct from
     (old.titel, old.datum_zeit, old.typ, old.erledigt, old.projekt_id,
      old.kunde_id, old.ort, old.notizen, old.ende, old.ganztaegig) then
    new.updated_at = old.updated_at;
  else
    new.updated_at = now();
  end if;
  return new;
end $$;

create policy "insights_delete_own" on instagram_insights for delete using ((select auth.uid()) = user_id);
grant delete on instagram_insights to authenticated;
