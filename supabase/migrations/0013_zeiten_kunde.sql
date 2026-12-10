-- Zeiteinträge gehören zu einem Kunden (Pflicht in der App, für alte Einträge leer)
alter table zeiten add column if not exists kunde_id uuid references kunden(id) on delete set null;
create index if not exists zeiten_kunde_idx on zeiten(kunde_id);
