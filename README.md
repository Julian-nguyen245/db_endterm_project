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
├── requirements.txt          ← danh sách phần mềm và phiên bản cần có để chạy trên máy khác
├── package.json              ← chỉ phụ thuộc thư viện `pg`
├── server.js                 ← server Node nhỏ: phục vụ trang web và API nối vào Postgres
├── db/
│   ├── schema.sql            ← tạo bảng, ràng buộc, chỉ mục, trigger
│   ├── seed.sql              ← dữ liệu mẫu (2 người dùng: an, binh)
│   ├── queries.sql           ← các truy vấn mẫu để demo và in bảng
│   └── data.sql              ← bản sao dữ liệu hiện tại, server tự ghi sau mỗi thay đổi trên web
├── public/                   ← giao diện web (HTML/CSS/JS thuần, không build)
│   ├── index.html
│   ├── style.css
│   └── app.js
└── docs/er/
    ├── er-model.svg          ← sơ đồ ER (vector)
    └── er-model.png          ← sơ đồ ER (ảnh)
```

## Yêu cầu

Danh sách đầy đủ (kèm phiên bản đã thử) nằm trong [`requirements.txt`](requirements.txt). Tóm tắt:

| Cần có | Phiên bản | Kiểm tra |
|---|---|---|
| Node.js (kèm npm) | 18 trở lên (đã thử 20) | `node -v` |
| Docker với Compose v2 | 24 trở lên (đã thử 29) | `docker compose version` |
| Cổng trống | 3000 (web), 5433 (Postgres) | |
| Internet | lần đầu, để tải image `postgres:16` (~450 MB) và gói `pg` | |

Nếu không dùng Docker, thay Docker bằng PostgreSQL 14 trở lên có `pgcrypto` (xem "Chạy không cần Docker"). Dự án dùng Node.js nên không cần `pip install`; `requirements.txt` chỉ để liệt kê yêu cầu.

## Chạy trên máy khác

1. **Chép dự án sang máy mới**: nén cả thư mục `database_project`, **bỏ qua `node_modules/`** (nặng và tự cài lại được). Cần giữ `package-lock.json` để cài đúng phiên bản.
2. **Cài phần mềm** ở bảng trên (Docker Desktop trên Windows/macOS, Docker Engine trên Linux) và bảo đảm Docker đang chạy.
3. **Cài thư viện**: `npm ci` (cài đúng theo `package-lock.json`; dùng `npm install` cũng được).
4. Làm tiếp từ **Bước 1** của "Hướng dẫn chạy" bên dưới. Máy mới chưa có volume dữ liệu nên Postgres tự nạp `schema.sql` và `seed.sql` ở lần đầu.

Ghi chú theo hệ điều hành:

- **Windows:** dùng Docker Desktop (nền WSL 2). Cú pháp `BIẾN=giá_trị npm start` không chạy trong PowerShell/cmd, hãy đặt biến trước:
  - PowerShell: `$env:PORT="3001"; npm start`
  - cmd: `set PORT=3001 && npm start`
  - Nếu chữ tiếng Việt hiện sai trong `psql` trên cửa sổ cmd, chạy `chcp 65001` trước.
- **Linux:** nếu gặp `permission denied` với Docker, chạy lệnh với `sudo` hoặc thêm user vào nhóm `docker`.
- **macOS:** mở Docker Desktop trước khi chạy `docker compose up -d`.

Lỗi thường gặp:

| Triệu chứng | Cách xử lý |
|---|---|
| `port is already allocated` (5433) hoặc `EADDRINUSE` (3000) | Cổng đang bị chiếm. Đổi `5433:5432` trong `docker-compose.yml` (và `DATABASE_URL` cho khớp), hoặc chạy web ở cổng khác bằng biến `PORT` (cú pháp theo hệ điều hành ở trên) |
| Web báo `ECONNREFUSED` / "Lỗi máy chủ" | Database chưa sẵn sàng hoặc chưa bật. Chạy `docker compose up -d`, đợi `pg_isready` báo "accepting connections" rồi tải lại trang |
| Đăng nhập báo sai mật khẩu với tài khoản mẫu | Database chưa nạp `seed.sql`. Chạy `docker compose down -v && docker compose up -d` để nạp lại |
| Sửa `schema.sql`/`seed.sql` nhưng không thấy đổi | Docker chỉ nạp file ở lần tạo volume đầu tiên; chạy `docker compose down -v && docker compose up -d` |
| PowerShell báo `npm.ps1 cannot be loaded because running scripts is disabled` | Dùng `npm.cmd ci` và `npm.cmd start`, hoặc chạy trong cmd |
| `docker: unknown command: docker compose` | Docker quá cũ hoặc thiếu Compose v2; cập nhật Docker |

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

Trên Windows, thay dòng cuối bằng (PowerShell):

```powershell
$env:DATABASE_URL="postgres://postgres:MAT_KHAU@localhost:5432/flowspace"; npm start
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

**Cách 3. In ra file `.sql`** (các lệnh giống nhau trên Linux, macOS, PowerShell và cmd)

```bash
# toàn bộ database (cấu trúc + dữ liệu dưới dạng lệnh INSERT)
docker exec flowspace_db pg_dump -U flowspace --inserts -f /tmp/dump.sql flowspace
docker cp flowspace_db:/tmp/dump.sql flowspace_dump.sql

# chỉ dữ liệu của một bảng
docker exec flowspace_db pg_dump -U flowspace --data-only --inserts -t tasks -f /tmp/tasks.sql flowspace
docker cp flowspace_db:/tmp/tasks.sql tasks.sql

# chạy bộ truy vấn mẫu
docker cp db/queries.sql flowspace_db:/tmp/queries.sql
docker exec flowspace_db psql -U flowspace -d flowspace -f /tmp/queries.sql
```

Các file nguồn `db/schema.sql`, `db/seed.sql`, `db/queries.sql` là file văn bản thường, mở bằng bất kỳ trình soạn thảo nào để xem, sửa và in. Sau khi sửa `schema.sql` hoặc `seed.sql`, chạy `docker compose down -v && docker compose up -d` để nạp lại từ đầu.

## Quan sát thay đổi

Khi thêm, sửa, xóa trên web:

- Terminal đang chạy `npm start` in một dòng `INSERT` / `UPDATE` / `DELETE`, kèm tên bảng và dữ liệu.
- `db/data.sql` được ghi lại toàn bộ dữ liệu. Sửa trực tiếp bằng `psql` thì file chỉ cập nhật sau lần thay đổi kế tiếp trên web hoặc khi khởi động lại server. File có chứa mật khẩu đã băm của các tài khoản.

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
