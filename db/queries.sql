-- Truy vấn mẫu để demo / in bảng. Chạy cả file:
--   docker cp db/queries.sql flowspace_db:/tmp/queries.sql
--   docker exec flowspace_db psql -U flowspace -d flowspace -f /tmp/queries.sql
-- hoặc mở psql / pgAdmin / DBeaver và chạy từng câu.

set client_encoding = 'UTF8';   -- file lưu UTF-8 (cần cho psql trên Windows)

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
