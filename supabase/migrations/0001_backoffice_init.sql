-- Kaizen Capital Group — member back office schema
-- Target: the KAIZEN Supabase project ONLY (support@kaizencapitalgrp.com).
-- NEVER apply this to the KairosX project (KCG-PM org / predictkairos@gmail.com).
-- Pricing, tier gating and content are all DATA here, so product decisions
-- (tier prices, which signals/courses are gated) are set by rows, not code.

create extension if not exists "pgcrypto";

-- ---------------------------------------------------------------------------
-- Membership tiers  (pricing lives here, not hardcoded in the UI)
-- ---------------------------------------------------------------------------
create table if not exists public.membership_tiers (
  id            text primary key,              -- 'apprentice' | 'cohort' | 'inner_circle'
  name          text not null,
  price_monthly numeric(10,2),
  rank          int  not null,                 -- gating order; higher = more access
  features      jsonb not null default '[]'::jsonb,
  sort          int  not null default 0,
  created_at    timestamptz not null default now()
);

-- ---------------------------------------------------------------------------
-- Member profile  (extends auth.users)
-- ---------------------------------------------------------------------------
create table if not exists public.profiles (
  id                uuid primary key references auth.users(id) on delete cascade,
  email             text,
  full_name         text,
  telegram          text,
  tier_id           text references public.membership_tiers(id),
  status            text not null default 'active',   -- active | pending | suspended
  is_admin          boolean not null default false,
  allocated_capital numeric(14,2) default 0,
  created_at        timestamptz not null default now(),
  updated_at        timestamptz not null default now()
);

-- ---------------------------------------------------------------------------
-- Signals
-- ---------------------------------------------------------------------------
create table if not exists public.signals (
  id           uuid primary key default gen_random_uuid(),
  asset        text not null,
  direction    text not null check (direction in ('buy','sell')),
  entry        numeric,
  stop_loss    numeric,
  take_profit  numeric,
  rr           numeric,
  status       text not null default 'open' check (status in ('open','tp_hit','closed','stopped')),
  result_pips  numeric,
  min_rank     int  not null default 0,        -- tier gating: 0 = every member sees it
  notes        text,
  published_at timestamptz not null default now()
);
create index if not exists signals_published_idx on public.signals (published_at desc);

-- ---------------------------------------------------------------------------
-- Courses / lessons / progress
-- ---------------------------------------------------------------------------
create table if not exists public.courses (
  id           uuid primary key default gen_random_uuid(),
  slug         text unique not null,
  title        text not null,
  description  text,
  level        text,                            -- beginner|core|signature|advanced|guest|partner
  instructor   text,
  lesson_count int  default 0,
  min_rank     int  not null default 0,
  sort         int  not null default 0,
  is_published boolean not null default true,
  created_at   timestamptz not null default now()
);

create table if not exists public.lessons (
  id          uuid primary key default gen_random_uuid(),
  course_id   uuid not null references public.courses(id) on delete cascade,
  title       text not null,
  video_url   text,
  resource_url text,
  duration_min int,
  sort        int not null default 0
);

create table if not exists public.course_progress (
  user_id      uuid not null references auth.users(id) on delete cascade,
  lesson_id    uuid not null references public.lessons(id) on delete cascade,
  completed_at timestamptz not null default now(),
  primary key (user_id, lesson_id)
);

-- ---------------------------------------------------------------------------
-- Mentors + live academy sessions
-- ---------------------------------------------------------------------------
create table if not exists public.mentors (
  id      uuid primary key default gen_random_uuid(),
  name    text not null,
  role    text,
  tags    text[] default '{}',
  initial text,
  sort    int not null default 0
);

create table if not exists public.academy_sessions (
  id          uuid primary key default gen_random_uuid(),
  title       text not null,
  description text,
  starts_at   timestamptz,
  kind        text,                             -- cohort|breakdown|game_plan|one_on_one
  min_rank    int not null default 0,
  join_url    text
);

-- ---------------------------------------------------------------------------
-- Helper: the signed-in member's tier rank (0 if none)
-- ---------------------------------------------------------------------------
create or replace function public.current_rank()
returns int language sql stable security definer set search_path = public as $$
  select coalesce(
    (select t.rank from public.profiles p
       join public.membership_tiers t on t.id = p.tier_id
     where p.id = auth.uid()), 0);
$$;

create or replace function public.is_admin()
returns boolean language sql stable security definer set search_path = public as $$
  select coalesce((select is_admin from public.profiles where id = auth.uid()), false);
$$;

-- ---------------------------------------------------------------------------
-- updated_at trigger for profiles
-- ---------------------------------------------------------------------------
create or replace function public.touch_updated_at()
returns trigger language plpgsql as $$
begin new.updated_at = now(); return new; end; $$;

drop trigger if exists profiles_touch on public.profiles;
create trigger profiles_touch before update on public.profiles
  for each row execute function public.touch_updated_at();

-- Auto-create a profile row when a new auth user signs up
create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  insert into public.profiles (id, email, full_name)
  values (new.id, new.email, new.raw_user_meta_data->>'full_name')
  on conflict (id) do nothing;
  return new;
end; $$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created after insert on auth.users
  for each row execute function public.handle_new_user();

-- ---------------------------------------------------------------------------
-- Row Level Security
-- ---------------------------------------------------------------------------
alter table public.membership_tiers  enable row level security;
alter table public.profiles          enable row level security;
alter table public.signals           enable row level security;
alter table public.courses           enable row level security;
alter table public.lessons           enable row level security;
alter table public.course_progress   enable row level security;
alter table public.mentors           enable row level security;
alter table public.academy_sessions  enable row level security;

-- Reference content any signed-in member can read
create policy tiers_read   on public.membership_tiers for select to authenticated using (true);
create policy mentors_read on public.mentors          for select to authenticated using (true);

-- Profiles: a member sees and edits only their own row; admins see all
create policy profiles_self_read   on public.profiles for select to authenticated using (id = auth.uid() or public.is_admin());
create policy profiles_self_update on public.profiles for update to authenticated using (id = auth.uid()) with check (id = auth.uid());
create policy profiles_admin_all   on public.profiles for all    to authenticated using (public.is_admin()) with check (public.is_admin());

-- Signals / courses / sessions: visible when the member's tier rank clears min_rank
create policy signals_read on public.signals for select to authenticated
  using (min_rank <= public.current_rank() or public.is_admin());
create policy courses_read on public.courses for select to authenticated
  using (is_published and (min_rank <= public.current_rank() or public.is_admin()));
create policy sessions_read on public.academy_sessions for select to authenticated
  using (min_rank <= public.current_rank() or public.is_admin());

-- Lessons readable when their parent course is readable
create policy lessons_read on public.lessons for select to authenticated
  using (exists (
    select 1 from public.courses c
    where c.id = lessons.course_id
      and c.is_published
      and (c.min_rank <= public.current_rank() or public.is_admin())));

-- A member manages only their own progress
create policy progress_own on public.course_progress for all to authenticated
  using (user_id = auth.uid()) with check (user_id = auth.uid());

-- Admin write access to all content tables
create policy signals_admin  on public.signals          for all to authenticated using (public.is_admin()) with check (public.is_admin());
create policy courses_admin  on public.courses          for all to authenticated using (public.is_admin()) with check (public.is_admin());
create policy lessons_admin  on public.lessons          for all to authenticated using (public.is_admin()) with check (public.is_admin());
create policy mentors_admin  on public.mentors          for all to authenticated using (public.is_admin()) with check (public.is_admin());
create policy tiers_admin    on public.membership_tiers for all to authenticated using (public.is_admin()) with check (public.is_admin());
create policy sessions_admin on public.academy_sessions for all to authenticated using (public.is_admin()) with check (public.is_admin());
