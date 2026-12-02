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
