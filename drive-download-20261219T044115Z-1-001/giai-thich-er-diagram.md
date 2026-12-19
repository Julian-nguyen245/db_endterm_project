# Giải thích sơ đồ ER của FlowSpace

Sơ đồ chính: [er-model-chen.svg](er-model-chen.svg) (kiểu Chen) và [er-model-tables.svg](er-model-tables.svg) (kiểu bảng).
Schema gốc nằm ở `supabase/migrations/`.

![ERD kiểu Chen](er-model-chen.png)

## 0. Các sơ đồ trong thư mục này

| File | Kiểu | Dùng để |
|---|---|---|
| [er-model-chen.svg](er-model-chen.svg) (`.png`, `.drawio`) | **Chen có màu**: thực thể, hình thoi, elip thuộc tính | Phần mô hình ER khái niệm trong báo cáo |
| [er-model-tables.svg](er-model-tables.svg) (`.png`, `.drawio`) | **Dạng bảng**: đủ cột, kiểu dữ liệu, PK/FK, NULL | Phần lược đồ quan hệ, đối chiếu với SQL |
| `er-model.drawio(.svg)` | Bản đầu tiên (đơn giản) | Giữ lại để tham khảo |

Cả hai sơ đồ mới đều có **khung chú thích ký hiệu** ngay trong hình. File `.drawio` mở được bằng draw.io (File → Open) và sửa tiếp được, còn `.svg` và `.png` dùng để chèn vào báo cáo.

## 1. Cách đọc ký hiệu

### 1.1. Các hình cơ bản (ký hiệu Chen)

| Hình | Ký hiệu | Biểu diễn |
|---|---|---|
| Hình chữ nhật (Rectangle) | ▭ | **Thực thể** trong mô hình ER, tương ứng một bảng |
| Hình elip (Ellipse) | ⬭ | **Thuộc tính** trong mô hình ER, tương ứng một cột |
| Hình thoi (Diamond) | ◇ | **Quan hệ** giữa các thực thể |
| Đường thẳng (Line) | ─ | Nối thuộc tính với thực thể, và nối thực thể với quan hệ |
| Elip nét đôi (Double Ellipse) | ◎ | Thuộc tính **đa trị** (một ô chứa nhiều giá trị), ở đây là `tags` của `notes` |
| Hình chữ nhật nét đôi (Double Rectangle) | ▣ | **Thực thể yếu** (weak entity): thực thể không có khóa chính riêng và phải dựa vào thực thể khác |

Các quy ước bổ sung dùng trong sơ đồ của dự án:

| Hình trong sơ đồ | Ý nghĩa |
|---|---|
| Elip có chữ **gạch chân** | Thuộc tính **khóa chính** (primary key) |
| Elip **nét đứt** | Thuộc tính **suy diễn được**, ví dụ `actual_minutes` là tổng thời lượng các phiên làm việc |
| Ký hiệu ở **đầu đường nối** thực thể và hình thoi | **Bản số** (cardinality), xem mục 1.2 và 2 |

> Sơ đồ FlowSpace **không có thực thể yếu**, vì mọi bảng đều có khóa chính `id` riêng. Hình chữ nhật nét đôi chỉ được liệt kê cho đủ bộ ký hiệu Chen.

### 1.2. Ký hiệu chân chim (crow's foot) ở đầu đường nối

Đây là cách ghi bản số bằng hình ở đầu mỗi đường nối, giống ERD mẫu "Internet Sales Model".

| Ký hiệu | Tên gọi | Nghĩa |
|---|---|---|
| `\|\|` (hai gạch) | Đúng một | Luôn có **một và chỉ một** bản ghi |
| `o\|` (vòng tròn và gạch) | Không hoặc một | **Tùy chọn**: có thể không có, nếu có thì chỉ một |
| `o<` (vòng tròn và chân chim) | Không hoặc nhiều | **Tùy chọn**: có thể không có, hoặc có nhiều |
| `\|<` (gạch và chân chim) | Một hoặc nhiều | Luôn có ít nhất một (sơ đồ này không dùng) |

**Quy tắc đọc:** ký hiệu nằm sát thực thể X cho biết **một bản ghi của thực thể ở đầu bên kia** liên kết với bao nhiêu bản ghi của X.

Ví dụ `users —sở hữu— progress_tasks`:
- Sát `users` là `||`: mỗi mục tiêu thuộc về **đúng một** người dùng.
- Sát `progress_tasks` là `o<`: mỗi người dùng có **không hoặc nhiều** mục tiêu.

### 1.3. Sơ đồ dạng bảng (`er-model-tables`)

Sơ đồ này theo kiểu ERD của công cụ thiết kế database: mỗi thực thể là một bảng, **mỗi dòng là một cột** gồm tên cột, kiểu dữ liệu và ô `N`.

| Thành phần | Ý nghĩa |
|---|---|
| Nhãn **PK** (chữ đậm) | Khóa chính |
| Nhãn **FK** (chữ nghiêng) | Khóa ngoại, trỏ về bảng khác |
| Ô **N** | Cột cho phép `NULL` (không bắt buộc) |
| Đường **nét liền** | Khóa ngoại bắt buộc (`NOT NULL`), ví dụ `user_id` |
| Đường **nét đứt** | Khóa ngoại không bắt buộc (`NULL`), ví dụ `tasks.progress_task_id` |
| Đầu `\|\|` / `o\|` | Nằm ở **bảng cha** (bảng có khóa chính) |
| Đầu `o<` (chân chim) | Nằm ở **bảng con** (bảng giữ khóa ngoại) |

Cách đọc một quan hệ: đi từ thực thể này, qua hình thoi, đến thực thể kia, rồi đọc bản số ở mỗi đầu.

## 2. Số 1 và N nghĩa là gì?

Hai con số này cho biết **một bản ghi ở bên này liên kết với bao nhiêu bản ghi ở bên kia**.

- `1` nghĩa là chỉ **một** bản ghi.
- `N` nghĩa là **nhiều** bản ghi (0, 1 hoặc nhiều).

Một quan hệ `users (1) — sở hữu — (N) progress_tasks` được đọc là:

- **1 người dùng** có thể sở hữu **nhiều mục tiêu**.
- **1 mục tiêu** chỉ thuộc về **đúng 1 người dùng**.

Đây là quan hệ **1-N** (một-nhiều). Tất cả quan hệ trong sơ đồ đều là 1-N. Khi chuyển sang SQL, bên `N` giữ **khóa ngoại** trỏ về bên `1`. Ví dụ `progress_tasks.user_id` trỏ về `users.id`.

## 3. Bảy thực thể

| Thực thể (bảng) | Là gì trong ứng dụng |
|---|---|
| `users` | Người dùng, gộp cả cài đặt cá nhân (theme, giờ làm việc, kiểu giao diện) |
| `progress_tasks` | **Mục tiêu** (goal) cần đạt trong một số giờ nhất định, có thể có mục tiêu con |
| `tasks` | **Công việc** cần làm, có ngày dự kiến hoặc hạn chót, độ ưu tiên |
| `calendar_events` | **Khung giờ** đặt trên thời khóa biểu (ví dụ 14:00-16:00 ngày 5/12) |
| `fixed_schedule_items` | **Lịch cố định hằng tuần** (lớp học, ca làm), lặp lại theo thứ trong tuần |
| `time_sessions` | **Phiên làm việc**: mỗi lần bấm timer rồi dừng sẽ ghi một phiên |
| `notes` | **Ghi chú**, có thể ghim và gắn nhiều thẻ (tag) |

## 4. Chín quan hệ (các hình thoi)

Với mỗi quan hệ dưới đây, bản số `1` nằm ở thực thể đầu và `N` nằm ở thực thể sau.

| # | Quan hệ trong sơ đồ | Đọc là | Khóa ngoại (bên N giữ) |
|---|---|---|---|
| 1 | `users` **sở hữu** `progress_tasks` | Một người dùng có nhiều mục tiêu | `progress_tasks.user_id` |
| 2 | `users` **sở hữu** `tasks` | Một người dùng có nhiều công việc | `tasks.user_id` |
| 3 | `users` **viết** `notes` | Một người dùng viết nhiều ghi chú | `notes.user_id` |
| 4 | `users` **đặt** `fixed_schedule_items` | Một người dùng đặt nhiều mục lịch cố định | `fixed_schedule_items.user_id` |
| 5 | `progress_tasks` **chứa** `tasks` | Một mục tiêu gồm nhiều công việc | `tasks.progress_task_id` |
| 6 | `progress_tasks` **ghi nhận** `time_sessions` | Một mục tiêu tích lũy nhiều phiên làm việc | `time_sessions.progress_task_id` |
| 7 | `tasks` **ghi nhận** `time_sessions` | Một công việc có nhiều phiên làm việc | `time_sessions.task_id` |
| 8 | `tasks` **xếp vào** `calendar_events` | Một công việc có thể đặt vào nhiều khung giờ | `calendar_events.task_id` |
| 9 | `progress_tasks` **là cha của** `progress_tasks` | Một mục tiêu cha có nhiều mục tiêu con | `progress_tasks.parent_goal_id` |

### Giải thích riêng những quan hệ khó hiểu

**"Là cha của" (quan hệ đệ quy).**
Thực thể `progress_tasks` nối với **chính nó**. Một mục tiêu lớn (ví dụ "Học IELTS 100 giờ") có thể chia thành các mục tiêu con ("Listening", "Writing"). Mục tiêu con vẫn là một dòng của bảng `progress_tasks`, chỉ khác là cột `parent_goal_id` trỏ đến dòng của mục tiêu cha.
- Phía `1` là mục tiêu **cha**, phía `N` là các mục tiêu **con**.
- Mỗi mục tiêu con có tối đa một cha. Mục tiêu cấp cao nhất thì `parent_goal_id` là `NULL`.
- Ứng dụng chỉ cho lồng **một cấp**. Quy tắc này không nằm trong database, mà do code ứng dụng kiểm tra.

**"Ghi nhận" (xuất hiện hai lần).**
Một phiên làm việc (`time_sessions`) ghi lại thời gian bạn đã bỏ ra, và có thể gắn với **công việc**, với **mục tiêu**, hoặc cả hai. Vì vậy có hai hình thoi "ghi nhận": một từ `tasks`, một từ `progress_tasks`. Cả hai cột khóa ngoại đều **được phép trống**. Nghĩa là bạn có thể bấm timer mà không gắn vào mục tiêu hay công việc nào.

**"Chứa".**
Mục tiêu chứa công việc, nhưng **tùy chọn**. Công việc có thể không thuộc mục tiêu nào (`progress_task_id` là `NULL`). Khi xóa mục tiêu, công việc **không bị xóa** mà chỉ mất liên kết (`ON DELETE SET NULL`).

**"Xếp vào".**
Công việc chỉ cho biết **việc gì cần làm**. Khung giờ trên thời khóa biểu (`calendar_events`) cho biết **làm khi nào**. Một công việc lớn có thể chia thành nhiều khung giờ, nên đây là 1-N.

**"Sở hữu", "viết", "đặt".**
Đây chỉ là các quan hệ "thuộc về người dùng". Chúng giúp mỗi người chỉ thấy dữ liệu của mình, và khi xóa người dùng thì dữ liệu của họ bị xóa theo (`ON DELETE CASCADE`).

## 4b. Hai sơ đồ nói cùng một thứ theo hai cách

Cả hai sơ đồ mô tả **cùng một database**, chỉ khác cách vẽ.

| | Kiểu Chen (`er-model-chen`) | Kiểu bảng (`er-model-tables`) |
|---|---|---|
| Mục đích | Hiểu **ý tưởng**: có những thực thể nào, liên hệ với nhau ra sao | Thấy **cấu trúc thật**: từng cột, kiểu dữ liệu, khóa |
| Quan hệ vẽ bằng | Hình thoi có tên động từ ("sở hữu", "chứa") | Đường nối từ khóa chính sang khóa ngoại, không có hình thoi |
| Thuộc tính vẽ bằng | Elip, chỉ vẽ cột chính | Từng dòng trong bảng, đủ mọi cột |
| Bản số | Chân chim ở đầu đường nối | Chân chim ở đầu đường nối (cùng ký hiệu) |
| Dùng trong báo cáo | Phần mô hình ER khái niệm | Phần chuyển sang lược đồ quan hệ và SQL |

### Sơ đồ kiểu Chen

![ERD kiểu Chen](er-model-chen.png)

Cách đọc: tìm một hình chữ nhật, nhìn các elip quanh nó để biết bảng có cột gì (gạch chân là khóa chính), rồi đi theo đường nối qua hình thoi đến thực thể kia và đọc chân chim ở hai đầu. Vì đã ghi tên quan hệ trên hình thoi, kiểu này đọc thành câu được, ví dụ "một người dùng **sở hữu** nhiều mục tiêu".

### Sơ đồ kiểu bảng

![ERD kiểu bảng](er-model-tables.png)

Cách đọc: mỗi hộp là một bảng, mỗi dòng là một cột theo dạng `[nhãn] tên cột … kiểu dữ liệu [N]`.

- **Nhãn PK** (chữ đậm) là khóa chính, **nhãn FK** (chữ nghiêng) là khóa ngoại.
- **Ô N** nghĩa là cột này có thể để trống (`NULL`). Ví dụ `tasks.deadline` có N vì công việc có thể chỉ có ngày dự kiến.
- Đường nối đi từ **khóa chính** của bảng cha đến **khóa ngoại** của bảng con. Đầu `||` hoặc `o|` ở bảng cha, đầu chân chim `o<` ở bảng con.
- Nét liền là khóa ngoại **bắt buộc** (cột không có N), nét đứt là khóa ngoại **tùy chọn** (cột có N).

Đối chiếu từng đường trong sơ đồ bảng:

| Đường nối | Nét | Đọc là |
|---|---|---|
| `users.user_id` → `user_id` của `fixed_schedule_items`, `notes`, `progress_tasks`, `tasks`, `calendar_events`, `time_sessions` | Liền | Mọi dữ liệu đều thuộc **đúng một** người dùng, nên `user_id` bắt buộc |
| `progress_tasks.id` → `tasks.progress_task_id` | Đứt | Công việc **có thể không** thuộc mục tiêu nào |
| `progress_tasks.id` → `time_sessions.progress_task_id` | Đứt | Phiên làm việc có thể không gắn mục tiêu |
| `tasks.id` → `time_sessions.task_id` | Đứt | Phiên làm việc có thể không gắn công việc |
| `tasks.id` → `calendar_events.task_id` | Đứt | Khung giờ có thể không gắn công việc (ví dụ khung giờ tự đặt) |
| `progress_tasks.id` → `progress_tasks.parent_goal_id` | Đứt, vòng ra bên phải | Quan hệ đệ quy, xem bên dưới |

Một số điểm dễ hiểu nhầm trên sơ đồ bảng:

- **Cột `user_id` luôn là FK và bắt buộc**, còn `users.user_id` là PK. Đây là lý do `users` có nhiều đường nối đi ra nhất.
- **`time_sessions` có hai FK tùy chọn** (`task_id` và `progress_task_id`), nên có hai đường nét đứt đi vào. Một phiên làm việc gắn với công việc, với mục tiêu, cả hai, hoặc không gắn gì.
- **`users (settings)`** gộp bảng cài đặt vào người dùng, nên có các cột như `theme`, `ui_style`, `notification_email` thay vì tách ra một bảng riêng.
- Đường `users` → `time_sessions` vòng lên phía trên chỉ để tránh cắt qua các bảng khác, nó vẫn là một đường nối bình thường.

### Quan hệ "là cha của" trong cả hai kiểu

| Kiểu | Hình thoi hay đường vòng | Ý nghĩa |
|---|---|---|
| Chen | Hình thoi "là cha của" nằm trên `progress_tasks`, hai đường đều nối về chính `progress_tasks`, đầu trái là mục tiêu cha, đầu phải là mục tiêu con | Một mục tiêu có thể là cha của nhiều mục tiêu khác |
| Bảng | Đường nét đứt đi từ cột `parent_goal_id` vòng sang cột `id` của **cùng bảng**, ghi chữ "đệ quy" | `parent_goal_id` chỉ đến `id` của mục tiêu cha, và để trống nếu là mục tiêu cấp cao nhất |

## 5. Thuộc tính đặc biệt

- **Khóa chính:** hầu hết bảng dùng `id` kiểu `uuid`. Riêng `users` dùng chính `id` của hệ thống đăng nhập.
- **Đa trị:** `notes.tags` là mảng, một ghi chú có nhiều thẻ.
- **Suy diễn được:** `progress_tasks.actual_minutes` là tổng thời lượng các phiên làm việc của mục tiêu. Nó được lưu sẵn để đọc nhanh và được cập nhật bằng hàm trong database, không do người dùng nhập.
- **Miền giá trị:** `priority` ∈ {low, medium, high}, `day_of_week` ∈ {0..6} (0 = thứ Hai), `ui_style` ∈ {minimal, neo, pixel, ...}.

## 6. Ràng buộc nên nhớ

| Loại | Ví dụ |
|---|---|
| Khóa | `id` là khóa chính ở mọi bảng |
| Miền giá trị | `CHECK (priority in ('low','medium','high'))`, `CHECK (day_of_week between 0 and 6)`, `CHECK (planned_seconds > 0)` |
| Toàn vẹn tham chiếu | `ON DELETE CASCADE` cho dữ liệu thuộc người dùng, `ON DELETE SET NULL` cho `tasks.progress_task_id`, `time_sessions` và `calendar_events.task_id` |
| Nghiệp vụ | `CHECK (date IS NOT NULL OR deadline IS NOT NULL)`: công việc phải có ngày dự kiến hoặc hạn chót |

## 7. Những gì sơ đồ cố ý không vẽ

- `user_id` trong `calendar_events` và `time_sessions` có tồn tại, nhưng không vẽ quan hệ với `users` để hình gọn hơn.
- Các bảng `active_timer` (trạng thái timer đang chạy), `notification_log` (nhật ký email) và `migration_status` (cờ kỹ thuật) không có trong sơ đồ vì chúng là dữ liệu tạm hoặc dữ liệu kỹ thuật, không phải nghiệp vụ chính.
