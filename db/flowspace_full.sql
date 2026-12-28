-- =====================================================================
-- FlowSpace - đồ án cuối kỳ môn Cơ sở dữ liệu (PostgreSQL 16)
-- File gộp gồm 3 phần, chạy theo thứ tự:
--   PHẦN 1. Lược đồ: bảng, ràng buộc, index, trigger   (db/schema.sql)
--   PHẦN 2. Dữ liệu mẫu: 5 người dùng                 (db/seed.sql)
--   PHẦN 3. Truy vấn mẫu, báo cáo thống kê, minh họa
--           ràng buộc và trigger                       (db/queries.sql)
--
-- Cách chạy (tạo một database MỚI rồi nạp file):
--   createdb -U postgres flowspace
--   psql -U postgres -d flowspace -f flowspace_full.sql
-- Trên Windows cmd, gõ "chcp 65001" trước để hiển thị tiếng Việt đúng.
--
-- LƯU Ý: phần 1 chạy "drop schema public cascade", tức là XÓA toàn bộ bảng
-- đang có trong database. Hãy chạy trên một database mới, trống.
-- Cần extension pgcrypto (có sẵn trong bản cài PostgreSQL chuẩn) để băm mật khẩu.
-- Dữ liệu mẫu tính ngày theo current_date / now(), nên chạy hôm nào cũng có
-- task quá hạn, lịch tuần này, ... Mật khẩu các tài khoản mẫu: 123456.
-- =====================================================================

set client_encoding = 'UTF8';



-- #####################################################################
-- PHẦN 1. LƯỢC ĐỒ: bảng, ràng buộc, index, trigger
-- #####################################################################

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


-- #####################################################################
-- PHẦN 2. DỮ LIỆU MẪU: 5 người dùng (an, binh, cuong, dung, em)
-- #####################################################################

-- Dữ liệu mẫu: 5 người dùng, mật khẩu đều là 123456.
-- an / binh là dữ liệu ban đầu; cuong / dung / em được bổ sung ở cuối file cho phần thống kê.
-- Ngày tháng tính theo tuần hiện tại nên khi demo luôn có dữ liệu để xem.

set client_encoding = 'UTF8';   -- file lưu UTF-8 (cần cho psql trên Windows)

insert into users (id, username, password_hash, display_name, theme) values
  ('00000000-0000-0000-0000-0000000000a1', 'an',   crypt('123456', gen_salt('bf')), 'Nguyễn Văn An', 'light'),
  ('00000000-0000-0000-0000-0000000000b2', 'binh', crypt('123456', gen_salt('bf')), 'Trần Thị Bình', 'dark');

-- ===== Goals =====
insert into progress_tasks (id, user_id, parent_goal_id, title, description, target_minutes, weekly_target_minutes, duration_days, category, color) values
  ('10000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-0000000000a1', null,
   'Học Cơ sở dữ liệu', 'Ôn thi cuối kì và làm đồ án', 6000, 600, 60, 'Study', 'Sky'),
  ('10000000-0000-0000-0000-000000000002', '00000000-0000-0000-0000-0000000000a1', '10000000-0000-0000-0000-000000000001',
   'Thiết kế ER diagram', null, 1200, null, null, 'Study', 'Sky'),
  ('10000000-0000-0000-0000-000000000003', '00000000-0000-0000-0000-0000000000a1', '10000000-0000-0000-0000-000000000001',
   'Viết SQL và truy vấn', null, 1800, null, null, 'Coding', 'Purple'),
  ('10000000-0000-0000-0000-000000000004', '00000000-0000-0000-0000-0000000000a1', null,
   'Chạy bộ 5km mỗi tuần', null, null, 180, null, 'Health', 'Emerald'),
  ('20000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-0000000000b2', null,
   'Đọc 12 cuốn sách trong năm', null, 7200, 240, 365, 'Reading', 'Amber'),
  ('20000000-0000-0000-0000-000000000002', '00000000-0000-0000-0000-0000000000b2', null,
   'Luyện IELTS 7.0', 'Mục tiêu thi tháng sau', 9000, 420, 90, 'Study', 'Rose');

-- ===== Tasks =====
insert into tasks (id, user_id, progress_task_id, title, description, completed, date, deadline, priority, estimated_minutes, category) values
  ('11000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-0000000000a1', '10000000-0000-0000-0000-000000000002',
   'Vẽ ER diagram dạng Chen', null, true,  current_date - 1, null, 'high', 120, 'Study'),
  ('11000000-0000-0000-0000-000000000002', '00000000-0000-0000-0000-0000000000a1', '10000000-0000-0000-0000-000000000003',
   'Viết schema.sql', 'Bảng, khóa ngoại, trigger', false, current_date, current_date + 2, 'high', 90, 'Coding'),
  ('11000000-0000-0000-0000-000000000003', '00000000-0000-0000-0000-0000000000a1', '10000000-0000-0000-0000-000000000003',
   'Chuẩn bị truy vấn demo', null, false, current_date + 1, null, 'medium', 60, 'Coding'),
  ('11000000-0000-0000-0000-000000000004', '00000000-0000-0000-0000-0000000000a1', null,
   'Nộp báo cáo cuối kì', null, false, null, current_date + 5, 'high', null, 'Study'),
  ('11000000-0000-0000-0000-000000000005', '00000000-0000-0000-0000-0000000000a1', '10000000-0000-0000-0000-000000000004',
   'Chạy bộ buổi sáng', null, false, current_date, null, 'low', 40, 'Health'),
  ('21000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-0000000000b2', '20000000-0000-0000-0000-000000000002',
   'Làm đề Reading số 3', null, false, current_date, null, 'high', 60, 'Study'),
  ('21000000-0000-0000-0000-000000000002', '00000000-0000-0000-0000-0000000000b2', '20000000-0000-0000-0000-000000000001',
   'Đọc 30 trang "Atomic Habits"', null, false, current_date + 1, null, 'medium', 45, 'Reading'),
  ('21000000-0000-0000-0000-000000000003', '00000000-0000-0000-0000-0000000000b2', null,
   'Đăng ký lịch thi IELTS', null, false, null, current_date + 3, 'high', null, 'General');

-- ===== Timetable: lịch cố định hằng tuần (0 = Thứ Hai) =====
insert into fixed_schedule_items (user_id, day_of_week, title, start_time, end_time, color, category) values
  ('00000000-0000-0000-0000-0000000000a1', 0, 'Lớp Cơ sở dữ liệu', '07:30', '09:30', 'Sky',     'Study'),
  ('00000000-0000-0000-0000-0000000000a1', 2, 'Lớp Cơ sở dữ liệu', '07:30', '09:30', 'Sky',     'Study'),
  ('00000000-0000-0000-0000-0000000000a1', 4, 'Thực hành Lập trình', '13:00', '16:00', 'Purple', 'Coding'),
  ('00000000-0000-0000-0000-0000000000b2', 1, 'Lớp IELTS',           '18:30', '20:30', 'Rose',   'Study'),
  ('00000000-0000-0000-0000-0000000000b2', 3, 'Lớp IELTS',           '18:30', '20:30', 'Rose',   'Study');

-- ===== Timetable: khối lịch một lần trong tuần này =====
insert into calendar_events (user_id, task_id, title, date, start_time, end_time, color, category) values
  ('00000000-0000-0000-0000-0000000000a1', '11000000-0000-0000-0000-000000000002', 'Viết schema.sql',
     current_date, '14:00', '15:30', 'Purple', 'Coding'),
  ('00000000-0000-0000-0000-0000000000a1', '11000000-0000-0000-0000-000000000005', 'Chạy bộ buổi sáng',
     current_date, '07:00', '07:45', 'Emerald', 'Health'),
  ('00000000-0000-0000-0000-0000000000a1', null, 'Họp nhóm đồ án',
     current_date + 1, '19:00', '20:00', 'Amber', 'General'),
  ('00000000-0000-0000-0000-0000000000b2', '21000000-0000-0000-0000-000000000001', 'Làm đề Reading',
     current_date, '09:00', '10:00', 'Rose', 'Study'),
  ('00000000-0000-0000-0000-0000000000b2', null, 'Đọc sách ở quán cà phê',
     current_date + 1, '15:00', '16:00', 'Amber', 'Reading');

-- ===== Ghi nhận thời gian (trigger tự cộng vào actual_minutes của goal/task) =====
insert into time_sessions (user_id, progress_task_id, task_id, title, start_time, duration_minutes, note) values
  ('00000000-0000-0000-0000-0000000000a1', '10000000-0000-0000-0000-000000000002', '11000000-0000-0000-0000-000000000001',
     'Vẽ ER diagram dạng Chen', now() - interval '1 day', 110, 'Xong bản nháp'),
  ('00000000-0000-0000-0000-0000000000a1', '10000000-0000-0000-0000-000000000003', '11000000-0000-0000-0000-000000000002',
     'Viết schema.sql', now() - interval '3 hours', 45, null),
  ('00000000-0000-0000-0000-0000000000a1', '10000000-0000-0000-0000-000000000003', null,
     'Luyện truy vấn JOIN', now() - interval '2 days', 60, null),
  ('00000000-0000-0000-0000-0000000000a1', '10000000-0000-0000-0000-000000000004', null,
     'Chạy bộ', now() - interval '1 day', 35, null),
  ('00000000-0000-0000-0000-0000000000b2', '20000000-0000-0000-0000-000000000001', null,
     'Đọc "Sapiens"', now() - interval '1 day', 50, null),
  ('00000000-0000-0000-0000-0000000000b2', '20000000-0000-0000-0000-000000000002', null,
     'Luyện Listening', now() - interval '2 days', 70, null);

-- ===== Notes =====
insert into notes (user_id, title, content, tags, pinned) values
  ('00000000-0000-0000-0000-0000000000a1', 'Ý chính khi demo',
   E'1. Đăng nhập bằng 2 user khác nhau.\n2. Sửa một task trên web rồi mở bảng tasks trong DB.\n3. Chạy db/queries.sql.', '{demo,csdl}', true),
  ('00000000-0000-0000-0000-0000000000a1', 'Chuẩn hóa dữ liệu',
   'Bảng users gộp cả cài đặt; actual_minutes là dữ liệu suy diễn nên dùng trigger để đồng bộ.', '{csdl}', false),
  ('00000000-0000-0000-0000-0000000000b2', 'Từ vựng IELTS tuần này',
   E'- mitigate: giảm nhẹ\n- ubiquitous: có mặt khắp nơi', '{ielts}', true);

-- =====================================================================
-- Bổ sung cho phần thống kê (báo cáo cuối kỳ): thêm 3 user cuong / dung / em,
-- mật khẩu 123456. Các phiên ghi nhận thời gian rải trong 4 tuần gần nhất để
-- các truy vấn thống kê theo tuần / theo thứ có số liệu.
-- Không chèn actual_minutes: trigger trg_time_sessions_sync tự cộng.
-- =====================================================================

insert into users (id, username, password_hash, display_name, theme) values
  ('00000000-0000-0000-0000-0000000000c3', 'cuong', crypt('123456', gen_salt('bf')), 'Nguyễn Hữu Cường', 'dark'),
  ('00000000-0000-0000-0000-0000000000d4', 'dung',  crypt('123456', gen_salt('bf')), 'Lê Thị Dung',      'light'),
  ('00000000-0000-0000-0000-0000000000e5', 'em',    crypt('123456', gen_salt('bf')), 'Phạm Văn Em',      'light');

insert into progress_tasks (id, user_id, parent_goal_id, title, description, target_minutes, weekly_target_minutes, duration_days, category, color) values
  ('30000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-0000000000c3', null,
   'Làm đồ án Web', 'Ứng dụng quản lý thư viện', 3000, 300, 45, 'Coding', 'Purple'),
  ('30000000-0000-0000-0000-000000000002', '00000000-0000-0000-0000-0000000000c3', '30000000-0000-0000-0000-000000000001',
   'Backend API', null, 1200, null, null, 'Coding', 'Purple'),
  ('30000000-0000-0000-0000-000000000003', '00000000-0000-0000-0000-0000000000c3', null,
   'Tập gym đều đặn', null, null, 240, null, 'Health', 'Emerald'),
  ('40000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-0000000000d4', null,
   'Đọc sách kỹ năng', null, 3000, 180, null, 'Reading', 'Amber'),
  ('40000000-0000-0000-0000-000000000002', '00000000-0000-0000-0000-0000000000d4', null,
   'Thực tập tại công ty', 'Thực tập 2 tháng', 4800, 900, 60, 'Work', 'Sky'),
  ('40000000-0000-0000-0000-000000000003', '00000000-0000-0000-0000-0000000000d4', '40000000-0000-0000-0000-000000000002',
   'Viết báo cáo thực tập', null, 600, null, null, 'Work', 'Sky'),
  ('40000000-0000-0000-0000-000000000004', '00000000-0000-0000-0000-0000000000d4', null,
   'Học tiếng Nhật N4', 'Mới lập kế hoạch, chưa bắt đầu', 3600, 300, 180, 'Study', 'Rose'),
  ('50000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-0000000000e5', null,
   'Ôn thi Giải tích', null, 2400, 360, 30, 'Study', 'Sky'),
  ('50000000-0000-0000-0000-000000000002', '00000000-0000-0000-0000-0000000000e5', '50000000-0000-0000-0000-000000000001',
   'Chương tích phân', null, 600, null, null, 'Study', 'Sky'),
  ('50000000-0000-0000-0000-000000000003', '00000000-0000-0000-0000-0000000000e5', null,
   'Học guitar', null, null, 120, null, 'Hobby', 'Rose');

insert into tasks (id, user_id, progress_task_id, title, description, completed, date, deadline, priority, estimated_minutes, category) values
  ('31000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-0000000000c3', '30000000-0000-0000-0000-000000000002',
   'Thiết kế API đăng nhập', null, true,  current_date - 10, null, 'high', 120, 'Coding'),
  ('31000000-0000-0000-0000-000000000002', '00000000-0000-0000-0000-0000000000c3', '30000000-0000-0000-0000-000000000002',
   'Viết test cho API', null, false, current_date - 3, current_date - 1, 'high', 90, 'Coding'),
  ('31000000-0000-0000-0000-000000000003', '00000000-0000-0000-0000-0000000000c3', '30000000-0000-0000-0000-000000000001',
   'Deploy lên server', null, false, null, current_date + 4, 'medium', 60, 'Coding'),
  ('31000000-0000-0000-0000-000000000004', '00000000-0000-0000-0000-0000000000c3', '30000000-0000-0000-0000-000000000003',
   'Tập ngực - vai', null, true,  current_date - 2, null, 'low', 60, 'Health'),
  ('31000000-0000-0000-0000-000000000005', '00000000-0000-0000-0000-0000000000c3', '30000000-0000-0000-0000-000000000001',
   'Sửa lỗi giao diện trang chủ', null, true, current_date - 5, null, 'medium', 45, 'Coding'),
  ('41000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-0000000000d4', '40000000-0000-0000-0000-000000000001',
   'Đọc "Đắc nhân tâm"', null, true,  current_date - 12, null, 'low', 300, 'Reading'),
  ('41000000-0000-0000-0000-000000000002', '00000000-0000-0000-0000-0000000000d4', '40000000-0000-0000-0000-000000000002',
   'Viết nhật ký thực tập tuần 3', null, true, current_date - 7, null, 'medium', 60, 'Work'),
  ('41000000-0000-0000-0000-000000000003', '00000000-0000-0000-0000-0000000000d4', '40000000-0000-0000-0000-000000000003',
   'Nộp báo cáo thực tập giữa kỳ', null, false, current_date - 6, current_date - 2, 'high', 180, 'Work'),
  ('41000000-0000-0000-0000-000000000004', '00000000-0000-0000-0000-0000000000d4', '40000000-0000-0000-0000-000000000004',
   'Ôn bảng chữ Hiragana', null, false, current_date + 2, null, 'medium', 30, 'Study'),
  ('41000000-0000-0000-0000-000000000005', '00000000-0000-0000-0000-0000000000d4', '40000000-0000-0000-0000-000000000002',
   'Họp với mentor', null, true,  current_date - 1, null, 'medium', 60, 'Work'),
  ('51000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-0000000000e5', '50000000-0000-0000-0000-000000000002',
   'Làm bài tập chương 3', null, true,  current_date - 9, null, 'high', 120, 'Study'),
  ('51000000-0000-0000-0000-000000000002', '00000000-0000-0000-0000-0000000000e5', '50000000-0000-0000-0000-000000000001',
   'Giải đề thi năm trước', null, false, current_date - 1, current_date, 'high', 150, 'Study'),
  ('51000000-0000-0000-0000-000000000003', '00000000-0000-0000-0000-0000000000e5', '50000000-0000-0000-0000-000000000003',
   'Tập bài "Canon in D"', null, false, current_date + 1, null, 'low', 30, 'Hobby'),
  ('51000000-0000-0000-0000-000000000004', '00000000-0000-0000-0000-0000000000e5', null,
   'Mua dây đàn mới', null, false, null, current_date - 4, 'low', null, 'General');

insert into fixed_schedule_items (user_id, day_of_week, title, start_time, end_time, color, category) values
  ('00000000-0000-0000-0000-0000000000c3', 1, 'Thực hành Lập trình Web', '13:00', '16:00', 'Purple',  'Coding'),
  ('00000000-0000-0000-0000-0000000000c3', 5, 'Tập gym',                 '17:00', '18:30', 'Emerald', 'Health'),
  ('00000000-0000-0000-0000-0000000000d4', 0, 'Đi thực tập',             '08:00', '12:00', 'Sky',     'Work'),
  ('00000000-0000-0000-0000-0000000000d4', 2, 'Đi thực tập',             '08:00', '12:00', 'Sky',     'Work'),
  ('00000000-0000-0000-0000-0000000000d4', 4, 'Đi thực tập',             '08:00', '12:00', 'Sky',     'Work'),
  ('00000000-0000-0000-0000-0000000000e5', 3, 'Lớp Giải tích',           '09:30', '11:30', 'Sky',     'Study'),
  ('00000000-0000-0000-0000-0000000000e5', 6, 'Tập guitar',              '20:00', '21:00', 'Rose',    'Hobby');

insert into calendar_events (user_id, task_id, title, date, start_time, end_time, color, category) values
  ('00000000-0000-0000-0000-0000000000c3', null, 'Code review với nhóm',
     current_date, '20:00', '21:00', 'Purple', 'Coding'),
  ('00000000-0000-0000-0000-0000000000d4', '41000000-0000-0000-0000-000000000004', 'Ôn bảng chữ Hiragana',
     current_date + 2, '19:00', '19:30', 'Rose', 'Study'),
  ('00000000-0000-0000-0000-0000000000e5', '51000000-0000-0000-0000-000000000002', 'Giải đề thi năm trước',
     current_date, '14:00', '16:30', 'Sky', 'Study');

insert into time_sessions (user_id, progress_task_id, task_id, title, start_time, duration_minutes, note) values
  -- cuong
  ('00000000-0000-0000-0000-0000000000c3', '30000000-0000-0000-0000-000000000002', '31000000-0000-0000-0000-000000000001',
     'Thiết kế API đăng nhập', now() - interval '25 days', 90, null),
  ('00000000-0000-0000-0000-0000000000c3', '30000000-0000-0000-0000-000000000002', '31000000-0000-0000-0000-000000000001',
     'Thiết kế API đăng nhập', now() - interval '22 days', 60, 'Xong phần token'),
  ('00000000-0000-0000-0000-0000000000c3', '30000000-0000-0000-0000-000000000002', '31000000-0000-0000-0000-000000000002',
     'Viết test cho API', now() - interval '4 days', 50, null),
  ('00000000-0000-0000-0000-0000000000c3', '30000000-0000-0000-0000-000000000001', '31000000-0000-0000-0000-000000000005',
     'Sửa lỗi giao diện trang chủ', now() - interval '6 days', 70, null),
  ('00000000-0000-0000-0000-0000000000c3', '30000000-0000-0000-0000-000000000001', null,
     'Dựng khung project', now() - interval '13 days', 120, null),
  ('00000000-0000-0000-0000-0000000000c3', '30000000-0000-0000-0000-000000000001', null,
     'Viết README', now() - interval '1 day', 45, null),
  ('00000000-0000-0000-0000-0000000000c3', '30000000-0000-0000-0000-000000000003', '31000000-0000-0000-0000-000000000004',
     'Tập ngực - vai', now() - interval '2 days', 60, null),
  ('00000000-0000-0000-0000-0000000000c3', '30000000-0000-0000-0000-000000000003', null,
     'Tập chân', now() - interval '9 days', 55, null),
  ('00000000-0000-0000-0000-0000000000c3', '30000000-0000-0000-0000-000000000003', null,
     'Tập lưng', now() - interval '16 days', 60, null),
  -- dung
  ('00000000-0000-0000-0000-0000000000d4', '40000000-0000-0000-0000-000000000001', '41000000-0000-0000-0000-000000000001',
     'Đọc "Đắc nhân tâm"', now() - interval '20 days', 100, null),
  ('00000000-0000-0000-0000-0000000000d4', '40000000-0000-0000-0000-000000000001', '41000000-0000-0000-0000-000000000001',
     'Đọc "Đắc nhân tâm"', now() - interval '11 days', 80, 'Đọc xong'),
  ('00000000-0000-0000-0000-0000000000d4', '40000000-0000-0000-0000-000000000001', null,
     'Đọc "Tư duy nhanh và chậm"', now() - interval '3 days', 40, null),
  ('00000000-0000-0000-0000-0000000000d4', '40000000-0000-0000-0000-000000000002', null,
     'Làm việc tại công ty', now() - interval '26 days', 240, null),
  ('00000000-0000-0000-0000-0000000000d4', '40000000-0000-0000-0000-000000000002', null,
     'Làm việc tại công ty', now() - interval '15 days', 240, null),
  ('00000000-0000-0000-0000-0000000000d4', '40000000-0000-0000-0000-000000000002', '41000000-0000-0000-0000-000000000002',
     'Viết nhật ký thực tập tuần 3', now() - interval '8 days', 240, 'Viết lâu hơn dự kiến'),
  ('00000000-0000-0000-0000-0000000000d4', '40000000-0000-0000-0000-000000000002', '41000000-0000-0000-0000-000000000005',
     'Họp với mentor', now() - interval '1 day', 60, null),
  ('00000000-0000-0000-0000-0000000000d4', '40000000-0000-0000-0000-000000000003', '41000000-0000-0000-0000-000000000003',
     'Nộp báo cáo thực tập giữa kỳ', now() - interval '5 days', 90, 'Mới xong một nửa'),
  -- em
  ('00000000-0000-0000-0000-0000000000e5', '50000000-0000-0000-0000-000000000002', '51000000-0000-0000-0000-000000000001',
     'Làm bài tập chương 3', now() - interval '18 days', 60, null),
  ('00000000-0000-0000-0000-0000000000e5', '50000000-0000-0000-0000-000000000002', '51000000-0000-0000-0000-000000000001',
     'Làm bài tập chương 3', now() - interval '10 days', 100, null),
  ('00000000-0000-0000-0000-0000000000e5', '50000000-0000-0000-0000-000000000001', '51000000-0000-0000-0000-000000000002',
     'Giải đề thi năm trước', now() - interval '2 days', 120, null),
  ('00000000-0000-0000-0000-0000000000e5', '50000000-0000-0000-0000-000000000001', null,
     'Ôn lý thuyết giới hạn', now() - interval '24 days', 90, null),
  ('00000000-0000-0000-0000-0000000000e5', '50000000-0000-0000-0000-000000000001', null,
     'Ôn đạo hàm', now() - interval '7 days', 45, null),
  ('00000000-0000-0000-0000-0000000000e5', '50000000-0000-0000-0000-000000000003', '51000000-0000-0000-0000-000000000003',
     'Tập bài "Canon in D"', now() - interval '3 days', 30, null),
  ('00000000-0000-0000-0000-0000000000e5', '50000000-0000-0000-0000-000000000003', null,
     'Tập hợp âm cơ bản', now() - interval '12 days', 40, null);

insert into notes (user_id, title, content, tags, pinned) values
  ('00000000-0000-0000-0000-0000000000c3', 'Index trong PostgreSQL',
   'B-tree là mặc định; nên đánh index cho cột hay dùng trong WHERE và JOIN.', '{csdl,coding}', true),
  ('00000000-0000-0000-0000-0000000000c3', 'Danh sách API',
   E'POST /login\nPOST /books\nDELETE /books/:id', '{coding,backend}', false),
  ('00000000-0000-0000-0000-0000000000d4', 'Sách muốn đọc',
   E'- Tư duy nhanh và chậm\n- Nhà giả kim', '{doc-sach}', true),
  ('00000000-0000-0000-0000-0000000000d4', 'Ý tưởng báo cáo thực tập',
   'Mô tả quy trình làm việc, công cụ dùng và bài học rút ra.', '{thuc-tap}', false),
  ('00000000-0000-0000-0000-0000000000e5', 'Công thức tích phân',
   'Tích phân từng phần: ∫u dv = uv − ∫v du', '{giai-tich,on-thi}', true),
  ('00000000-0000-0000-0000-0000000000e5', 'Mẹo ôn thi',
   'Làm đề cũ trước, ôn lý thuyết sau; mỗi buổi tối đa 90 phút.', '{on-thi}', false),
  ('00000000-0000-0000-0000-0000000000d4', 'Ghi chú môn CSDL',
   'Khóa ngoại ON DELETE CASCADE và SET NULL khác nhau ở chỗ xóa hay giữ bản ghi con.', '{csdl,on-thi}', false),
  ('00000000-0000-0000-0000-0000000000c3', 'Lỗi hay gặp khi code',
   'Quên kiểm tra null; quên đóng kết nối database.', '{coding}', false);


-- #####################################################################
-- PHẦN 3. TRUY VẤN MẪU, BÁO CÁO THỐNG KÊ, MINH HỌA RÀNG BUỘC VÀ TRIGGER
-- #####################################################################

-- Truy vấn mẫu để demo / in bảng. Cần nạp schema.sql và seed.sql trước.
-- Nếu chạy riêng file này (không qua file gộp flowspace_full.sql):
--   psql -U postgres -d flowspace -f db/queries.sql
--   (bản Docker: docker exec -i flowspace_db psql -U flowspace -d flowspace < db/queries.sql)
-- hoặc mở psql / pgAdmin / DBeaver và chạy từng câu.
-- File chỉ đọc dữ liệu: các phần thử sửa dữ liệu (mục C) đều nằm trong
-- transaction có ROLLBACK hoặc khối bắt lỗi, chạy xong dữ liệu vẫn như cũ.

-- =====================================================================
-- A. Truy vấn cơ bản
-- =====================================================================

-- 1. In nguyên từng bảng
select id, username, display_name, theme, created_at from users;
select * from progress_tasks order by user_id, created_at;
select * from tasks order by user_id, date;
select * from calendar_events order by date, start_time;
select * from fixed_schedule_items order by day_of_week, start_time;
select * from time_sessions order by start_time desc;
select * from notes;

-- 2. Mỗi người dùng có bao nhiêu dữ liệu (GROUP BY + JOIN)
select u.username,
       count(distinct g.id) as goals,
       count(distinct t.id) as tasks,
       count(distinct n.id) as notes
  from users u
  left join progress_tasks g on g.user_id = u.id
  left join tasks t          on t.user_id = u.id
  left join notes n          on n.user_id = u.id
 group by u.username
 order by u.username;

-- 3. Mục tiêu cha kèm tổng giờ gộp từ mục tiêu con (self-join)
select p.title, p.target_minutes,
       p.actual_minutes + coalesce(sum(c.actual_minutes), 0) as total_minutes
  from progress_tasks p
  left join progress_tasks c on c.parent_goal_id = p.id
 where p.parent_goal_id is null
 group by p.id
 order by p.title;

-- 4. Công việc chưa xong sắp hết hạn, kèm tên mục tiêu (LEFT JOIN)
select u.username, t.title, t.deadline, t.deadline - current_date as days_left, g.title as goal
  from tasks t
  join users u on u.id = t.user_id
  left join progress_tasks g on g.id = t.progress_task_id
 where not t.completed and t.deadline is not null
 order by t.deadline;

-- 5. Thời gian đã ghi nhận 7 ngày gần nhất theo người dùng và mục tiêu
select u.username, g.title, sum(s.duration_minutes) as minutes
  from time_sessions s
  join users u on u.id = s.user_id
  join progress_tasks g on g.id = s.progress_task_id
 where s.start_time >= now() - interval '7 days'
 group by u.username, g.title
 order by u.username, minutes desc;

-- 6. Kiểm tra trigger: actual_minutes của mục tiêu phải bằng tổng các phiên (kết quả rỗng = đúng)
select g.id, g.title, g.actual_minutes, coalesce(sum(s.duration_minutes), 0) as from_sessions
  from progress_tasks g
  left join time_sessions s on s.progress_task_id = g.id
 group by g.id
having g.actual_minutes <> coalesce(sum(s.duration_minutes), 0);

-- 7. Ghi chú gắn thẻ csdl (cột mảng text[])
select u.username, n.title, n.tags from notes n join users u on u.id = n.user_id where 'csdl' = any(n.tags);

-- 8. Thử sửa dữ liệu trực tiếp rồi F5 trang web: đổi tên một task
-- update tasks set title = 'Đã sửa trong DB' where title = 'Viết schema.sql';

-- =====================================================================
-- B. Báo cáo thống kê
-- Quy ước: "giờ" = tổng duration_minutes của time_sessions / 60.
-- =====================================================================

-- 9. Tổng quan hệ thống (subquery vô hướng)
select (select count(*) from users)                        as so_user,
       (select count(*) from progress_tasks)               as so_goal,
       (select count(*) from tasks)                        as so_task,
       (select count(*) from tasks where completed)        as task_da_xong,
       (select count(*) from time_sessions)                as so_phien,
       (select round(coalesce(sum(duration_minutes), 0) / 60.0, 1) from time_sessions) as tong_gio,
       (select count(*) from notes)                        as so_ghi_chu;

-- 10. Tỉ lệ hoàn thành task của từng user (COUNT ... FILTER)
select u.username,
       count(t.id)                                                         as so_task,
       count(t.id) filter (where t.completed)                              as da_xong,
       count(t.id) filter (where not t.completed and t.deadline < current_date) as qua_han,
       round(100.0 * count(t.id) filter (where t.completed) / nullif(count(t.id), 0), 1) as ti_le_xong_pct
  from users u
  left join tasks t on t.user_id = u.id
 group by u.username
 order by ti_le_xong_pct desc nulls last, u.username;

-- 11. Xếp hạng user theo tổng giờ đã ghi nhận (window function RANK, tỉ trọng trên tổng)
select rank() over (order by coalesce(sum(s.duration_minutes), 0) desc) as hang,
       u.username,
       u.display_name,
       count(s.id)                                              as so_phien,
       round(coalesce(sum(s.duration_minutes), 0) / 60.0, 1)   as tong_gio,
       round(100.0 * coalesce(sum(s.duration_minutes), 0)
             / sum(sum(s.duration_minutes)) over (), 1)         as ti_trong_pct
  from users u
  left join time_sessions s on s.user_id = u.id
 group by u.id
 order by hang, u.username;

-- 12. Top 5 mục tiêu theo % tiến độ (CTE). Giờ của mục tiêu cha = giờ của chính nó
--     + giờ của các mục tiêu con (giống câu 3); chỉ xét mục tiêu có đặt target_minutes.
with goal_total as (
  select p.id, p.user_id, p.title, p.target_minutes,
         p.actual_minutes + coalesce(sum(c.actual_minutes), 0) as total_minutes
    from progress_tasks p
    left join progress_tasks c on c.parent_goal_id = p.id
   where p.parent_goal_id is null
   group by p.id
)
select u.username, g.title, g.total_minutes, g.target_minutes,
       round(100.0 * g.total_minutes / g.target_minutes, 1) as tien_do_pct
  from goal_total g
  join users u on u.id = g.user_id
 where g.target_minutes is not null
 order by tien_do_pct desc
 limit 5;

-- 13. Thời gian theo loại công việc. Loại của một phiên = category của task, nếu không có
--     thì lấy của goal. Dùng LEFT JOIN để không bỏ sót phiên chỉ gắn task hoặc không gắn gì.
select coalesce(t.category, g.category, 'Không phân loại') as loai,
       count(*)                                           as so_phien,
       round(sum(s.duration_minutes) / 60.0, 1)           as tong_gio,
       round(100.0 * sum(s.duration_minutes) / sum(sum(s.duration_minutes)) over (), 1) as ti_trong_pct
  from time_sessions s
  left join tasks t          on t.id = s.task_id
  left join progress_tasks g on g.id = s.progress_task_id
 group by 1
 order by tong_gio desc;

-- 14. Ngày nào trong tuần làm việc nhiều nhất (EXTRACT ISODOW: 1 = Thứ Hai ... 7 = Chủ Nhật)
select (array['Thứ Hai','Thứ Ba','Thứ Tư','Thứ Năm','Thứ Sáu','Thứ Bảy','Chủ Nhật'])
         [extract(isodow from s.start_time)::int]  as thu,
       count(*)                                     as so_phien,
       round(sum(s.duration_minutes) / 60.0, 1)     as tong_gio
  from time_sessions s
 group by extract(isodow from s.start_time)
 order by extract(isodow from s.start_time);

-- 15. Thời gian theo tuần, 4 tuần gần nhất (DATE_TRUNC)
select date_trunc('week', s.start_time)::date        as tuan_bat_dau,
       count(*)                                       as so_phien,
       count(distinct s.user_id)                      as so_user_hoat_dong,
       round(sum(s.duration_minutes) / 60.0, 1)       as tong_gio
  from time_sessions s
 where s.start_time >= date_trunc('week', current_date) - interval '3 weeks'
 group by 1
 order by 1;

-- 16. Task quá hạn mà chưa xong, trễ nhiều nhất lên đầu
select u.username, t.title, t.deadline,
       current_date - t.deadline as so_ngay_tre,
       t.priority,
       g.title                   as goal
  from tasks t
  join users u               on u.id = t.user_id
  left join progress_tasks g on g.id = t.progress_task_id
 where not t.completed and t.deadline < current_date
 order by so_ngay_tre desc, u.username;

-- 17. Task đã xong: thời gian ước lượng so với thực tế (CASE)
select u.username, t.title, t.estimated_minutes, t.actual_minutes,
       t.actual_minutes - t.estimated_minutes as chenh_lech,
       case when t.actual_minutes > t.estimated_minutes then 'Lâu hơn dự kiến'
            when t.actual_minutes < t.estimated_minutes then 'Nhanh hơn dự kiến'
            else 'Đúng dự kiến' end         as danh_gia
  from tasks t
  join users u on u.id = t.user_id
 where t.completed and t.estimated_minutes is not null
 order by chenh_lech desc;

-- 18. Số giờ lịch cố định mỗi tuần của từng user (phép trừ hai giá trị time ra interval)
select u.username,
       count(f.id) as so_block,
       round(coalesce(sum(extract(epoch from f.end_time - f.start_time)), 0) / 3600.0, 1) as gio_moi_tuan
  from users u
  left join fixed_schedule_items f on f.user_id = u.id
 group by u.username
 order by gio_moi_tuan desc, u.username;

-- 19. Mục tiêu chưa bắt đầu: không có phiên nào gắn vào chính nó hay vào mục tiêu con (NOT EXISTS)
select u.username, g.title,
       case when g.parent_goal_id is null then 'Mục tiêu chính' else 'Mục tiêu con' end as loai,
       g.target_minutes
  from progress_tasks g
  join users u on u.id = g.user_id
 where not exists (select 1 from time_sessions s where s.progress_task_id = g.id)
   and not exists (select 1
                     from time_sessions s
                     join progress_tasks c on c.id = s.progress_task_id
                    where c.parent_goal_id = g.id)
 order by u.username, g.title;

-- 20. Thẻ ghi chú được dùng nhiều nhất (UNNEST mảng text[])
select tag,
       count(*)                  as so_ghi_chu,
       count(distinct n.user_id) as so_user
  from notes n
  cross join lateral unnest(n.tags) as tag
 group by tag
 order by so_ghi_chu desc, tag;

-- 21. Phân phối task theo loại, mức ưu tiên và trạng thái, có dòng TỔNG (GROUP BY ROLLUP)
select case when grouping(category) = 1 then 'TỔNG'
            else coalesce(category, 'Không phân loại') end as loai,
       count(*)                                         as so_task,
       count(*) filter (where priority = 'high')        as cao,
       count(*) filter (where priority = 'medium')      as trung_binh,
       count(*) filter (where priority = 'low')         as thap,
       count(*) filter (where completed)                as da_xong,
       count(*) filter (where not completed)            as chua_xong
  from tasks
 group by rollup (category)
 order by grouping(category), so_task desc, loai;

-- 22. Lịch trong tuần này theo từng thứ: gộp lịch cố định và khối lịch một lần (UNION ALL).
--     Quy về cùng quy ước 0 = Thứ Hai: calendar_events dùng EXTRACT(ISODOW) - 1.
with blocks as (
  select day_of_week as dow, end_time - start_time as dur, 'co_dinh' as kieu
    from fixed_schedule_items
   where start_week <= date_trunc('week', current_date)::date
  union all
  select extract(isodow from date)::int - 1, end_time - start_time, 'mot_lan'
    from calendar_events
   where date >= date_trunc('week', current_date)::date
     and date <  date_trunc('week', current_date)::date + 7
)
select (array['Thứ Hai','Thứ Ba','Thứ Tư','Thứ Năm','Thứ Sáu','Thứ Bảy','Chủ Nhật'])[dow + 1] as thu,
       count(*) filter (where kieu = 'co_dinh')          as block_co_dinh,
       count(*) filter (where kieu = 'mot_lan')          as block_mot_lan,
       round(extract(epoch from sum(dur)) / 3600.0, 1)   as tong_gio
  from blocks
 group by dow
 order by dow;

-- =====================================================================
-- C. Minh họa ràng buộc và trigger (dữ liệu không bị thay đổi sau khi chạy)
-- =====================================================================

-- 23. Ràng buộc chặn dữ liệu sai. Mỗi lệnh insert nằm trong một khối BEGIN ... EXCEPTION
--     riêng nên lỗi được bắt lại và in ra dạng NOTICE, file vẫn chạy tiếp.
do $$
declare
  an_id constant uuid := '00000000-0000-0000-0000-0000000000a1';
begin
  begin
    insert into tasks (user_id, title) values (an_id, 'Task không có ngày lẫn hạn chót');
    raise notice 'KHÔNG bị chặn (sai)';
  exception when check_violation then
    raise notice '[CHECK] task phải có date hoặc deadline: %', sqlerrm;
  end;

  begin
    insert into tasks (user_id, title, date, priority) values (an_id, 'Ưu tiên lạ', current_date, 'urgent');
    raise notice 'KHÔNG bị chặn (sai)';
  exception when check_violation then
    raise notice '[CHECK] priority chỉ nhận low/medium/high: %', sqlerrm;
  end;

  begin
    insert into calendar_events (user_id, title, date, start_time, end_time)
    values (an_id, 'Kết thúc trước khi bắt đầu', current_date, '10:00', '09:00');
    raise notice 'KHÔNG bị chặn (sai)';
  exception when check_violation then
    raise notice '[CHECK] end_time phải lớn hơn start_time: %', sqlerrm;
  end;

  begin
    insert into users (username, password_hash, display_name) values ('an', 'x', 'Trùng tên');
    raise notice 'KHÔNG bị chặn (sai)';
  exception when unique_violation then
    raise notice '[UNIQUE] username không được trùng: %', sqlerrm;
  end;

  begin
    insert into tasks (user_id, title, date)
    values ('99999999-9999-9999-9999-999999999999', 'User không tồn tại', current_date);
    raise notice 'KHÔNG bị chặn (sai)';
  exception when foreign_key_violation then
    raise notice '[FOREIGN KEY] user_id phải có trong bảng users: %', sqlerrm;
  end;
end $$;

-- 24. Trigger trg_time_sessions_sync và trg_tasks_completed_at.
--     Chạy trong transaction rồi ROLLBACK để dữ liệu mẫu không đổi.
begin;
select 'truoc khi them phien' as buoc, title, actual_minutes
  from progress_tasks where id = '10000000-0000-0000-0000-000000000004';

insert into time_sessions (user_id, progress_task_id, title, duration_minutes)
values ('00000000-0000-0000-0000-0000000000a1', '10000000-0000-0000-0000-000000000004', 'Chạy bộ (demo trigger)', 30);
select 'sau INSERT 30 phut' as buoc, title, actual_minutes
  from progress_tasks where id = '10000000-0000-0000-0000-000000000004';

update time_sessions set duration_minutes = 50 where title = 'Chạy bộ (demo trigger)';
select 'sau UPDATE 30 -> 50' as buoc, title, actual_minutes
  from progress_tasks where id = '10000000-0000-0000-0000-000000000004';

delete from time_sessions where title = 'Chạy bộ (demo trigger)';
select 'sau DELETE' as buoc, title, actual_minutes
  from progress_tasks where id = '10000000-0000-0000-0000-000000000004';

update tasks set completed = true where id = '11000000-0000-0000-0000-000000000005';
select 'tick hoan thanh' as buoc, title, completed, completed_at
  from tasks where id = '11000000-0000-0000-0000-000000000005';
rollback;

-- 25. ON DELETE CASCADE: xóa một user thì mọi dữ liệu của user đó bị xóa theo.
--     Chạy trong transaction rồi ROLLBACK.
begin;
select 'truoc khi xoa cuong' as buoc,
       (select count(*) from progress_tasks       where user_id = '00000000-0000-0000-0000-0000000000c3') as goals,
       (select count(*) from tasks                where user_id = '00000000-0000-0000-0000-0000000000c3') as tasks,
       (select count(*) from time_sessions        where user_id = '00000000-0000-0000-0000-0000000000c3') as sessions,
       (select count(*) from fixed_schedule_items where user_id = '00000000-0000-0000-0000-0000000000c3') as fixed,
       (select count(*) from calendar_events      where user_id = '00000000-0000-0000-0000-0000000000c3') as events,
       (select count(*) from notes                where user_id = '00000000-0000-0000-0000-0000000000c3') as notes;
delete from users where username = 'cuong';
select 'sau khi xoa cuong' as buoc,
       (select count(*) from progress_tasks       where user_id = '00000000-0000-0000-0000-0000000000c3') as goals,
       (select count(*) from tasks                where user_id = '00000000-0000-0000-0000-0000000000c3') as tasks,
       (select count(*) from time_sessions        where user_id = '00000000-0000-0000-0000-0000000000c3') as sessions,
       (select count(*) from fixed_schedule_items where user_id = '00000000-0000-0000-0000-0000000000c3') as fixed,
       (select count(*) from calendar_events      where user_id = '00000000-0000-0000-0000-0000000000c3') as events,
       (select count(*) from notes                where user_id = '00000000-0000-0000-0000-0000000000c3') as notes;
rollback;
