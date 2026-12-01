-- Social-Analyse und Content-Planer (auf dem Live-Projekt bereits angewendet)
alter table instagram_insights add column if not exists token_erneuert_am timestamptz;

create table if not exists social_posts (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users on delete cascade default auth.uid(),
  plattform text not null,
  externe_id text not null default gen_random_uuid()::text,
  url text, typ text not null default 'sonstige', caption text,
  hashtags text[] not null default '{}',
  veroeffentlicht_am timestamptz not null,
  views int, reach int, likes int, kommentare int, shares int, saves int, interaktionen int,
  dauer_sekunden numeric, wiedergabe_sekunden numeric, vorschau_url text,
  quelle text not null default 'manuell',
  aktualisiert_am timestamptz not null default now(),
  created_at timestamptz not null default now(),
  unique (user_id, plattform, externe_id)
);
create table if not exists social_tagesstand (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users on delete cascade default auth.uid(),
  plattform text not null, tag date not null,
  follower int, follower_zuwachs int, reach int, views int, profilaufrufe int, interaktionen int,
  created_at timestamptz not null default now(),
  unique (user_id, plattform, tag)
);
create table if not exists social_publikum (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users on delete cascade default auth.uid(),
  plattform text not null, art text not null, schluessel text not null,
  wert numeric not null, stand date not null default current_date,
  unique (user_id, plattform, art, schluessel)
);
create table if not exists content_plan (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users on delete cascade default auth.uid(),
  titel text not null, plattform text not null default 'instagram', format text not null default 'reel',
  status text not null default 'idee', geplant_fuer timestamptz,
  caption text, hashtags text,
  projekt_id uuid, kunde_id uuid, notizen text, post_url text,
  created_at timestamptz not null default now()
);
create index if not exists social_posts_user_datum_idx on social_posts (user_id, veroeffentlicht_am desc);
create index if not exists social_tagesstand_user_tag_idx on social_tagesstand (user_id, plattform, tag desc);
create index if not exists social_publikum_user_idx on social_publikum (user_id, plattform);
create index if not exists content_plan_user_idx on content_plan (user_id, geplant_fuer);
create index if not exists content_plan_projekt_idx on content_plan (projekt_id);
create index if not exists content_plan_kunde_idx on content_plan (kunde_id);
do $$ declare t text; begin
  foreach t in array array['social_posts','social_tagesstand','social_publikum','content_plan'] loop
    execute format('alter table %I enable row level security', t);
    execute format('drop policy if exists "own" on %I', t);
    execute format('create policy "own" on %I for all using (user_id = auth.uid()) with check (user_id = auth.uid())', t);
  end loop;
end $$;
