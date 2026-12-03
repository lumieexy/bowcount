-- BowCount base database. Safe to run more than once.
-- Future database changes: add a NEW file in this folder named
-- YYYYMMDDHHMMSS_what_changed.sql. GitHub applies it to Supabase automatically.

-- BowCount cloud setup for Supabase.
-- Run this once: Supabase dashboard → SQL Editor → New query → paste everything → Run.
-- It is safe to run again; it only adds what is missing.

-- 1. Routines: one row per routine, private to the coach who owns it.
create table if not exists public.routines (
  id         text primary key,
  owner      uuid not null default auth.uid() references auth.users (id) on delete cascade,
  name       text not null default '',
  data       jsonb,
  updated    bigint not null default 0,
  deleted    boolean not null default false,
  created_at timestamptz not null default now()
);
create index if not exists routines_owner_idx on public.routines (owner);
alter table public.routines enable row level security;

drop policy if exists "routines owner select" on public.routines;
drop policy if exists "routines owner insert" on public.routines;
drop policy if exists "routines owner update" on public.routines;
drop policy if exists "routines owner delete" on public.routines;
create policy "routines owner select" on public.routines for select to authenticated using (owner = auth.uid());
create policy "routines owner insert" on public.routines for insert to authenticated with check (owner = auth.uid());
create policy "routines owner update" on public.routines for update to authenticated using (owner = auth.uid()) with check (owner = auth.uid());
create policy "routines owner delete" on public.routines for delete to authenticated using (owner = auth.uid());

-- 2. Shares: read-only copies behind a share link.
--    Only the owner can list or change them. Anyone with the exact link id can
--    read one through get_share() below, so links cannot be guessed or listed.
create table if not exists public.shares (
  id         text primary key check (id ~ '^[a-z0-9]{12,40}$'),
  owner      uuid not null default auth.uid() references auth.users (id) on delete cascade,
  routine_id text not null,
  name       text not null default '',
  data       jsonb not null,
  music_url  text not null default '',
  updated    bigint not null default 0,
  created_at timestamptz not null default now()
);
create index if not exists shares_owner_idx on public.shares (owner);
alter table public.shares enable row level security;

drop policy if exists "shares owner select" on public.shares;
drop policy if exists "shares owner insert" on public.shares;
drop policy if exists "shares owner update" on public.shares;
drop policy if exists "shares owner delete" on public.shares;
create policy "shares owner select" on public.shares for select to authenticated using (owner = auth.uid());
create policy "shares owner insert" on public.shares for insert to authenticated with check (owner = auth.uid());
create policy "shares owner update" on public.shares for update to authenticated using (owner = auth.uid()) with check (owner = auth.uid());
create policy "shares owner delete" on public.shares for delete to authenticated using (owner = auth.uid());

create or replace function public.get_share(sid text)
returns json
language sql
stable
security definer
set search_path = public
as $$
  select json_build_object('id', s.id, 'name', s.name, 'data', s.data, 'music_url', s.music_url, 'updated', s.updated)
  from public.shares s
  where s.id = sid
$$;
revoke all on function public.get_share(text) from public;
grant execute on function public.get_share(text) to anon, authenticated;

-- 3. File storage for music.
--    "music"  = private; each coach can only touch files in their own folder.
--    "shared" = public read by exact link (used for share-link music); coaches
--               can only write in their own folder. 50 MB per file (Free plan max).
insert into storage.buckets (id, name, public, file_size_limit)
values ('music', 'music', false, 52428800)
on conflict (id) do nothing;
insert into storage.buckets (id, name, public, file_size_limit)
values ('shared', 'shared', true, 52428800)
on conflict (id) do nothing;

drop policy if exists "eightcount own files select" on storage.objects;
drop policy if exists "eightcount own files insert" on storage.objects;
drop policy if exists "eightcount own files update" on storage.objects;
drop policy if exists "eightcount own files delete" on storage.objects;
create policy "eightcount own files select" on storage.objects for select to authenticated
  using (bucket_id in ('music', 'shared') and (storage.foldername(name))[1] = auth.uid()::text);
create policy "eightcount own files insert" on storage.objects for insert to authenticated
  with check (bucket_id in ('music', 'shared') and (storage.foldername(name))[1] = auth.uid()::text);
create policy "eightcount own files update" on storage.objects for update to authenticated
  using (bucket_id in ('music', 'shared') and (storage.foldername(name))[1] = auth.uid()::text)
  with check (bucket_id in ('music', 'shared') and (storage.foldername(name))[1] = auth.uid()::text);
create policy "eightcount own files delete" on storage.objects for delete to authenticated
  using (bucket_id in ('music', 'shared') and (storage.foldername(name))[1] = auth.uid()::text);

-- 4. Users and admin dashboard.
--    profiles: one row per account (name, sign-up date, last visit, visit count).
--    admins: who can open the admin dashboard. Add yourself with step 5 below.
create table if not exists public.profiles (
  id         uuid primary key references auth.users (id) on delete cascade,
  email      text,
  name       text,
  created_at timestamptz not null default now(),
  last_seen  timestamptz,
  visits     integer not null default 0
);
alter table public.profiles enable row level security;
drop policy if exists "profiles own select" on public.profiles;
create policy "profiles own select" on public.profiles for select to authenticated using (id = auth.uid());

create table if not exists public.admins (
  user_id uuid primary key references auth.users (id) on delete cascade
);
alter table public.admins enable row level security;
drop policy if exists "admins own select" on public.admins;
create policy "admins own select" on public.admins for select to authenticated using (user_id = auth.uid());

-- New sign-ups get a profile automatically.
create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  insert into public.profiles (id, email, name, created_at)
  values (new.id, new.email, coalesce(new.raw_user_meta_data ->> 'name', ''), new.created_at)
  on conflict (id) do nothing;
  return new;
end $$;
drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created after insert on auth.users
  for each row execute function public.handle_new_user();

-- Accounts made before this step get a profile too.
insert into public.profiles (id, email, name, created_at, last_seen)
select id, email, coalesce(raw_user_meta_data ->> 'name', ''), created_at, last_sign_in_at from auth.users
on conflict (id) do nothing;

-- Called by the app when someone opens it signed in.
create or replace function public.touch_me()
returns void language sql security definer set search_path = public as $$
  insert into public.profiles (id, email, name, created_at, last_seen, visits)
  select u.id, u.email, coalesce(u.raw_user_meta_data ->> 'name', ''), u.created_at, now(), 1
  from auth.users u where u.id = auth.uid()
  on conflict (id) do update set last_seen = now(), visits = public.profiles.visits + 1, email = excluded.email
$$;
revoke all on function public.touch_me() from public;
grant execute on function public.touch_me() to authenticated;

create or replace function public.is_admin()
returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.admins where user_id = auth.uid())
$$;
revoke all on function public.is_admin() from public;
grant execute on function public.is_admin() to authenticated;

-- Everything the admin dashboard shows. Refuses anyone who is not an admin.
create or replace function public.admin_stats()
returns json language plpgsql stable security definer set search_path = public as $$
declare res json;
begin
  if not public.is_admin() then
    raise exception 'Admins only';
  end if;
  select json_build_object(
    'total_users', (select count(*) from auth.users),
    'new_7d',      (select count(*) from auth.users where created_at > now() - interval '7 days'),
    'new_30d',     (select count(*) from auth.users where created_at > now() - interval '30 days'),
    'active_7d',   (select count(*) from public.profiles where last_seen > now() - interval '7 days'),
    'active_30d',  (select count(*) from public.profiles where last_seen > now() - interval '30 days'),
    'routines',    (select count(*) from public.routines where not deleted),
    'shares',      (select count(*) from public.shares),
    'signups_by_day', (select coalesce(json_agg(json_build_object('day', d, 'n', n) order by d), '[]'::json)
                       from (select (created_at at time zone 'utc')::date as d, count(*) as n from auth.users
                             where created_at > now() - interval '31 days' group by 1) x),
    'users', (select coalesce(json_agg(u), '[]'::json) from (
               select coalesce(p.name, '') as name, au.email, au.created_at, coalesce(p.last_seen, au.last_sign_in_at) as last_seen,
                      coalesce(p.visits, 0) as visits,
                      (select count(*) from public.routines r where r.owner = au.id and not r.deleted) as routines,
                      (select count(*) from public.shares s where s.owner = au.id) as shares
               from auth.users au left join public.profiles p on p.id = au.id
               order by au.created_at desc limit 1000) u)
  ) into res;
  return res;
end $$;
revoke all on function public.admin_stats() from public;
grant execute on function public.admin_stats() to authenticated;

-- 5. Make yourself the admin (run once, after you have signed up on your website):
--    insert into public.admins (user_id) select id from auth.users where email = 'you@example.com';

-- BowCount feedback (reviews, ideas and bug reports).
-- Run this once in Supabase → SQL Editor. Safe to run again.
create table if not exists public.feedback (
  id bigint generated always as identity primary key,
  created_at timestamptz not null default now(),
  kind text not null check (kind in ('review','idea','bug')),
  rating smallint check (rating between 1 and 5),
  message text check (char_length(message) <= 4000),
  email text check (char_length(email) <= 200),
  info text check (char_length(info) <= 1000),
  user_id uuid references auth.users(id) on delete set null
);
alter table public.feedback enable row level security;

-- Anyone using the site can send feedback (guests too), but only as themselves.
drop policy if exists "anyone can send feedback" on public.feedback;
create policy "anyone can send feedback" on public.feedback
  for insert to anon, authenticated
  with check (user_id is null or user_id = auth.uid());

-- Only admins can read it (it shows on the admin dashboard).
drop policy if exists "admins read feedback" on public.feedback;
create policy "admins read feedback" on public.feedback
  for select to authenticated using (public.is_admin());

grant insert on public.feedback to anon, authenticated;
grant select on public.feedback to authenticated;

-- BowCount cloud fix: lets signed-in coaches read and write their own data.
-- Newer Supabase projects don't open tables to the app automatically, so this
-- grants access explicitly. Your security rules (row level security) still
-- decide which rows each coach can see. Safe to run more than once.
grant usage on schema public to anon, authenticated;
grant select, insert, update, delete on public.routines to authenticated;
grant select, insert, update, delete on public.shares   to authenticated;
grant select, insert, update          on public.profiles to authenticated;
grant select                          on public.admins   to authenticated;
grant execute on function public.get_share(text) to anon, authenticated;
grant execute on function public.touch_me()      to authenticated;
grant execute on function public.is_admin()      to authenticated;
grant execute on function public.admin_stats()   to authenticated;
