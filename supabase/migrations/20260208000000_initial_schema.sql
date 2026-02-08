-- ============================================================
-- Fitness Coach – Phase 1: Auth-ready schema with RLS
-- Supabase migration  |  2026-02-08
-- ============================================================

-- 0. Extensions
-- gen_random_uuid() is built-in since PG 13, but ensure pgcrypto
-- is available for older paths.
create extension if not exists "pgcrypto";

-- ============================================================
-- 1. PROFILES
-- ============================================================
create table public.profiles (
  id         uuid primary key references auth.users(id) on delete cascade,
  name       text,
  timezone   text not null default 'UTC',
  created_at timestamptz not null default now()
);

-- ============================================================
-- 2. WORKOUTS
-- ============================================================
create table public.workouts (
  id              uuid primary key default gen_random_uuid(),
  user_id         uuid not null references auth.users(id) on delete cascade,
  source          text not null check (source in ('manual','strava','coros','garmin','polar','suunto','apple_health')),
  external_id     text,
  sport           text not null check (sport in ('running','cycling','swimming','strength','hiking','walking','yoga','other')),
  start_time      timestamptz not null,
  duration_sec    int,
  distance_m      numeric,
  avg_hr          int,
  avg_pace_sec_km numeric,
  elevation_m     numeric,
  raw_json        jsonb,
  created_at      timestamptz not null default now(),

  unique (source, external_id, user_id)
);

create index idx_workouts_user_start on public.workouts (user_id, start_time desc);

-- ============================================================
-- 3. BODY METRICS
-- ============================================================
create table public.body_metrics (
  id           uuid primary key default gen_random_uuid(),
  user_id      uuid not null references auth.users(id) on delete cascade,
  source       text not null check (source in ('manual','omron','withings','apple_health','garmin','other')),
  measure_date date not null,
  weight_kg    numeric,
  body_fat_pct numeric,
  muscle_pct   numeric,
  water_pct    numeric,
  raw_json     jsonb,
  created_at   timestamptz not null default now(),

  unique (user_id, source, measure_date)
);

create index idx_body_metrics_user_date on public.body_metrics (user_id, measure_date desc);

-- ============================================================
-- 4. PLAN WEEKS
-- ============================================================
create table public.plan_weeks (
  id              uuid primary key default gen_random_uuid(),
  user_id         uuid not null references auth.users(id) on delete cascade,
  week_start_date date not null,
  goal_text       text,
  notes           text,
  created_at      timestamptz not null default now(),

  unique (user_id, week_start_date)
);

create index idx_plan_weeks_user_week on public.plan_weeks (user_id, week_start_date desc);

-- ============================================================
-- 5. PLAN SESSIONS
-- ============================================================
create table public.plan_sessions (
  id                  uuid primary key default gen_random_uuid(),
  plan_week_id        uuid not null references public.plan_weeks(id) on delete cascade,
  user_id             uuid not null references auth.users(id) on delete cascade,
  session_date        date not null,
  sport               text not null check (sport in ('running','cycling','swimming','strength','hiking','walking','yoga','other')),
  session_type        text,
  target_duration_min numeric,
  target_distance_km  numeric,
  target_intensity    text,
  status              text not null default 'planned' check (status in ('planned','done','skipped')),
  linked_workout_id   uuid references public.workouts(id) on delete set null,
  notes               text,
  created_at          timestamptz not null default now()
);

create index idx_plan_sessions_user_date on public.plan_sessions (user_id, session_date desc);
create index idx_plan_sessions_week     on public.plan_sessions (plan_week_id);

-- ============================================================
-- 6. DERIVED DAILY SCORES
-- ============================================================
create table public.derived_daily (
  id                uuid primary key default gen_random_uuid(),
  user_id           uuid not null references auth.users(id) on delete cascade,
  day_date          date not null,
  recovery_score    numeric check (recovery_score between 0 and 100),
  fitness_score     numeric check (fitness_score between 0 and 100),
  adherence_week_pct numeric check (adherence_week_pct between 0 and 100),
  notes             text,
  computed_from     jsonb,
  created_at        timestamptz not null default now(),

  unique (user_id, day_date)
);

create index idx_derived_daily_user_day on public.derived_daily (user_id, day_date desc);

-- ============================================================
-- 7. INSIGHTS
-- ============================================================
create table public.insights (
  id               uuid primary key default gen_random_uuid(),
  user_id          uuid not null references auth.users(id) on delete cascade,
  day_date         date not null,
  type             text not null check (type in ('warning','praise','recommendation','note')),
  title            text not null,
  body             text,
  related_entities jsonb,
  is_read          boolean not null default false,
  created_at       timestamptz not null default now()
);

create index idx_insights_user_day on public.insights (user_id, day_date desc);

-- ============================================================
-- 8. CHAT MESSAGES
-- ============================================================
create table public.chat_messages (
  id               uuid primary key default gen_random_uuid(),
  user_id          uuid not null references auth.users(id) on delete cascade,
  created_at       timestamptz not null default now(),
  role             text not null check (role in ('user','assistant','system')),
  content          text not null,
  context_snapshot jsonb
);

create index idx_chat_messages_user_time on public.chat_messages (user_id, created_at desc);

-- ============================================================
-- 9. ENABLE ROW LEVEL SECURITY ON ALL TABLES
-- ============================================================
alter table public.profiles      enable row level security;
alter table public.workouts      enable row level security;
alter table public.body_metrics  enable row level security;
alter table public.plan_weeks    enable row level security;
alter table public.plan_sessions enable row level security;
alter table public.derived_daily enable row level security;
alter table public.insights      enable row level security;
alter table public.chat_messages enable row level security;

-- ============================================================
-- 10. RLS POLICIES
-- ============================================================

-- profiles: PK is the user's own id
create policy "profiles_select_own" on public.profiles
  for select using (id = auth.uid());
create policy "profiles_insert_own" on public.profiles
  for insert with check (id = auth.uid());
create policy "profiles_update_own" on public.profiles
  for update using (id = auth.uid()) with check (id = auth.uid());
create policy "profiles_delete_own" on public.profiles
  for delete using (id = auth.uid());

-- workouts
create policy "workouts_select_own" on public.workouts
  for select using (user_id = auth.uid());
create policy "workouts_insert_own" on public.workouts
  for insert with check (user_id = auth.uid());
create policy "workouts_update_own" on public.workouts
  for update using (user_id = auth.uid()) with check (user_id = auth.uid());
create policy "workouts_delete_own" on public.workouts
  for delete using (user_id = auth.uid());

-- body_metrics
create policy "body_metrics_select_own" on public.body_metrics
  for select using (user_id = auth.uid());
create policy "body_metrics_insert_own" on public.body_metrics
  for insert with check (user_id = auth.uid());
create policy "body_metrics_update_own" on public.body_metrics
  for update using (user_id = auth.uid()) with check (user_id = auth.uid());
create policy "body_metrics_delete_own" on public.body_metrics
  for delete using (user_id = auth.uid());

-- plan_weeks
create policy "plan_weeks_select_own" on public.plan_weeks
  for select using (user_id = auth.uid());
create policy "plan_weeks_insert_own" on public.plan_weeks
  for insert with check (user_id = auth.uid());
create policy "plan_weeks_update_own" on public.plan_weeks
  for update using (user_id = auth.uid()) with check (user_id = auth.uid());
create policy "plan_weeks_delete_own" on public.plan_weeks
  for delete using (user_id = auth.uid());

-- plan_sessions
create policy "plan_sessions_select_own" on public.plan_sessions
  for select using (user_id = auth.uid());
create policy "plan_sessions_insert_own" on public.plan_sessions
  for insert with check (user_id = auth.uid());
create policy "plan_sessions_update_own" on public.plan_sessions
  for update using (user_id = auth.uid()) with check (user_id = auth.uid());
create policy "plan_sessions_delete_own" on public.plan_sessions
  for delete using (user_id = auth.uid());

-- derived_daily
create policy "derived_daily_select_own" on public.derived_daily
  for select using (user_id = auth.uid());
create policy "derived_daily_insert_own" on public.derived_daily
  for insert with check (user_id = auth.uid());
create policy "derived_daily_update_own" on public.derived_daily
  for update using (user_id = auth.uid()) with check (user_id = auth.uid());
create policy "derived_daily_delete_own" on public.derived_daily
  for delete using (user_id = auth.uid());

-- insights
create policy "insights_select_own" on public.insights
  for select using (user_id = auth.uid());
create policy "insights_insert_own" on public.insights
  for insert with check (user_id = auth.uid());
create policy "insights_update_own" on public.insights
  for update using (user_id = auth.uid()) with check (user_id = auth.uid());
create policy "insights_delete_own" on public.insights
  for delete using (user_id = auth.uid());

-- chat_messages
create policy "chat_messages_select_own" on public.chat_messages
  for select using (user_id = auth.uid());
create policy "chat_messages_insert_own" on public.chat_messages
  for insert with check (user_id = auth.uid());
create policy "chat_messages_update_own" on public.chat_messages
  for update using (user_id = auth.uid()) with check (user_id = auth.uid());
create policy "chat_messages_delete_own" on public.chat_messages
  for delete using (user_id = auth.uid());
