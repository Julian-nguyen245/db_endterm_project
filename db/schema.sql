-- =====================================================================
-- FlowSpace (bản đồ án CSDL) - lược đồ PostgreSQL
-- Rút gọn từ supabase/migrations/0001..0013 của dự án gốc:
--   * bỏ auth.users / RLS / RPC của Supabase,
--   * tự quản lý tài khoản bằng bảng `users` (mật khẩu băm bằng pgcrypto),
--   * chỉ giữ các chức năng: Timetable, Goals, Tasks, Notes (+ ghi nhận thời gian).
-- Chạy lại file này sẽ XÓA và tạo lại toàn bộ bảng.
-- =====================================================================

set client_encoding = 'UTF8';   -- file lưu UTF-8 (cần cho psql trên Windows)

drop schema if exists public cascade;
create schema public;

create extension if not exists pgcrypto;

-- ---------- users: tài khoản + cài đặt (gộp bảng settings gốc) ----------
create table users (
  id               uuid primary key default gen_random_uuid(),
  username         text not null unique check (length(username) between 2 and 30),
  password_hash    text not null,                       -- crypt(mật khẩu, gen_salt('bf'))
  display_name     text not null,
  theme            text not null default 'light' check (theme in ('light','dark')),
  work_start_hour  smallint not null default 7  check (work_start_hour between 0 and 23),
  work_end_hour    smallint not null default 22 check (work_end_hour between 1 and 24),
  created_at       timestamptz not null default now(),
  check (work_end_hour > work_start_hour)
);

-- ---------- auth_sessions: phiên đăng nhập (token gửi kèm mỗi request) ----------
create table auth_sessions (
  token       text primary key,
  user_id     uuid not null references users(id) on delete cascade,
  created_at  timestamptz not null default now()
);

-- ---------- progress_tasks: mục tiêu (Goals); mục tiêu con qua parent_goal_id ----------
create table progress_tasks (
  id                    uuid primary key default gen_random_uuid(),
  user_id               uuid not null references users(id) on delete cascade,
  parent_goal_id        uuid references progress_tasks(id) on delete set null,
  title                 text not null,
  description           text,
  target_minutes        integer check (target_minutes > 0),          -- NULL = không đặt tổng giờ
  weekly_target_minutes integer check (weekly_target_minutes > 0),
  actual_minutes        integer not null default 0,                  -- do trigger cập nhật từ time_sessions
  duration_days         integer check (duration_days > 0),           -- NULL = không hết hạn
  category              text,
  color                 text,
  created_at            timestamptz not null default now(),
  updated_at            timestamptz not null default now()
);
create index progress_tasks_user_idx   on progress_tasks (user_id);
create index progress_tasks_parent_idx on progress_tasks (parent_goal_id);

-- ---------- tasks: công việc (có ngày dự kiến và/hoặc hạn chót) ----------
create table tasks (
  id                uuid primary key default gen_random_uuid(),
  user_id           uuid not null references users(id) on delete cascade,
  progress_task_id  uuid references progress_tasks(id) on delete set null,
  title             text not null,
  description       text,
  completed         boolean not null default false,
  date              date,                                           -- ngày dự kiến làm
  deadline          date,                                           -- hạn chót
  priority          text not null default 'medium' check (priority in ('low','medium','high')),
  estimated_minutes integer check (estimated_minutes > 0),
  actual_minutes    integer not null default 0,                     -- do trigger cập nhật
  category          text,
  completed_at      timestamptz,
  created_at        timestamptz not null default now(),
  updated_at        timestamptz not null default now(),
  constraint tasks_needs_date_or_deadline check (date is not null or deadline is not null)
);
create index tasks_user_date_idx on tasks (user_id, date);

-- ---------- calendar_events: khối lịch một lần trên Timetable ----------
create table calendar_events (
  id          uuid primary key default gen_random_uuid(),
  user_id     uuid not null references users(id) on delete cascade,
  task_id     uuid references tasks(id) on delete set null,
  title       text not null,
  description text,
  date        date not null,
  start_time  time not null,
  end_time    time not null,
  color       text,
  category    text,
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now(),
  check (end_time > start_time)
);
create index calendar_events_user_date_idx on calendar_events (user_id, date);

-- ---------- fixed_schedule_items: lịch cố định, lặp lại hằng tuần ----------
create table fixed_schedule_items (
  id           uuid primary key default gen_random_uuid(),
  user_id      uuid not null references users(id) on delete cascade,
  day_of_week  smallint not null check (day_of_week between 0 and 6),   -- 0=Thứ Hai ... 6=Chủ Nhật
  title        text not null,
  description  text,
  start_time   time not null,
  end_time     time not null,
  color        text,
  category     text,
  start_week   date not null default date_trunc('week', current_date)::date,  -- thứ Hai của tuần đầu tiên áp dụng
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now(),
  check (end_time > start_time)
);
comment on column fixed_schedule_items.day_of_week is
  '0=Thứ Hai ... 6=Chủ Nhật (khác EXTRACT(DOW) của Postgres, vốn 0=Chủ Nhật).';

-- ---------- time_sessions: các lần ghi nhận thời gian làm việc ----------
create table time_sessions (
  id                uuid primary key default gen_random_uuid(),
  user_id           uuid not null references users(id) on delete cascade,
  progress_task_id  uuid references progress_tasks(id) on delete set null,
  task_id           uuid references tasks(id) on delete set null,
  title             text not null,
  start_time        timestamptz not null default now(),
  duration_minutes  integer not null check (duration_minutes > 0),
  note              text
);
create index time_sessions_user_idx on time_sessions (user_id);

-- ---------- notes: ghi chú, ghim, gắn thẻ (tags là mảng) ----------
create table notes (
  id          uuid primary key default gen_random_uuid(),
  user_id     uuid not null references users(id) on delete cascade,
  title       text not null,
  content     text not null default '',
  tags        text[] not null default '{}',
  pinned      boolean not null default false,
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now()
);
create index notes_user_idx on notes (user_id);

-- =====================================================================
-- Trigger
-- =====================================================================

-- 1) Tự cập nhật updated_at khi UPDATE.
create or replace function set_updated_at() returns trigger language plpgsql as $$
begin
  new.updated_at = now();
  return new;
end $$;

create trigger trg_progress_tasks_updated before update on progress_tasks
  for each row execute function set_updated_at();
create trigger trg_tasks_updated before update on tasks
  for each row execute function set_updated_at();
create trigger trg_notes_updated before update on notes
  for each row execute function set_updated_at();
create trigger trg_calendar_events_updated before update on calendar_events
  for each row execute function set_updated_at();
create trigger trg_fixed_schedule_items_updated before update on fixed_schedule_items
  for each row execute function set_updated_at();

-- 2) Ghi completed_at khi tick/bỏ tick hoàn thành một task.
create or replace function set_task_completed_at() returns trigger language plpgsql as $$
begin
  if new.completed and (tg_op = 'INSERT' or not old.completed) then
    new.completed_at = now();
  elsif not new.completed then
    new.completed_at = null;
  end if;
  return new;
end $$;

create trigger trg_tasks_completed_at before insert or update of completed on tasks
  for each row execute function set_task_completed_at();

-- 3) Giữ actual_minutes của goal/task luôn bằng tổng duration_minutes của các phiên.
--    (thay cho hàm RPC stop_timer / add_time_session / delete_time_session của bản gốc)
create or replace function sync_session_minutes() returns trigger language plpgsql as $$
begin
  if tg_op in ('UPDATE','DELETE') then
    update progress_tasks set actual_minutes = greatest(0, actual_minutes - old.duration_minutes)
      where id = old.progress_task_id;
    update tasks set actual_minutes = greatest(0, actual_minutes - old.duration_minutes)
      where id = old.task_id;
  end if;
  if tg_op in ('INSERT','UPDATE') then
    update progress_tasks set actual_minutes = actual_minutes + new.duration_minutes
      where id = new.progress_task_id;
    update tasks set actual_minutes = actual_minutes + new.duration_minutes
      where id = new.task_id;
  end if;
  return null;
end $$;

create trigger trg_time_sessions_sync after insert or update or delete on time_sessions
  for each row execute function sync_session_minutes();
