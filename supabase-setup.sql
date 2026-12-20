-- Gallery setup for the wedding site.
-- Run this once in Supabase: SQL Editor > New query > paste > Run.
-- BEFORE running, change the two values marked CHANGE ME below.

-- 1. Posts (one row per photo or video)
create table if not exists public.posts (
  id uuid primary key default gen_random_uuid(),
  created_at timestamptz not null default now(),
  kind text not null check (kind in ('image', 'video')),
  path text not null unique,
  author text not null default '' check (char_length(author) <= 60),
  caption text not null default '' check (char_length(caption) <= 200),
  approved boolean not null default false
);

-- 2. Private settings (nobody can read this table through the website)
create table if not exists public.settings (
  key text primary key,
  value text not null
);
insert into public.settings (key, value) values
  ('wedding_code', 'CHANGE ME: the code guests type to post'),
  ('couple_email', 'CHANGE ME: the couple''s sign-in email, in lower case')
on conflict (key) do nothing;

alter table public.posts enable row level security;
alter table public.settings enable row level security;
revoke all on public.settings from anon, authenticated;

-- 3. Is the signed-in person the couple?
create or replace function public.is_couple() returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce(
    lower(auth.jwt() ->> 'email') = (select lower(value) from public.settings where key = 'couple_email'),
    false)
$$;
grant execute on function public.is_couple() to anon, authenticated;

-- 4. Who can do what with posts
drop policy if exists "see approved or couple" on public.posts;
create policy "see approved or couple" on public.posts
  for select to anon, authenticated using (approved or public.is_couple());

drop policy if exists "couple adds" on public.posts;
create policy "couple adds" on public.posts
  for insert to authenticated with check (public.is_couple());

drop policy if exists "couple edits" on public.posts;
create policy "couple edits" on public.posts
  for update to authenticated using (public.is_couple()) with check (public.is_couple());

drop policy if exists "couple deletes" on public.posts;
create policy "couple deletes" on public.posts
  for delete to authenticated using (public.is_couple());

-- 5. Guests: check the code, then add a post that waits for approval
create or replace function public.check_code(p_code text) returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce(p_code = (select value from public.settings where key = 'wedding_code'), false)
$$;

create or replace function public.submit_post(
  p_code text, p_path text, p_kind text, p_author text, p_caption text
) returns void
language plpgsql security definer set search_path = public as $$
begin
  if not public.check_code(p_code) then
    raise exception 'wrong_code' using errcode = '28000';
  end if;
  if p_path !~ '^incoming/[0-9a-f-]{36}\.(jpg|png|webp|gif|mp4|mov|webm)$' then
    raise exception 'bad_path';
  end if;
  if p_kind not in ('image', 'video') then
    raise exception 'bad_kind';
  end if;
  insert into public.posts (path, kind, author, caption, approved)
  values (p_path, p_kind, left(coalesce(p_author, ''), 60), left(coalesce(p_caption, ''), 200), false);
end
$$;

revoke all on function public.submit_post(text, text, text, text, text) from public;
revoke all on function public.check_code(text) from public;
grant execute on function public.submit_post(text, text, text, text, text) to anon, authenticated;
grant execute on function public.check_code(text) to anon, authenticated;

-- 6. File storage: a public bucket, 50 MB per file, photos and videos only
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('wedding-gallery', 'wedding-gallery', true, 52428800,
  array['image/jpeg', 'image/png', 'image/webp', 'image/gif', 'video/mp4', 'video/quicktime', 'video/webm'])
on conflict (id) do update set public = true, file_size_limit = 52428800,
  allowed_mime_types = excluded.allowed_mime_types;

drop policy if exists "guests upload to incoming" on storage.objects;
create policy "guests upload to incoming" on storage.objects
  for insert to anon, authenticated
  with check (bucket_id = 'wedding-gallery' and name like 'incoming/%');

drop policy if exists "couple deletes files" on storage.objects;
create policy "couple deletes files" on storage.objects
  for delete to authenticated
  using (bucket_id = 'wedding-gallery' and public.is_couple());

-- 7. RSVP replies (only the couple can read them; guests can only send one in)
create table if not exists public.rsvps (
  id uuid primary key default gen_random_uuid(),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  name text not null check (char_length(name) between 1 and 80),
  attending boolean not null,
  country text not null default '' check (char_length(country) <= 60),
  dial text not null check (dial ~ '^[0-9]{1,6}$'),
  phone text not null check (phone ~ '^[0-9]{5,14}$'),
  plus_one boolean not null default false,
  unique (dial, phone)
);
alter table public.rsvps enable row level security;
revoke all on public.rsvps from anon;

drop policy if exists "couple reads rsvps" on public.rsvps;
create policy "couple reads rsvps" on public.rsvps
  for select to authenticated using (public.is_couple());

drop policy if exists "couple deletes rsvps" on public.rsvps;
create policy "couple deletes rsvps" on public.rsvps
  for delete to authenticated using (public.is_couple());

-- A guest sends a reply. The same phone number replying again updates the earlier reply.
create or replace function public.submit_rsvp(
  p_name text, p_attending boolean, p_country text, p_dial text, p_phone text, p_plus_one boolean
) returns void
language plpgsql security definer set search_path = public as $$
begin
  if p_name is null or char_length(btrim(p_name)) not between 1 and 80 then raise exception 'bad_name'; end if;
  if p_dial !~ '^[0-9]{1,6}$' or p_phone !~ '^[0-9]{5,14}$' then raise exception 'bad_phone'; end if;
  insert into public.rsvps (name, attending, country, dial, phone, plus_one)
  values (btrim(p_name), coalesce(p_attending, false), left(coalesce(p_country, ''), 60), p_dial, p_phone, coalesce(p_attending, false) and coalesce(p_plus_one, false))
  on conflict (dial, phone) do update set
    name = excluded.name, attending = excluded.attending, country = excluded.country,
    plus_one = excluded.plus_one, updated_at = now();
end
$$;
revoke all on function public.submit_rsvp(text, boolean, text, text, text, boolean) from public;
grant execute on function public.submit_rsvp(text, boolean, text, text, text, boolean) to anon, authenticated;
