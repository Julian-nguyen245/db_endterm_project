# FlowSpace — đồ án cuối kì môn Cơ sở dữ liệu

FlowSpace là ứng dụng quản lý tiến độ và lập kế hoạch cá nhân. Người dùng đăng ký tài khoản, đặt **mục tiêu (Goals)**, tạo **công việc (Tasks)**, xếp lịch lên **thời khóa biểu tuần (Timetable)** và viết **ghi chú (Notes)**. Nhiều người dùng dùng chung một database nhưng mỗi người chỉ thấy dữ liệu của mình.

Đồ án này tách từ ứng dụng FlowSpace gốc (Next.js + Supabase) và chuyển thành bản chạy hoàn toàn trên máy, dùng **PostgreSQL** để trình bày thiết kế CSDL: sơ đồ ER, ràng buộc, khóa ngoại, trigger và truy vấn SQL.

## Mục đích

- Thiết kế và cài đặt một CSDL quan hệ có **8 bảng**, khóa chính/khóa ngoại, ràng buộc `CHECK`, `UNIQUE`, chỉ mục và **trigger**.
- Có thể **xem, sửa và in** dữ liệu trực tiếp dưới dạng `.sql` hoặc bằng công cụ như `psql`, pgAdmin, DBeaver.
- Có trang web demo để thấy dữ liệu của nhiều người dùng. **Sửa trên web thì thấy ngay trong DB, và ngược lại.**

## Chức năng của trang demo

| Chức năng | Mô tả | Bảng chính |
|---|---|---|
| Đăng ký / đăng nhập / đăng xuất | Chỉ cần tên đăng nhập và mật khẩu (không cần email) | `users`, `auth_sessions` |
| Timetable | Lịch tuần: khối một lần và lịch cố định lặp hằng tuần; hạn chót hiện thành chip | `calendar_events`, `fixed_schedule_items` |
| Tasks | Công việc có ngày dự kiến hoặc hạn chót, độ ưu tiên, tick hoàn thành | `tasks` |
| Goals | Mục tiêu theo giờ, mục tiêu con, mục tiêu tuần, ghi nhận thời gian | `progress_tasks`, `time_sessions` |
| Notes | Ghi chú, ghim, gắn thẻ, tìm kiếm | `notes` |
| Users | Xem số liệu tổng hợp của mọi tài khoản trong DB | `users` (+ các bảng khác) |
| Sáng / tối | Giao diện Minimalism gốc; lựa chọn được lưu vào `users.theme` | `users` |

## Cấu trúc thư mục

```
database_project/
├── README.md                 ← file này
├── docker-compose.yml        ← chạy PostgreSQL 16 và tự nạp schema + dữ liệu mẫu
├── package.json              ← chỉ phụ thuộc thư viện `pg`
├── server.js                 ← server Node nhỏ: phục vụ trang web và API nối vào Postgres
├── db/
│   ├── schema.sql            ← tạo bảng, ràng buộc, chỉ mục, trigger
│   ├── seed.sql              ← dữ liệu mẫu (2 người dùng: an, binh)
│   └── queries.sql           ← các truy vấn mẫu để demo và in bảng
├── public/                   ← giao diện web (HTML/CSS/JS thuần, không build)
│   ├── index.html
│   ├── style.css
│   └── app.js
└── docs/er/
    ├── er-model.svg          ← sơ đồ ER (vector)
    └── er-model.png          ← sơ đồ ER (ảnh)
```

## Yêu cầu

- **Node.js 18 trở lên** (đã thử với Node 20).
- **Docker** (cách đơn giản nhất để có PostgreSQL), hoặc PostgreSQL 14+ cài sẵn trên máy (xem mục "Chạy không cần Docker").

## Hướng dẫn chạy

Mở terminal trong thư mục `database_project`.

**Bước 1. Khởi động PostgreSQL**

```bash
docker compose up -d
```

Lần đầu chạy, Docker tạo database `flowspace` và tự thực thi `db/schema.sql` rồi `db/seed.sql`. Chờ vài giây cho đến khi database sẵn sàng:

```bash
docker exec flowspace_db pg_isready -U flowspace -d flowspace
```

**Bước 2. Cài thư viện và chạy web**

```bash
npm install
npm start
```

**Bước 3. Mở trình duyệt**

Truy cập <http://localhost:3000>. Đăng nhập bằng tài khoản mẫu `an` hoặc `binh` (mật khẩu `123456`), hoặc bấm "Create account" để tạo tài khoản mới.

**Dừng và dọn dẹp**

```bash
# Ctrl+C để dừng web, sau đó:
docker compose stop        # tắt DB, giữ dữ liệu
docker compose down -v     # xóa luôn dữ liệu (lần chạy sau nạp lại từ seed.sql)
```

### Chạy không cần Docker

Nếu máy đã có PostgreSQL, tạo database rồi nạp hai file SQL:

```bash
createdb -U postgres flowspace
psql -U postgres -d flowspace -f db/schema.sql
psql -U postgres -d flowspace -f db/seed.sql
DATABASE_URL=postgres://postgres:MAT_KHAU@localhost:5432/flowspace npm start
```

Biến `DATABASE_URL` mặc định là `postgres://flowspace:flowspace@localhost:5433/flowspace` (khớp với `docker-compose.yml`). Có thể đổi cổng web bằng biến `PORT`.

## Xem, sửa và in database trực tiếp

Thông tin kết nối (khi dùng Docker):

| Thông số | Giá trị |
|---|---|
| Host | `localhost` |
| Port | `5433` |
| Database | `flowspace` |
| User / Password | `flowspace` / `flowspace` |

**Cách 1. `psql` trong container (không cần cài gì thêm)**

```bash
docker exec -it flowspace_db psql -U flowspace -d flowspace
```

```sql
\dt                         -- liệt kê bảng
\d tasks                    -- cấu trúc một bảng
select * from users;
update tasks set title = 'Đã sửa trong DB' where title = 'Viết schema.sql';   -- tải lại trang web để thấy thay đổi
```

**Cách 2. pgAdmin hoặc DBeaver:** tạo kết nối với thông số ở bảng trên, rồi mở từng bảng để xem và sửa.

**Cách 3. In ra file `.sql`**

```bash
# toàn bộ database (cấu trúc + dữ liệu dưới dạng lệnh INSERT)
docker exec flowspace_db pg_dump -U flowspace --inserts flowspace > flowspace_dump.sql

# chỉ dữ liệu của một bảng
docker exec flowspace_db pg_dump -U flowspace --data-only --inserts -t tasks flowspace > tasks.sql

# chạy bộ truy vấn mẫu
docker exec -i flowspace_db psql -U flowspace -d flowspace < db/queries.sql
```

Các file nguồn `db/schema.sql`, `db/seed.sql`, `db/queries.sql` là file văn bản thường, mở bằng bất kỳ trình soạn thảo nào để xem, sửa và in. Sau khi sửa `schema.sql` hoặc `seed.sql`, chạy `docker compose down -v && docker compose up -d` để nạp lại từ đầu.

## Kịch bản demo gợi ý

1. Đăng nhập `an`, mở **Goals**: mục tiêu "Học Cơ sở dữ liệu" có hai mục tiêu con, tổng giờ được gộp từ các mục tiêu con.
2. Bấm **Log time** ở một mục tiêu con, rồi chạy `select title, actual_minutes from progress_tasks;` để thấy **trigger** đã tự cộng số phút.
3. Ở **Tasks**, tạo một công việc mới, rồi `select * from tasks order by created_at desc limit 1;`.
4. Đăng xuất, tạo tài khoản mới (tên + mật khẩu), rồi vào **Users** để thấy các tài khoản khác nhau cùng nằm trong bảng `users`, nhưng dữ liệu của tài khoản mới trống.
5. Đăng nhập `binh`: giao diện chuyển sang tối (đã lưu trong `users.theme`) và chỉ có dữ liệu của `binh`.
6. Chạy `db/queries.sql` để trình bày JOIN, GROUP BY, self-join và kiểm tra trigger.

## Sơ đồ quan hệ thực thể (ER)

![Sơ đồ ER của FlowSpace](docs/er/er-model.png)

Bản vector: [`docs/er/er-model.svg`](docs/er/er-model.svg). Cùng sơ đồ ở dạng Mermaid (hiển thị trực tiếp trên GitHub và VS Code có extension Mermaid):

```mermaid
erDiagram
    users ||--o{ auth_sessions : "đăng nhập"
    users ||--o{ progress_tasks : "sở hữu"
    users ||--o{ tasks : "sở hữu"
    users ||--o{ calendar_events : "sở hữu"
    users ||--o{ fixed_schedule_items : "sở hữu"
    users ||--o{ time_sessions : "sở hữu"
    users ||--o{ notes : "sở hữu"
    progress_tasks ||--o{ progress_tasks : "mục tiêu con"
    progress_tasks ||--o{ tasks : "gắn với"
    progress_tasks ||--o{ time_sessions : "được ghi giờ"
    tasks ||--o{ calendar_events : "xếp lịch"
    tasks ||--o{ time_sessions : "được ghi giờ"

    users { uuid id PK
        text username UK
        text password_hash
        text display_name
        text theme
        smallint work_start_hour
        smallint work_end_hour }
    progress_tasks { uuid id PK
        uuid user_id FK
        uuid parent_goal_id FK
        text title
        int target_minutes
        int weekly_target_minutes
        int actual_minutes
        int duration_days }
    tasks { uuid id PK
        uuid user_id FK
        uuid progress_task_id FK
        text title
        bool completed
        date date
        date deadline
        text priority }
    calendar_events { uuid id PK
        uuid user_id FK
        uuid task_id FK
        date date
        time start_time
        time end_time }
    fixed_schedule_items { uuid id PK
        uuid user_id FK
        smallint day_of_week
        time start_time
        time end_time
        date start_week }
    time_sessions { uuid id PK
        uuid user_id FK
        uuid progress_task_id FK
        uuid task_id FK
        int duration_minutes }
    notes { uuid id PK
        uuid user_id FK
        text title
        text_array tags
        bool pinned }
    auth_sessions { text token PK
        uuid user_id FK }
```

### Giải thích sơ đồ

| Quan hệ | Bản số | Khi xóa bản ghi cha |
|---|---|---|
| `users` → `auth_sessions`, `progress_tasks`, `tasks`, `calendar_events`, `fixed_schedule_items`, `time_sessions`, `notes` | 1 – N | `CASCADE`: xóa người dùng thì xóa hết dữ liệu của họ |
| `progress_tasks` → `progress_tasks` (`parent_goal_id`) | 1 – N, tự tham chiếu | `SET NULL`: xóa mục tiêu cha thì mục tiêu con thành mục tiêu cấp cao nhất |
| `progress_tasks` → `tasks` | 1 – N (tùy chọn) | `SET NULL` |
| `progress_tasks` → `time_sessions` | 1 – N | `SET NULL` |
| `tasks` → `calendar_events` | 1 – N (tùy chọn) | `SET NULL` |
| `tasks` → `time_sessions` | 1 – N (tùy chọn) | `SET NULL` |

Các điểm thiết kế đáng chú ý:

- **Cài đặt người dùng gộp vào `users`** (theme, giờ làm việc), thay cho bảng `settings` riêng của bản gốc, vì quan hệ 1–1.
- **Mật khẩu không lưu dạng thô.** Cột `password_hash` lưu kết quả `crypt(mật_khẩu, gen_salt('bf'))` của tiện ích `pgcrypto` (bcrypt); đăng nhập so khớp bằng `password_hash = crypt($mật_khẩu, password_hash)`.
- **`actual_minutes` là dữ liệu suy diễn** (tổng `duration_minutes` của các phiên). Trigger `trg_time_sessions_sync` tự cộng, trừ khi thêm, sửa, xóa một phiên, nên số liệu luôn khớp.
- **Ràng buộc** tiêu biểu: `tasks` phải có ít nhất ngày dự kiến hoặc hạn chót (`tasks_needs_date_or_deadline`); giờ kết thúc phải sau giờ bắt đầu; `priority` chỉ nhận `low/medium/high`; `username` là duy nhất.
- **Trigger khác:** `set_updated_at` (tự cập nhật `updated_at`) và `set_task_completed_at` (ghi thời điểm hoàn thành task).
- **Cô lập dữ liệu giữa người dùng** do server đảm bảo: mọi câu truy vấn đều có `where user_id = <người đang đăng nhập>`, và server kiểm tra các khóa ngoại phải thuộc cùng người dùng.
