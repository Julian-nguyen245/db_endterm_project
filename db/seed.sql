-- Dữ liệu mẫu: 2 người dùng (an / binh), mật khẩu đều là 123456.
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
