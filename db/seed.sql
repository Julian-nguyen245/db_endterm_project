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
