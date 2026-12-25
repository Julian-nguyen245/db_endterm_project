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

