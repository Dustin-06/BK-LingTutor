-- BTL2 A01 Nhóm 8 | Nguyễn Ngọc Duy | Seed B01–B07
-- Tài khoản giả lập. Giá trị ThongTinXacThucDaBam dưới đây không dùng để đăng nhập.
SET XACT_ABORT ON;
BEGIN TRANSACTION;

INSERT dbo.NGUOI_DUNG (MaNguoiDung, Ho, TenDem, Ten, EmailDangNhap, ThongTinXacThucDaBam, NgayTao, TrangThaiTaiKhoan, MuiGio)
VALUES
    ('ND001', N'Nguyễn', N'Văn',  N'An',    N'an@example.invalid',    'SEED_DISABLED', '2026-09-01T02:00:00', N'DangHoatDong', 'Asia/Ho_Chi_Minh'),
    ('ND002', N'Trần',   N'Thị',  N'Bình',  N'binh@example.invalid',  'SEED_DISABLED', '2026-09-01T02:05:00', N'DangHoatDong', 'Asia/Ho_Chi_Minh'),
    ('ND003', N'Lê',     N'Văn',  N'Cường', N'cuong@example.invalid', 'SEED_DISABLED', '2026-09-01T02:10:00', N'DangHoatDong', 'Asia/Ho_Chi_Minh'),
    ('ND004', N'Phạm',   N'Thị',  N'Dung',  N'dung@example.invalid',  'SEED_DISABLED', '2026-09-01T02:15:00', N'DangHoatDong', 'Asia/Ho_Chi_Minh'),
    ('ND005', N'Võ',     N'Văn',  N'Em',    N'em@example.invalid',    'SEED_DISABLED', '2026-09-01T02:20:00', N'DangHoatDong', 'Asia/Ho_Chi_Minh'),
    ('ND006', N'Đỗ',     N'Thị',  N'Giang', N'giang@example.invalid', 'SEED_DISABLED', '2026-09-01T02:25:00', N'DangHoatDong', 'Asia/Ho_Chi_Minh'),
    ('ND007', N'Hồ',     N'Văn',  N'Hải',   N'hai@example.invalid',   'SEED_DISABLED', '2026-09-01T02:30:00', N'DangHoatDong', 'Asia/Ho_Chi_Minh'),
    ('ND008', N'Bùi',    N'Thị',  N'Lan',   N'lan@example.invalid',   'SEED_DISABLED', '2026-09-01T02:35:00', N'DangHoatDong', 'Asia/Ho_Chi_Minh'),
    ('ND009', N'Phan',   N'Bảo',  N'Linh',  N'linh@example.invalid',  'SEED_DISABLED', '2026-09-02T02:00:00', N'BiKhoa',       'Asia/Ho_Chi_Minh'),
    ('ND010', N'Vũ',     N'Đức',  N'Minh',  N'minh@example.invalid',  'SEED_DISABLED', '2026-09-02T02:05:00', N'NgungSuDung',  'Asia/Ho_Chi_Minh'),
    ('ND011', N'Đặng',   N'Mai',  N'Ngọc',  N'ngoc@example.invalid',  'SEED_DISABLED', '2026-09-02T02:10:00', N'DangHoatDong', 'Asia/Ho_Chi_Minh'),
    ('ND012', N'Cao',    N'Thảo', N'Vy',    N'vy@example.invalid',    'SEED_DISABLED', '2026-09-02T02:15:00', N'DangHoatDong', 'Asia/Ho_Chi_Minh');

INSERT dbo.NGUOI_DUNG_SDT (MaNguoiDung, SoDienThoai)
VALUES ('ND001', '0000000001'), ('ND001', '0000000005'), ('ND002', '0000000005'),
       ('ND003', '0000000005'), ('ND004', '0000000005'), ('ND006', '0000000006');

INSERT dbo.HOC_VIEN (MaNguoiDung, NhuCauHocTap, HinhThucHocUaThich, TrinhDoHienTai)
VALUES
    ('ND001', N'Luyện IELTS Speaking',       N'Trực tuyến 1:1', N'B1'),
    ('ND002', N'Luyện nói tiếng Pháp',       N'Trực tuyến 1:1', N'A2'),
    ('ND006', N'Viết học thuật và email',    N'Trực tuyến 1:1', N'B2'),
    ('ND007', N'Chuẩn bị thi JLPT N4',       N'Trực tuyến 1:1', N'N5'),
    ('ND008', N'Giao tiếp tiếng Hàn cơ bản', N'Trực tuyến 1:1', N'Sơ cấp'),
    ('ND010', N'Ôn tiếng Anh công việc',     N'Trực tuyến 1:1', N'B1'),
    ('ND011', N'Luyện phỏng vấn tiếng Anh',  N'Trực tuyến 1:1', N'B2'),
    ('ND012', N'Học tiếng Trung du lịch',    N'Trực tuyến 1:1', N'Mới bắt đầu');

INSERT dbo.GIA_SU (MaNguoiDung, GioiThieuChuyenMon, URLVideoGioiThieu, SoNamKinhNghiem, ThoiDiemBatDauNhanHocVien)
VALUES
    ('ND001', N'Giao tiếp tiếng Anh cho người mới',  N'https://example.invalid/video/nd001', 2, '2026-09-03T02:00:00'),
    ('ND002', N'Luyện thi IELTS và JLPT',            N'https://example.invalid/video/nd002', 7, '2026-09-03T02:00:00'),
    ('ND003', N'Tiếng Anh thương mại và du lịch',    N'https://example.invalid/video/nd003', 5, '2026-09-03T02:00:00'),
    ('ND004', N'Tiếng Hàn và tiếng Trung sơ cấp',    N'https://example.invalid/video/nd004', 8, '2026-09-03T02:00:00'),
    ('ND005', N'Luyện tiếng Pháp và thi DELF',       N'https://example.invalid/video/nd005', 4, '2026-09-03T02:00:00'),
    ('ND009', N'Phát âm tiếng Anh',                  N'https://example.invalid/video/nd009', 3, '2026-09-03T02:00:00'),
    ('ND010', N'Tiếng Nhật giao tiếp',               N'https://example.invalid/video/nd010', 1, '2026-09-03T02:00:00'),
    ('ND011', N'Tiếng Pháp nhập môn',                N'https://example.invalid/video/nd011', 0, '2026-09-03T02:00:00');

INSERT dbo.CHUNG_CHI (MaChungChi, TenChungChi, ToChucCap, NgayCap, NgayHetHan, DuongDanChungMinh, MaGiaSu)
VALUES
    ('CC001', N'IELTS Academic', N'British Council',         '20250815', '20270815', N'https://example.invalid/cc/001', 'ND002'),
    ('CC002', N'JLPT N1',        N'Japan Foundation',        '20231220', NULL,       N'https://example.invalid/cc/002', 'ND002'),
    ('CC003', N'Cambridge C1',   N'Cambridge English',       '20240110', NULL,       N'https://example.invalid/cc/003', 'ND003'),
    ('CC004', N'TOPIK II cấp 6', N'NIIED',                   '20250310', '20270310', N'https://example.invalid/cc/004', 'ND004'),
    ('CC005', N'DALF C1',        N'France Éducation international', '20240618', NULL, N'https://example.invalid/cc/005', 'ND005');

INSERT dbo.NGON_NGU (MaNgonNgu, TenNgonNgu)
VALUES ('NN01', N'Tiếng Anh'), ('NN02', N'Tiếng Nhật'), ('NN03', N'Tiếng Hàn'),
       ('NN04', N'Tiếng Trung'), ('NN05', N'Tiếng Pháp');

INSERT dbo.GIA_SU_DAY_NGON_NGU (MaGiaSu, MaNgonNgu, GioiThieuKinhNghiem)
VALUES
    ('ND001', 'NN01', N'Dạy giao tiếp tiếng Anh từ trình độ A1.'),
    ('ND002', 'NN01', N'Luyện IELTS Speaking và Writing theo band mục tiêu.'),
    ('ND002', 'NN02', N'Ôn JLPT N5 đến N3 và luyện hội thoại.'),
    ('ND003', 'NN01', N'Dạy tiếng Anh công việc và các tình huống du lịch.'),
    ('ND004', 'NN03', N'Dạy phát âm tiếng Hàn và ôn TOPIK sơ cấp.'),
    ('ND004', 'NN04', N'Ôn từ vựng và luyện nghe nói HSK 1 đến 3.'),
    ('ND005', 'NN05', N'Chuẩn bị DELF A1 đến B2.'),
    ('ND009', 'NN01', N'Hướng dẫn phát âm và phản xạ hội thoại.'),
    ('ND010', 'NN02', N'Luyện giao tiếp tiếng Nhật trình độ N5.'),
    ('ND011', 'NN05', N'Hướng dẫn phát âm tiếng Pháp nhập môn.');

COMMIT TRANSACTION;
GO
