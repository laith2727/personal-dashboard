-- Verknüpfung Planer-Eintrag <-> Kalender-Eintrag (auf dem Live-Projekt bereits angewendet)
alter table content_plan add column if not exists kalender_id uuid references kalender(id) on delete set null;
create index if not exists content_plan_kalender_idx on content_plan(kalender_id);
