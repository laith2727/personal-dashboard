-- Angaben aus der Einrichtung (auf dem Live-Projekt bereits angewendet)
alter table profiles
  add column if not exists vorname text,
  add column if not exists nachname text,
  add column if not exists taetigkeit text,
  add column if not exists eingerichtet boolean not null default false;
grant update (vorname, nachname, taetigkeit, eingerichtet) on profiles to authenticated;
