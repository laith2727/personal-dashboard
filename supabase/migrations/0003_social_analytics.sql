-- Social-Analyse und Content-Planer (auf dem Live-Projekt bereits angewendet)
alter table instagram_insights add column if not exists token_erneuert_am timestamptz;

create table if not exists social_posts (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users on delete cascade default auth.uid(),
  plattform text not null default 'instagram',
  externe_id text not null default gen_random_uuid()::text,
  url text, typ text not null default 'sonstige', caption text,
  hashtags text[] not null default '{}',
  veroeffentlicht_am timestamptz not null default now(),
  views int, reach int, likes int, kommentare int, shares int, saves int, interaktionen int,
  dauer_sekunden numeric, wiedergabe_sekunden numeric, vorschau_url text,
  quelle text not null default 'manuell',
  aktualisiert_am timestamptz default now(),
  created_at timestamptz default now(),
  unique (user_id, plattform, externe_id)
);
create table if not exists social_tagesstand (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users on delete cascade default auth.uid(),
  plattform text not null default 'instagram', tag date not null,
  follower int, follower_zuwachs int, reach int, views int, profilaufrufe int, interaktionen int,
  unique (user_id, plattform, tag)
);
create table if not exists social_publikum (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users on delete cascade default auth.uid(),
  plattform text not null default 'instagram', art text not null, schluessel text not null,
  wert numeric not null default 0, stand date default current_date,
  unique (user_id, plattform, art, schluessel)
);
create table if not exists content_plan (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users on delete cascade default auth.uid(),
  titel text not null, plattform text, format text,
  status text not null default 'idee', geplant_fuer timestamptz,
  caption text, hashtags text,
  projekt_id uuid, kunde_id uuid, notizen text, post_url text,
  created_at timestamptz default now()
);
do $$ declare t text; begin
  foreach t in array array['social_posts','social_tagesstand','social_publikum','content_plan'] loop
    execute format('alter table %I enable row level security', t);
    execute format('drop policy if exists "own" on %I', t);
    execute format('create policy "own" on %I for all using (user_id = auth.uid()) with check (user_id = auth.uid())', t);
  end loop;
end $$;
