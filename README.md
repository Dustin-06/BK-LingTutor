# LingTutor

LingTutor là nền tảng kết nối học viên với gia sư ngoại ngữ để học trực tuyến 1 kèm 1. Đây là **đồ án nhóm 6 thành viên** của môn Hệ cơ sở dữ liệu (CO2013), Trường Đại học Bách khoa, ĐHQG-HCM. Repo này là bản portfolio của **Nguyễn Ngọc Duy**, một thành viên trong nhóm.

## Tính năng của dự án

- **Học viên** tìm gia sư, mua gói học, đặt hoặc đổi lịch và theo dõi lộ trình.
- **Gia sư** quản lý gói học, công bố khung giờ rảnh và theo dõi thu nhập.
- **Quản trị viên** quản lý gói học và xem thống kê doanh thu theo gia sư.

## Đóng góp của Nguyễn Ngọc Duy

- **Thiết kế cơ sở dữ liệu.** Viết DDL và dữ liệu mẫu cho [7 bảng tài khoản và hồ sơ](database/b01_b07_ddl_tai_khoan_va_ho_so.sql), gồm hồ sơ học viên, gia sư, chứng chỉ và ngôn ngữ giảng dạy.
- **Tìm kiếm gói học bằng T-SQL.** Viết [`sp_TimKiemGoiChaoBan`](database/06_sp_tim_kiem_goi_chao_ban.sql), kết hợp 4 bảng để lọc theo từ khóa, ngôn ngữ và trạng thái mở bán, đồng thời hỗ trợ sắp xếp theo học phí hoặc số buổi.
- **Giao diện quản lý gói học.** Xây dựng [màn hình React](frontend/src/PackagesPage.jsx) để tìm kiếm, tạo, sửa và xóa gói học qua REST API. Viết [kiểm thử](frontend/src/packages.test.js) cho dữ liệu gửi từ biểu mẫu và [kiểm thử tích hợp SQL](database/tests/test_tich_hop_tai_khoan_va_tim_goi.sql) cho phần tài khoản và tìm kiếm.

## Công nghệ

- **Cơ sở dữ liệu** dùng SQL Server 2022 và T-SQL.
- **Backend** dùng Node.js và Express.
- **Frontend** dùng React, Vite và Tailwind CSS.

## Chạy trên máy cá nhân

Cần Node.js 22.12 trở lên, PowerShell, SQL Server 2022 bật TCP/IP và SQL Server Authentication, cùng công cụ `sqlcmd`. Bản đồ án dùng tài khoản mẫu và cơ chế đăng nhập dành cho môi trường cục bộ.

1. Tạo database trống `BK_LingTutor_Demo` và SQL login `lingtutor_app` với mật khẩu tự đặt. Giữ quyền mặc định của login, rồi chạy các lệnh sau từ thư mục gốc bằng Windows Authentication có quyền cài cơ sở dữ liệu.

   ```powershell
   ./scripts/install-demo-database.ps1 -Server 'tcp:127.0.0.1,1433' -Database 'BK_LingTutor_Demo'
   sqlcmd -S 'tcp:127.0.0.1,1433' -E -C -I -b -f 65001 -d 'BK_LingTutor_Demo' -i database/11_backend_permissions.sql
   ```

2. Sao chép `backend/.env.example` thành `backend/.env`. Điền `DB_PASSWORD` bằng mật khẩu SQL login và tự đặt `DEMO_LOGIN_PASSWORD` cho ứng dụng cục bộ. Mở terminal thứ nhất từ thư mục gốc và chạy backend.

   ```powershell
   Set-Location backend
   npm ci
   npm run dev
   ```

3. Mở terminal thứ hai từ thư mục gốc và chạy frontend.

   ```powershell
   Set-Location frontend
   npm ci
   npm run dev
   ```

Mở [localhost:5173](http://localhost:5173), chọn tài khoản mẫu trên màn hình đăng nhập và nhập mật khẩu bạn đặt trong `DEMO_LOGIN_PASSWORD`. Chọn vai trò quản trị viên rồi mở **Gói học** (`/packages`) để xem phần giao diện mình phụ trách.

## Kiểm thử

Chạy `npm test` trong từng thư mục `backend/` và `frontend/` sau khi cài dependencies. Frontend có thể kiểm tra bản dựng bằng `npm run build`.
