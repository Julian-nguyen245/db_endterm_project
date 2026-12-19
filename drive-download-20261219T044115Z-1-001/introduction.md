# Giới thiệu nhanh: FlowSpace và database

## FlowSpace là gì?

**FlowSpace** là ứng dụng web quản lý tiến độ và lập kế hoạch cá nhân. Người dùng đặt mục tiêu theo số giờ, tạo công việc, xếp công việc vào thời khóa biểu tuần, bấm timer khi làm việc và viết ghi chú. Ứng dụng còn có thống kê tiến độ, gửi email nhắc việc, và có thể cài lên điện thoại (PWA, vỏ Android/iOS bằng Capacitor).

Các khối chức năng chính:

| Chức năng | Mô tả ngắn |
|---|---|
| Goals | Mục tiêu có tổng số giờ, có thể chia mục tiêu con |
| Tasks | Công việc có ngày dự kiến hoặc hạn chót, độ ưu tiên |
| Timetable | Thời khóa biểu tuần và lịch cố định hằng tuần |
| Timer | Đếm giờ (stopwatch) hoặc đếm ngược, mỗi lần dừng lưu thành một phiên |
| Notes | Ghi chú, ghim, gắn thẻ |
| Stats | Biểu đồ tiến độ theo mục tiêu và theo tuần |

## Công nghệ

- **Giao diện và logic:** Next.js (React, TypeScript), triển khai trên Vercel.
- **Database và đăng nhập:** Supabase (PostgreSQL).
- **Di động:** PWA và Capacitor, tải lại chính trang web đã triển khai.

## Mối quan hệ giữa dự án và database

Database không đứng riêng. Nó là nơi **lưu mọi dữ liệu** của ứng dụng, và mỗi phần giao diện đọc ghi vào một bảng cụ thể.

| Phần của ứng dụng | Bảng trong database |
|---|---|
| Trang Goals | `progress_tasks` (mục tiêu con dùng cột `parent_goal_id`) |
| Trang Tasks | `tasks` |
| Timetable (khung giờ) | `calendar_events` |
| Timetable (lịch cố định) | `fixed_schedule_items` |
| Timer và lịch sử phiên | `time_sessions` (timer đang chạy nằm tạm ở `active_timer`) |
| Notes | `notes` |
| Settings (theme, giờ làm việc, kiểu giao diện) | `settings`, trong sơ đồ ER gộp vào thực thể `users` |
| Email nhắc việc | `notification_log` |

Một số điểm cần nắm:

1. **Mỗi người chỉ thấy dữ liệu của mình.** Mọi bảng có cột `user_id`, và Supabase dùng Row Level Security (RLS) để chặn truy cập chéo giữa người dùng.
2. **Database tự làm một phần logic.** Ví dụ trigger tự cập nhật `updated_at`, và hàm RPC (`stop_timer`) lưu phiên làm việc rồi cộng thời gian vào mục tiêu (`actual_minutes`). Vì vậy dữ liệu tổng hợp luôn khớp với các phiên.
3. **Schema thay đổi theo từng bước.** Các file trong `supabase/migrations/` (`0001` đến `0013`) cho thấy database lớn dần cùng ứng dụng. Ví dụ: mục tiêu con (`0004`), lịch cố định theo tuần (`0008`), kiểu giao diện (`0010`), timer đếm ngược (`0013`).
4. **Sơ đồ ER là bản tóm lược của schema.** Nó chỉ vẽ 7 thực thể nghiệp vụ chính và bỏ qua bảng kỹ thuật. Cách đọc sơ đồ xem ở [giai-thich-er-diagram.md](giai-thich-er-diagram.md).

## Các file trong thư mục này

| File | Nội dung |
|---|---|
| `er-model-chen.svg` / `.png` / `.drawio` | ERD kiểu Chen có màu, kèm chú thích ký hiệu |
| `er-model-tables.svg` / `.png` / `.drawio` | ERD dạng bảng: đủ cột, kiểu dữ liệu, PK/FK, NULL |
| `er-model.drawio` / `er-model.drawio.svg` | Bản sơ đồ đầu tiên (đơn giản) |
| `giai-thich-er-diagram.md` | Giải thích ký hiệu, bản số 1/N và từng quan hệ |
| `kich-ban-bao-cao-er.md` | Kịch bản báo cáo midterm |
| `introduction.md` | File này |
