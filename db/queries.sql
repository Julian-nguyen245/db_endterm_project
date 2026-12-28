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
