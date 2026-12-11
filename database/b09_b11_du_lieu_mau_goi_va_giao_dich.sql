-- ============================================================================
-- BTL2 - HỆ CƠ SỞ DỮ LIỆU (CO2013) - LỚP A01 - NHÓM 8
-- PHẦN 1.2: DỮ LIỆU MẪU NHÓM BẢNG B09 - B11 (>= 5 DÒNG / BẢNG)
-- Phụ trách: Thái Phụng Tuấn
--
-- QUY ƯỚC THỜI GIAN (Chốt Q03 - 29/11/2026):
--   * Toàn bộ cột thời điểm DATETIME2(0) lưu theo giờ UTC (SYSUTCDATETIME()).
--   * Các giá trị dưới đây đã quy đổi từ giờ VN (UTC+7) sang UTC.
--
-- QUY ƯỚC MÃ CHA THAM CHIẾU (Cần đồng bộ khi Vinh gộp 02_insert_sample_data.sql):
--   * Gia sư (GIA_SU): 'ND002' (Tiếng Anh, Tiếng Nhật), 'ND003' (Tiếng Anh),
--                      'ND004' (Tiếng Hàn, Tiếng Trung), 'ND005' (Tiếng Pháp)
--   * Học viên (HOC_VIEN): 'ND001' (vừa là HV vừa có thể là GS), 'ND006', 'ND007', 'ND008'
--   * Ngôn ngữ (NGON_NGU): 'NN01' (Tiếng Anh), 'NN02' (Tiếng Nhật), 'NN03' (Tiếng Hàn),
--                          'NN04' (Tiếng Trung), 'NN05' (Tiếng Pháp)
--
-- KỊCH BẢN DEMO ĐƯỢC PHỦ SẴN:
--   - GOI001..GOI006: Đã có học viên mua -> sp_XoaGoiChaoBan phải CHẶN xóa.
--   - GOI007, GOI008: Chưa có lượt mua nào -> sp_XoaGoiChaoBan cho phép xóa.
--   - GDM001..GDM006: Đã thanh toán thành công, còn hạn (phục vụ thống kê 2.3b, 2.4 & đặt lịch).
--   - GDM007: Đã thanh toán nhưng ĐÃ QUÁ HẠN (test Ca 08 hết hạn).
--   - GDM008: Đang chờ thanh toán (giao dịch mới nhất đang DangXuLy, test RB04/RB16).
--   - SoBuoiDaTieuHao khởi tạo bằng 0 lúc seed trước khi có BUOI_HOC; khi nạp BUOI_HOC sau Trigger 2.2.2 sẽ tự động đồng bộ.
-- ============================================================================
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

-- ----------------------------------------------------------------------------
-- B09: GOI_CHAO_BAN (8 dòng)
-- ----------------------------------------------------------------------------
INSERT INTO GOI_CHAO_BAN
    (MaGoi, TenGoi, MoTa, SoBuoi, TongHocPhi, SoNgaySuDung, TrangThaiMoBan, MaGiaSu, MaNgonNgu)
VALUES
    ('GOI001', N'IELTS Speaking 1-1 Cơ bản',       N'Luyện phát âm, phản xạ tự nhiên cho Part 1-2',              10, 3500000, 45,  N'DangMo',   'ND002', 'NN01'),
    ('GOI002', N'IELTS Writing Task 2 Chuyên sâu', N'Chấm sửa bài chi tiết theo 4 tiêu chí IELTS',                8, 3600000, 40,  N'DangMo',   'ND002', 'NN01'),
    ('GOI003', N'Tiếng Nhật Giao tiếp N4',         N'Thực hành hội thoại tình huống công sở và đời sống',        12, 4200000, 60,  N'DangMo',   'ND002', 'NN02'),
    ('GOI004', N'Tiếng Anh Thương mại B2',         N'Thuyết trình, viết email và đàm phán trong doanh nghiệp',    6, 2700000, 30,  N'DangMo',   'ND003', 'NN01'),
    ('GOI005', N'Tiếng Hàn Sơ cấp TOPIK I',        N'Nắm vững ngữ pháp nền tảng và luyện nghe nói cơ bản',       15, 4500000, 75,  N'DangMo',   'ND004', 'NN03'),
    ('GOI006', N'Tiếng Trung HSK3 Cấp tốc',        N'Luyện khẩu ngữ và ghi nhớ chữ Hán theo chủ đề',             10, 3200000, 45,  N'TamNgung', 'ND004', 'NN04'),
    ('GOI007', N'Tiếng Pháp DELF A2 (Nháp)',       N'Gói chuẩn bị mở bán, chưa có học viên mua - dùng test xóa',  5, 1800000, 30,  N'TamNgung', 'ND005', 'NN05'),
    ('GOI008', N'Tiếng Anh Du lịch Cấp tốc',       N'Mẫu hội thoại sân bay, khách sạn - chưa có học viên mua',    4, 1400000, 21,  N'DangMo',   'ND003', 'NN01');
GO

-- ----------------------------------------------------------------------------
-- B10: GOI_DA_MUA (8 dòng - mốc giờ lưu theo UTC)
-- Lưu ý: GiaDaChot của GDM001 giữ nguyên 3.200.000 dù GOI001 hiện tại là 3.500.000 (minh họa RB05)
-- ----------------------------------------------------------------------------
INSERT INTO GOI_DA_MUA
    (MaGoiDaMua, TenGoiDaChot, GiaDaChot, SoBuoiDaMua, SoNgaySuDungDaChot, ThoiDiemMua, TrangThaiThanhToan, ThoiDiemHetHanHienHanh, SoBuoiDaTieuHao, MaHocVien, MaGoi)
VALUES
    ('GDM001', N'IELTS Speaking 1-1 Cơ bản',       3200000, 10, 45, '2026-11-10 02:00:00', N'DaThanhToan',  '2026-12-25 02:05:00', 0, 'ND001', 'GOI001'),
    ('GDM002', N'IELTS Writing Task 2 Chuyên sâu', 3600000,  8, 40, '2026-11-12 07:20:00', N'DaThanhToan',  '2026-12-22 07:22:00', 0, 'ND006', 'GOI002'),
    ('GDM003', N'Tiếng Nhật Giao tiếp N4',         4200000, 12, 60, '2026-11-05 12:00:00', N'DaThanhToan',  '2027-01-04 12:03:00', 0, 'ND007', 'GOI003'),
    ('GDM004', N'Tiếng Anh Thương mại B2',         2700000,  6, 30, '2026-11-18 03:15:00', N'DaThanhToan',  '2026-12-18 03:18:00', 0, 'ND006', 'GOI004'),
    ('GDM005', N'Tiếng Hàn Sơ cấp TOPIK I',        4500000, 15, 75, '2026-11-01 01:30:00', N'DaThanhToan',  '2027-01-15 01:35:00', 0, 'ND008', 'GOI005'),
    ('GDM006', N'IELTS Speaking 1-1 Cơ bản',       3500000, 10, 45, '2026-11-20 09:00:00', N'DaThanhToan',  '2027-01-04 09:02:00', 0, 'ND007', 'GOI001'),
    ('GDM007', N'Tiếng Trung HSK3 Cấp tốc',        3200000,  5, 30, '2026-09-15 04:00:00', N'DaThanhToan',  '2026-10-15 04:05:00', 0, 'ND008', 'GOI006'),
    ('GDM008', N'Tiếng Anh Thương mại B2',         2700000,  6, 30, '2026-11-27 13:00:00', N'ChoThanhToan', NULL,                  0, 'ND001', 'GOI004');
GO

-- ----------------------------------------------------------------------------
-- B11: GIAO_DICH (10 dòng - bảo đảm mỗi gói tối đa 1 giao dịch ThanhCong, mốc giờ UTC)
-- ----------------------------------------------------------------------------
INSERT INTO GIAO_DICH
    (MaGiaoDich, MaThamChieuBenThanhToan, PhuongThucThanhToan, SoTien, ThoiDiemTao, ThoiDiemCoKetQua, TrangThaiGiaoDich, MaGoiDaMua)
VALUES
    ('GD001', 'VNPAY-261110-001', N'VNPay',       3200000, '2026-11-10 02:01:00', '2026-11-10 02:03:00', N'ThatBai',   'GDM001'),
    ('GD002', 'VNPAY-261110-002', N'VNPay',       3200000, '2026-11-10 02:04:00', '2026-11-10 02:05:00', N'ThanhCong', 'GDM001'),
    ('GD003', 'MOMO-261112-001',  N'ViMoMo',      3600000, '2026-11-12 07:21:00', '2026-11-12 07:22:00', N'ThanhCong', 'GDM002'),
    ('GD004', 'BANK-261105-001',  N'ChuyenKhoan', 4200000, '2026-11-05 12:01:00', '2026-11-05 12:03:00', N'ThanhCong', 'GDM003'),
    ('GD005', 'VISA-261118-001',  N'TheQuocTe',   2700000, '2026-11-18 03:16:00', '2026-11-18 03:18:00', N'ThanhCong', 'GDM004'),
    ('GD006', 'ZALO-261101-001',  N'ZaloPay',     4500000, '2026-11-01 01:31:00', '2026-11-01 01:35:00', N'ThanhCong', 'GDM005'),
    ('GD007', 'VNPAY-261120-001', N'VNPay',       3500000, '2026-11-20 09:00:30', '2026-11-20 09:02:00', N'ThanhCong', 'GDM006'),
    ('GD008', 'MOMO-260915-001',  N'ViMoMo',      3200000, '2026-09-15 04:01:00', '2026-09-15 04:05:00', N'ThanhCong', 'GDM007'),
    ('GD009', 'BANK-261127-001',  N'ChuyenKhoan', 2700000, '2026-11-27 13:01:00', '2026-11-27 13:02:00', N'ThatBai',   'GDM008'),
    ('GD010', NULL,               N'VNPay',       2700000, '2026-11-27 13:05:00', NULL,                  N'DangXuLy',  'GDM008');
GO
