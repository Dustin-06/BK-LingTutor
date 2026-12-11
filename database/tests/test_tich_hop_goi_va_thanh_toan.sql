-- ============================================================================
-- BTL2 - HỆ CƠ SỞ DỮ LIỆU (CO2013) - LỚP A01 - NHÓM 8
-- KIỂM THỬ TÍCH HỢP PHẦN TUẤN: B09-B11, F01-F06, RB16 (K01/K05/K08-K11), MỤC 2.1
-- Phụ trách: Thái Phụng Tuấn
-- Yêu cầu trước khi chạy: Đã nạp đủ 22 bảng DDL, toàn bộ trigger (gồm 04d, 04 Khang, 05 Vinh),
--                         seed 22 bảng, và 03_sp_crud_goi_chao_ban.sql.
-- ============================================================================
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET NOCOUNT ON;
GO

PRINT N'=== BAT DAU KIEM THU TICH HOP GOI VA THANH TOAN (B09-B11 + 04d + 03) ===';
GO

-- Kiểm tra số dòng seed B09-B11 & Đối soát RB16 sau seed (Mục 8.5)
IF (SELECT COUNT(*) FROM dbo.GOI_CHAO_BAN) < 8
   OR (SELECT COUNT(*) FROM dbo.GOI_DA_MUA) < 8
   OR (SELECT COUNT(*) FROM dbo.GIAO_DICH) < 10
    THROW 51190, N'FAIL: Dữ liệu seed B09-B11 chưa đủ 8/8/10 dòng.', 1;

IF EXISTS (
    SELECT 1
    FROM dbo.GOI_DA_MUA AS m
    LEFT JOIN dbo.GIAO_DICH AS gd
        ON gd.MaGoiDaMua = m.MaGoiDaMua AND gd.TrangThaiGiaoDich = N'ThanhCong'
    WHERE m.TrangThaiThanhToan = N'DaThanhToan'
      AND (
          gd.MaGiaoDich IS NULL
          OR gd.SoTien <> m.GiaDaChot
          OR gd.ThoiDiemTao < m.ThoiDiemMua
          OR gd.ThoiDiemCoKetQua IS NULL
          OR m.ThoiDiemHetHanHienHanh < gd.ThoiDiemCoKetQua
      )
)
    THROW 51190, N'FAIL [RECON-RB16]: Có gói DaThanhToan sau seed thiếu/lệch chứng từ ThanhCong.', 1;
PRINT N'PASS [SEED & RECON-RB16]: B09-B11 đủ dòng và mọi gói DaThanhToan đều khớp chứng từ ThanhCong.';

-- ============================================================================
-- 1. Hồi quy F01 - F06 & K01, K05, K08, K09, K10, K11 + Tương thích Vinh/Khang
-- ============================================================================

-- F01: Tự mua gói của chính mình (ND002 mua GOI001 của ND002) -> phải CHẶN (51101)
BEGIN TRY
    BEGIN TRANSACTION;
    INSERT INTO dbo.GOI_DA_MUA (MaGoiDaMua, TenGoiDaChot, GiaDaChot, SoBuoiDaMua, SoNgaySuDungDaChot, TrangThaiThanhToan, MaHocVien, MaGoi)
    SELECT 'TST_F01', TenGoi, TongHocPhi, SoBuoi, SoNgaySuDung, N'ChoThanhToan', 'ND002', MaGoi
    FROM dbo.GOI_CHAO_BAN WHERE MaGoi = 'GOI001';
    ROLLBACK TRANSACTION;
    THROW 51190, N'FAIL [F01]: Cho phép tự mua gói của chính mình.', 1;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    IF ERROR_NUMBER() <> 51101 THROW;
    PRINT N'PASS [F01]: Chặn tự mua gói của chính mình (51101).';
END CATCH;

-- F02-A: Tài khoản vừa bị khóa (ND001 -> BiKhoa) tạo lượt mua mới -> phải CHẶN (51102)
BEGIN TRY
    BEGIN TRANSACTION;
    UPDATE dbo.NGUOI_DUNG SET TrangThaiTaiKhoan = N'BiKhoa' WHERE MaNguoiDung = 'ND001';
    INSERT INTO dbo.GOI_DA_MUA (MaGoiDaMua, TenGoiDaChot, GiaDaChot, SoBuoiDaMua, SoNgaySuDungDaChot, TrangThaiThanhToan, MaHocVien, MaGoi)
    SELECT 'TST_F02A', TenGoi, TongHocPhi, SoBuoi, SoNgaySuDung, N'ChoThanhToan', 'ND001', MaGoi
    FROM dbo.GOI_CHAO_BAN WHERE MaGoi = 'GOI001';
    ROLLBACK TRANSACTION;
    THROW 51190, N'FAIL [F02-A]: Tài khoản BiKhoa vẫn tạo được lượt mua.', 1;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    IF ERROR_NUMBER() <> 51102 THROW;
    PRINT N'PASS [F02-A]: Chặn tài khoản BiKhoa tạo lượt mua mới (51102).';
END CATCH;

-- F02-B: Tài khoản NgungSuDung (ND010 trong seed Duy) tạo lượt mua mới -> phải CHẶN (51102)
IF EXISTS (SELECT 1 FROM dbo.HOC_VIEN WHERE MaNguoiDung = 'ND010')
BEGIN
    BEGIN TRY
        BEGIN TRANSACTION;
        INSERT INTO dbo.GOI_DA_MUA (MaGoiDaMua, TenGoiDaChot, GiaDaChot, SoBuoiDaMua, SoNgaySuDungDaChot, TrangThaiThanhToan, MaHocVien, MaGoi)
        SELECT 'TST_F02B', TenGoi, TongHocPhi, SoBuoi, SoNgaySuDung, N'ChoThanhToan', 'ND010', MaGoi
        FROM dbo.GOI_CHAO_BAN WHERE MaGoi = 'GOI001';
        ROLLBACK TRANSACTION;
        THROW 51190, N'FAIL [F02-B]: Tài khoản NgungSuDung vẫn tạo được lượt mua.', 1;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
        IF ERROR_NUMBER() <> 51102 THROW;
        PRINT N'PASS [F02-B]: Chặn tài khoản NgungSuDung tạo lượt mua mới (51102).';
    END CATCH;
END

-- F03-A & F03-B: Cặp (ND005, NN01) không tồn tại trong GIA_SU_DAY_NGON_NGU -> FK ghép chặn (547)
BEGIN TRY
    BEGIN TRANSACTION;
    INSERT INTO dbo.GOI_CHAO_BAN
    VALUES ('TST_F03', N'Gói sai ngôn ngữ', N'Mô tả hợp lệ', 5, 1000000, 15, N'DangMo', 'ND005', 'NN01');
    ROLLBACK TRANSACTION;
    THROW 51190, N'FAIL [F03-A]: Cho phép INSERT cặp GS-NN không thuộc B07.', 1;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    IF ERROR_NUMBER() <> 547 THROW;
    PRINT N'PASS [F03-A]: FK ghép chặn INSERT cặp GS-NN không hợp lệ (547).';
END CATCH;

BEGIN TRY
    BEGIN TRANSACTION;
    UPDATE dbo.GOI_CHAO_BAN SET MaNgonNgu = 'NN01' WHERE MaGoi = 'GOI007';
    ROLLBACK TRANSACTION;
    THROW 51190, N'FAIL [F03-B]: Cho phép UPDATE cặp GS-NN không thuộc B07.', 1;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    IF ERROR_NUMBER() <> 547 THROW;
    PRINT N'PASS [F03-B]: FK ghép chặn UPDATE cặp GS-NN không hợp lệ (547).';
END CATCH;

-- F04: Sửa trực tiếp cột snapshot trên GOI_DA_MUA -> phải CHẶN (51104)
BEGIN TRY
    BEGIN TRANSACTION;
    UPDATE dbo.GOI_DA_MUA SET TenGoiDaChot = N'Tên sửa trái phép', SoBuoiDaMua = 9 WHERE MaGoiDaMua = 'GDM001';
    ROLLBACK TRANSACTION;
    THROW 51190, N'FAIL [F04]: Cho phép sửa điều kiện đã chốt trên GOI_DA_MUA.', 1;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    IF ERROR_NUMBER() <> 51104 THROW;
    PRINT N'PASS [F04]: Chặn sửa trực tiếp snapshot trên GOI_DA_MUA (51104).';
END CATCH;

-- F05-A & F05-C: Đổi MaGiaSu gói đã bán ở B09 (51105) & đổi MaGoi nguồn ở B10 (51104)
BEGIN TRY
    BEGIN TRANSACTION;
    UPDATE dbo.GOI_CHAO_BAN SET MaGiaSu = 'ND003' WHERE MaGoi = 'GOI001';
    ROLLBACK TRANSACTION;
    THROW 51190, N'FAIL [F05-A]: Cho phép đổi gia sư gói đã có lượt mua.', 1;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    IF ERROR_NUMBER() <> 51105 THROW;
    PRINT N'PASS [F05-A]: Chặn đổi gia sư của gói chào bán đã có lượt mua (51105).';
END CATCH;

BEGIN TRY
    BEGIN TRANSACTION;
    UPDATE dbo.GOI_DA_MUA SET MaGoi = 'GOI004' WHERE MaGoiDaMua = 'GDM001';
    ROLLBACK TRANSACTION;
    THROW 51190, N'FAIL [F05-C]: Cho phép đổi MaGoi nguồn trên GOI_DA_MUA.', 1;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    IF ERROR_NUMBER() <> 51104 THROW;
    PRINT N'PASS [F05-C]: Chặn đổi MaGoi nguồn trên GOI_DA_MUA (51104).';
END CATCH;

-- F06 (DDL): MoTa NULL (515), MoTa khoảng trắng (547), 500 ký tự (OK), 501 ký tự (2628)
BEGIN TRY
    BEGIN TRANSACTION;
    UPDATE dbo.GOI_CHAO_BAN SET MoTa = NULL WHERE MaGoi = 'GOI001';
    ROLLBACK TRANSACTION;
    THROW 51190, N'FAIL [F06-NULL]: Cho phép MoTa NULL ở B09.', 1;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    IF ERROR_NUMBER() <> 515 THROW;
    PRINT N'PASS [F06-DDL-NULL]: Chặn MoTa NULL (515).';
END CATCH;

BEGIN TRY
    BEGIN TRANSACTION;
    UPDATE dbo.GOI_CHAO_BAN SET MoTa = N'   ' WHERE MaGoi = 'GOI001';
    ROLLBACK TRANSACTION;
    THROW 51190, N'FAIL [F06-BLANK]: Cho phép MoTa toàn khoảng trắng ở B09.', 1;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    IF ERROR_NUMBER() <> 547 THROW;
    PRINT N'PASS [F06-DDL-BLANK]: Chặn MoTa toàn khoảng trắng (547).';
END CATCH;

BEGIN TRANSACTION;
UPDATE dbo.GOI_CHAO_BAN SET MoTa = REPLICATE(N'a', 500) WHERE MaGoi = 'GOI001';
ROLLBACK TRANSACTION;
PRINT N'PASS [F06-DDL-500]: Cho phép MoTa đúng 500 ký tự.';

BEGIN TRY
    BEGIN TRANSACTION;
    UPDATE dbo.GOI_CHAO_BAN SET MoTa = REPLICATE(N'a', 501) WHERE MaGoi = 'GOI001';
    ROLLBACK TRANSACTION;
    THROW 51190, N'FAIL [F06-501]: Không chặn MoTa 501 ký tự.', 1;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    IF ERROR_NUMBER() <> 2628 THROW;
    PRINT N'PASS [F06-DDL-501]: Chặn MoTa 501 ký tự (2628).';
END CATCH;

-- K01 & K05: Xóa hoặc sửa giao dịch đã ThanhCong -> phải CHẶN (51111, 51112)
BEGIN TRY
    BEGIN TRANSACTION;
    DELETE FROM dbo.GIAO_DICH WHERE MaGiaoDich = 'GD002';
    ROLLBACK TRANSACTION;
    THROW 51190, N'FAIL [K01/K05-DEL]: Cho phép xóa giao dịch ThanhCong.', 1;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    IF ERROR_NUMBER() <> 51111 THROW;
    PRINT N'PASS [K01/K05-DEL]: Chặn xóa giao dịch đã ThanhCong (51111).';
END CATCH;

BEGIN TRY
    BEGIN TRANSACTION;
    UPDATE dbo.GIAO_DICH SET SoTien = 1 WHERE MaGiaoDich = 'GD002';
    ROLLBACK TRANSACTION;
    THROW 51190, N'FAIL [K05-UPD]: Cho phép sửa giao dịch ThanhCong.', 1;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    IF ERROR_NUMBER() <> 51112 THROW;
    PRINT N'PASS [K05-UPD]: Chặn sửa giao dịch đã ThanhCong (51112).';
END CATCH;

-- K08 & K09: Tự bật DaThanhToan không có hạn (547) hoặc không có giao dịch ThanhCong (51108)
BEGIN TRY
    BEGIN TRANSACTION;
    UPDATE dbo.GOI_DA_MUA SET TrangThaiThanhToan = N'DaThanhToan', ThoiDiemHetHanHienHanh = NULL WHERE MaGoiDaMua = 'GDM008';
    ROLLBACK TRANSACTION;
    THROW 51190, N'FAIL [K09]: Cho phép DaThanhToan khi ThoiDiemHetHanHienHanh NULL.', 1;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    IF ERROR_NUMBER() <> 547 THROW;
    PRINT N'PASS [K09]: DDL CHECK chặn DaThanhToan thiếu hạn (547).';
END CATCH;

BEGIN TRY
    BEGIN TRANSACTION;
    UPDATE dbo.GOI_DA_MUA
    SET TrangThaiThanhToan = N'DaThanhToan', ThoiDiemHetHanHienHanh = DATEADD(DAY, 30, SYSUTCDATETIME())
    WHERE MaGoiDaMua = 'GDM008';
    ROLLBACK TRANSACTION;
    THROW 51190, N'FAIL [K08]: Cho phép kích hoạt DaThanhToan khi chưa có giao dịch ThanhCong.', 1;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    IF ERROR_NUMBER() <> 51108 THROW;
    PRINT N'PASS [K08]: Chặn kích hoạt DaThanhToan khi chưa có giao dịch ThanhCong (51108).';
END CATCH;

-- K08 (Hợp lệ): Kích hoạt GDM008 qua sp_XacNhanThanhToanGoi
BEGIN TRANSACTION;
EXEC dbo.sp_XacNhanThanhToanGoi
    @MaGiaoDich = 'GD_TST_008',
    @MaGoiDaMua = 'GDM008',
    @PhuongThucThanhToan = N'VNPay',
    @SoTien = 2700000,
    @MaThamChieuBenThanhToan = 'VNPAY-TST-008',
    @ThoiDiemTao = '2026-11-28 00:00:00',
    @ThoiDiemCoKetQua = '2026-11-28 00:01:00';
IF NOT EXISTS (
    SELECT 1 FROM dbo.GOI_DA_MUA
    WHERE MaGoiDaMua = 'GDM008'
      AND TrangThaiThanhToan = N'DaThanhToan'
      AND ThoiDiemHetHanHienHanh = '2026-12-28 00:01:00'
)
    THROW 51190, N'FAIL [K08-OK]: sp_XacNhanThanhToanGoi cập nhật sai trạng thái hoặc hạn.', 1;
ROLLBACK TRANSACTION;
PRINT N'PASS [K08-OK]: sp_XacNhanThanhToanGoi kích hoạt giao dịch + gói nguyên tử thành công.';

-- K10: Giao dịch có ThoiDiemTao < GOI_DA_MUA.ThoiDiemMua -> phải CHẶN (51113)
BEGIN TRY
    BEGIN TRANSACTION;
    INSERT INTO dbo.GIAO_DICH (MaGiaoDich, PhuongThucThanhToan, SoTien, ThoiDiemTao, ThoiDiemCoKetQua, TrangThaiGiaoDich, MaGoiDaMua)
    VALUES ('GD_TST_K10', N'VNPay', 2700000, '2026-11-27 12:59:00', '2026-11-27 12:59:30', N'ThatBai', 'GDM008');
    ROLLBACK TRANSACTION;
    THROW 51190, N'FAIL [K10]: Cho phép giao dịch tạo trước thời điểm mua gói.', 1;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    IF ERROR_NUMBER() <> 51113 THROW;
    PRINT N'PASS [K10]: Chặn giao dịch có ThoiDiemTao trước ThoiDiemMua (51113).';
END CATCH;

-- K11: Tự sửa ThoiDiemHetHanHienHanh trực tiếp trên GOI_DA_MUA -> phải CHẶN (51109)
BEGIN TRY
    BEGIN TRANSACTION;
    UPDATE dbo.GOI_DA_MUA SET ThoiDiemHetHanHienHanh = DATEADD(DAY, 30, ThoiDiemHetHanHienHanh) WHERE MaGoiDaMua = 'GDM007';
    ROLLBACK TRANSACTION;
    THROW 51190, N'FAIL [K11]: Cho phép sửa trực tiếp ThoiDiemHetHanHienHanh.', 1;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    IF ERROR_NUMBER() <> 51109 THROW;
    PRINT N'PASS [K11]: Chặn sửa trực tiếp ThoiDiemHetHanHienHanh (51109).';
END CATCH;

-- P12: Sửa tên, mô tả, giá, số buổi, số ngày gói đã mua (không đổi GS/NN) -> PHẢI CHO PHÉP
BEGIN TRANSACTION;
UPDATE dbo.GOI_CHAO_BAN
SET TenGoi = N'IELTS Speaking Mới', TongHocPhi = 3900000, SoBuoi = 12, SoNgaySuDung = 50
WHERE MaGoi = 'GOI001';
IF EXISTS (SELECT 1 FROM dbo.GOI_DA_MUA WHERE MaGoiDaMua = 'GDM001' AND (GiaDaChot <> 3200000 OR SoBuoiDaMua <> 10))
    THROW 51190, N'FAIL [P12]: Sửa GOI_CHAO_BAN làm biến đổi snapshot GDM001.', 1;
ROLLBACK TRANSACTION;
PRINT N'PASS [P12]: Sửa điều kiện GOI001 giữ nguyên snapshot GDM001.';

-- Tương thích Vinh 05 (SoBuoiDaTieuHao) & Khang RB07 (+7 ngày khi DaHuyGS) qua sp_HuyBuoiHoc thật
IF OBJECT_ID(N'dbo.trg_BuoiHoc_KiemTraNghiepVu') IS NOT NULL
   AND OBJECT_ID(N'dbo.trg_BuoiHoc_CapNhatSoBuoiGoiDaMua') IS NOT NULL
   AND OBJECT_ID(N'dbo.sp_HuyBuoiHoc') IS NOT NULL
BEGIN
    BEGIN TRANSACTION;
    DECLARE @OldHan DATETIME2(0) = (SELECT ThoiDiemHetHanHienHanh FROM dbo.GOI_DA_MUA WHERE MaGoiDaMua = 'GDM006');
    DECLARE @OldTieuHao INT = (SELECT SoBuoiDaTieuHao FROM dbo.GOI_DA_MUA WHERE MaGoiDaMua = 'GDM006');

    -- Hai khung cách hiện tại +3h và +6h để hợp lệ RB03 (+2h) và hủy học viên muộn (<24h)
    INSERT INTO dbo.KHUNG_GIO_RANH (MaKhungGio, ThoiDiemBatDau, MaGiaSu)
    VALUES ('KG_TST_1', DATEADD(HOUR, 3, SYSUTCDATETIME()), 'ND002'),
           ('KG_TST_2', DATEADD(HOUR, 6, SYSUTCDATETIME()), 'ND002');

    INSERT INTO dbo.BUOI_HOC (MaBuoiHoc, LoaiBuoiHoc, URLPhongHoc, TrangThaiBuoiHoc, MaHocVien, MaKhungGio, MaGoiDaMua)
    VALUES ('BH_TST_1', N'HocChinhThuc', N'https://example.invalid/t1', N'DaDat', 'ND007', 'KG_TST_1', 'GDM006'),
           ('BH_TST_2', N'HocChinhThuc', N'https://example.invalid/t2', N'DaDat', 'ND007', 'KG_TST_2', 'GDM006');

    -- HV hủy trước 3h (<24h) -> DaHuyHVMuon -> kích hoạt Trigger 05 Vinh tăng SoBuoiDaTieuHao +1
    EXEC dbo.sp_HuyBuoiHoc @MaBuoiHoc = 'BH_TST_1', @MaNguoiHuy = 'ND007', @LyDo = N'Test hủy muộn dưới 24h';
    IF (SELECT SoBuoiDaTieuHao FROM dbo.GOI_DA_MUA WHERE MaGoiDaMua = 'GDM006') <> @OldTieuHao + 1
        THROW 51190, N'FAIL [TIEU_HAO-05]: Trigger 2.2.2 không tăng SoBuoiDaTieuHao khi tương tác 04d.', 1;

    -- GS hủy -> DaHuyGS -> kích hoạt Trigger Khang RB07 cộng +7 ngày vào ThoiDiemHetHanHienHanh
    EXEC dbo.sp_HuyBuoiHoc @MaBuoiHoc = 'BH_TST_2', @MaNguoiHuy = 'ND002', @LyDo = N'Gia sư bận đột xuất';
    IF (SELECT ThoiDiemHetHanHienHanh FROM dbo.GOI_DA_MUA WHERE MaGoiDaMua = 'GDM006') <> DATEADD(DAY, 7, @OldHan)
        THROW 51190, N'FAIL [LICH_HOC-RB07]: Trigger RB07 không cộng được +7 ngày khi có 04d.', 1;

    ROLLBACK TRANSACTION;
    PRINT N'PASS [COMPAT]: Tương thích 100% với sp_HuyBuoiHoc, Trigger 05 (Vinh) và Trigger RB07 (Khang).';
END

-- ============================================================================
-- 2. Kiểm thử toàn bộ Mục 2.1 (03_sp_crud_goi_chao_ban.sql)
-- ============================================================================

-- 2.1.1 sp_ThemGoiChaoBan: Thêm thành công (tự sinh mã) & trả về dòng vừa tạo
BEGIN TRANSACTION;
DECLARE @InsertedTbl TABLE (
    MaGoi VARCHAR(20), TenGoi NVARCHAR(150), MoTa NVARCHAR(500), SoBuoi INT,
    TongHocPhi DECIMAL(12,0), SoNgaySuDung INT, TrangThaiMoBan NVARCHAR(20),
    MaGiaSu VARCHAR(20), TenGiaSu NVARCHAR(200), MaNgonNgu VARCHAR(20), TenNgonNgu NVARCHAR(100)
);
INSERT INTO @InsertedTbl
EXEC dbo.sp_ThemGoiChaoBan
    @TenGoi = N'  IELTS Intensive Test  ',
    @MoTa = N'  Mô tả khóa học chuẩn bị cho kiểm thử E2E  ',
    @SoBuoi = 10,
    @TongHocPhi = 4000000,
    @SoNgaySuDung = 30,
    @TrangThaiMoBan = N'DangMo',
    @MaGiaSu = 'ND002',
    @MaNgonNgu = 'NN01';
IF NOT EXISTS (SELECT 1 FROM @InsertedTbl WHERE TenGoi = N'IELTS Intensive Test' AND MaGoi LIKE 'GOI[0-9]%')
    THROW 51190, N'FAIL [2.1-ADD-OK]: sp_ThemGoiChaoBan tự sinh mã / trim không đúng.', 1;
ROLLBACK TRANSACTION;
PRINT N'PASS [2.1-ADD-OK]: sp_ThemGoiChaoBan thêm gói thành công & tự sinh mã.';

-- 2.1.2 sp_ThemGoiChaoBan: F06 bắt mô tả rỗng & 501 ký tự trước khi cắt
BEGIN TRY
    EXEC dbo.sp_ThemGoiChaoBan N'TST_M1', N'Gói test', N'   ', 5, 1000000, 10, N'DangMo', 'ND002', 'NN01';
    THROW 51190, N'FAIL [2.1-MOTA-EMPTY]: Không chặn mô tả toàn khoảng trắng.', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 51127 THROW;
    PRINT N'PASS [2.1-MOTA-EMPTY]: Chặn mô tả toàn khoảng trắng (51127).';
END CATCH;

BEGIN TRY
    DECLARE @LongDesc NVARCHAR(MAX) = REPLICATE(N'x', 501);
    EXEC dbo.sp_ThemGoiChaoBan N'TST_M2', N'Gói test', @LongDesc, 5, 1000000, 10, N'DangMo', 'ND002', 'NN01';
    THROW 51190, N'FAIL [2.1-MOTA-501]: Không chặn mô tả 501 ký tự.', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 51128 THROW;
    PRINT N'PASS [2.1-MOTA-501]: Chặn mô tả 501 ký tự trước khi ghi (51128).';
END CATCH;

-- 2.1.3 sp_ThemGoiChaoBan: Bắt lỗi học phí <= 0, gia sư không dạy ngôn ngữ, ngày < buổi, trùng tên DangMo
BEGIN TRY
    EXEC dbo.sp_ThemGoiChaoBan N'TST_FEE', N'Gói test', N'Mô tả ok', 5, 0, 10, N'DangMo', 'ND002', 'NN01';
    THROW 51190, N'FAIL [2.1-FEE]: Không chặn học phí = 0.', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 51130 THROW;
    PRINT N'PASS [2.1-FEE]: Chặn học phí <= 0 (51130).';
END CATCH;

BEGIN TRY
    EXEC dbo.sp_ThemGoiChaoBan N'TST_LANG', N'Gói test', N'Mô tả ok', 5, 1000000, 10, N'DangMo', 'ND005', 'NN01';
    THROW 51190, N'FAIL [2.1-LANG]: Không chặn gia sư không dạy ngôn ngữ.', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 51124 THROW;
    PRINT N'PASS [2.1-LANG]: Chặn gia sư không dạy ngôn ngữ (51124).';
END CATCH;

BEGIN TRY
    EXEC dbo.sp_ThemGoiChaoBan N'TST_DAYS', N'Gói test', N'Mô tả ok', 10, 1000000, 9, N'DangMo', 'ND002', 'NN01';
    THROW 51190, N'FAIL [2.1-DAYS]: Không chặn SoNgaySuDung < SoBuoi.', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 51131 THROW;
    PRINT N'PASS [2.1-DAYS]: Chặn SoNgaySuDung < SoBuoi (51131).';
END CATCH;

BEGIN TRY
    EXEC dbo.sp_ThemGoiChaoBan N'TST_DUP', N'IELTS Speaking 1-1 Cơ bản', N'Mô tả ok', 5, 1000000, 10, N'DangMo', 'ND002', 'NN01';
    THROW 51190, N'FAIL [2.1-DUP]: Không chặn trùng tên gói DangMo cùng gia sư.', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 51133 THROW;
    PRINT N'PASS [2.1-DUP]: Chặn trùng tên gói đang mở cùng gia sư (51133).';
END CATCH;

-- 2.1.4 sp_CapNhatGoiChaoBan: Sửa gói đã mua (hợp lệ) & cấm đổi gia sư
BEGIN TRANSACTION;
EXEC dbo.sp_CapNhatGoiChaoBan 'GOI001', N'IELTS Speaking 1-1 Pro', N'Cập nhật mô tả hợp lệ', 12, 3800000, 45, N'DangMo', 'ND002', 'NN01';
IF NOT EXISTS (SELECT 1 FROM dbo.GOI_CHAO_BAN WHERE MaGoi = 'GOI001' AND TenGoi = N'IELTS Speaking 1-1 Pro' AND TongHocPhi = 3800000)
    THROW 51190, N'FAIL [2.1-UPD-OK]: sp_CapNhatGoiChaoBan không cập nhật đúng.', 1;
ROLLBACK TRANSACTION;
PRINT N'PASS [2.1-UPD-OK]: sp_CapNhatGoiChaoBan cập nhật gói thành công.';

BEGIN TRY
    EXEC dbo.sp_CapNhatGoiChaoBan 'GOI001', N'IELTS Speaking 1-1', N'Mô tả ok', 10, 3500000, 45, N'DangMo', 'ND003', 'NN01';
    THROW 51190, N'FAIL [2.1-UPD-GS]: Cho phép đổi MaGiaSu gói đã có lượt mua.', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 51105 THROW;
    PRINT N'PASS [2.1-UPD-GS]: Chặn đổi gia sư gói đã có lượt mua (51105).';
END CATCH;

-- 2.1.5 sp_XoaGoiChaoBan: Cấm xóa GOI001 (đã có người mua), cho phép xóa GOI008 (chưa có người mua)
BEGIN TRY
    EXEC dbo.sp_XoaGoiChaoBan 'GOI001';
    THROW 51190, N'FAIL [2.1-DEL-BLOCK]: Cho phép xóa gói GOI001 đã có lượt mua.', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 51137 THROW;
    PRINT N'PASS [2.1-DEL-BLOCK]: Cấm xóa gói đã có lượt mua (51137).';
END CATCH;

BEGIN TRANSACTION;
EXEC dbo.sp_XoaGoiChaoBan 'GOI008';
IF EXISTS (SELECT 1 FROM dbo.GOI_CHAO_BAN WHERE MaGoi = 'GOI008')
    THROW 51190, N'FAIL [2.1-DEL-OK]: sp_XoaGoiChaoBan không xóa được GOI008 chưa mua.', 1;
ROLLBACK TRANSACTION;
PRINT N'PASS [2.1-DEL-OK]: Xóa thành công gói chưa có lượt mua.';

-- ============================================================================
-- 3. Hồi quy F07 (Chống cắt chuỗi mã đầu vào), F08 (Chống làm tròn học phí) & Mục 8.6
-- ============================================================================

-- F07: Mã gói 20 ký tự (OK) vs 21 ký tự (bị chặn 51134 ở cả Thêm/Sửa/Xóa, không đụng dòng 20 ký tự)
BEGIN TRANSACTION;
EXEC dbo.sp_ThemGoiChaoBan 'ABCDEFGHIJKLMNOPQRST', N'Before', N'Audit F07 20 chars', 5, '1000', 10, N'DangMo', 'ND002', 'NN01';

BEGIN TRY
    EXEC dbo.sp_ThemGoiChaoBan 'ABCDEFGHIJKLMNOPQRSTX', N'Add21', N'Audit F07 21 chars', 5, '1000', 10, N'DangMo', 'ND002', 'NN01';
    THROW 51190, N'FAIL [F07-ADD-21]: Cho phép mã gói 21 ký tự.', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 51134 THROW;
END CATCH;

BEGIN TRY
    EXEC dbo.sp_CapNhatGoiChaoBan 'ABCDEFGHIJKLMNOPQRSTX', N'After', N'Audit F07 21 chars', 5, '1000', 10, N'DangMo', 'ND002', 'NN01';
    THROW 51190, N'FAIL [F07-UPD-21]: Cắt chuỗi sửa nhầm gói 20 ký tự.', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 51134 THROW;
END CATCH;

BEGIN TRY
    EXEC dbo.sp_XoaGoiChaoBan 'ABCDEFGHIJKLMNOPQRSTX';
    THROW 51190, N'FAIL [F07-DEL-21]: Cắt chuỗi xóa nhầm gói 20 ký tự.', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 51134 THROW;
END CATCH;

IF NOT EXISTS (SELECT 1 FROM dbo.GOI_CHAO_BAN WHERE MaGoi = 'ABCDEFGHIJKLMNOPQRST' AND TenGoi = N'Before')
    THROW 51190, N'FAIL [F07-PRESERVE]: Gói 20 ký tự bị biến đổi hoặc bị xóa.', 1;

-- Đúng 20 ký tự thì sửa & xóa bình thường
EXEC dbo.sp_CapNhatGoiChaoBan 'ABCDEFGHIJKLMNOPQRST', N'After20', N'Audit F07 20 chars ok', 5, '2000', 10, N'DangMo', 'ND002', 'NN01';
EXEC dbo.sp_XoaGoiChaoBan 'ABCDEFGHIJKLMNOPQRST';
IF EXISTS (SELECT 1 FROM dbo.GOI_CHAO_BAN WHERE MaGoi = 'ABCDEFGHIJKLMNOPQRST')
    THROW 51190, N'FAIL [F07-20-OK]: Không xóa được gói đúng 20 ký tự.', 1;
ROLLBACK TRANSACTION;
PRINT N'PASS [F07]: Đủ 3 SP nhận đúng 20 ký tự, chặn 21 ký tự (51134), bảo toàn gói 20 ký tự gốc.';

-- F07: Mã gia sư / ngôn ngữ vượt 20 ký tự cũng bị chặn (không bị cắt nhầm về 'ND002' / 'NN01')
BEGIN TRY
    EXEC dbo.sp_ThemGoiChaoBan 'TST_GS21', N'Gói GS21', N'Mô tả ok', 5, '1000', 10, N'DangMo', 'ND002XXXXXXXXXXXXXXXX', 'NN01';
    THROW 51190, N'FAIL [F07-GS21]: Mã gia sư 21 ký tự không bị chặn.', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 51121 THROW;
END CATCH;

BEGIN TRY
    EXEC dbo.sp_ThemGoiChaoBan 'TST_NN21', N'Gói NN21', N'Mô tả ok', 5, '1000', 10, N'DangMo', 'ND002', 'NN01XXXXXXXXXXXXXXXXX';
    THROW 51190, N'FAIL [F07-NN21]: Mã ngôn ngữ 21 ký tự không bị chặn.', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 51123 THROW;
END CATCH;
PRINT N'PASS [F07-GS/NN]: Chặn mã gia sư/ngôn ngữ vượt 20 ký tự (51121/51123).';

-- F08: Chặn số lẻ bị làm tròn (1.01, 1.001, 0.999) và giá trị ngoài biên ở cả Thêm & Sửa; nhận đúng 1 & 999999999999
BEGIN TRANSACTION;
EXEC dbo.sp_ThemGoiChaoBan 'TST_FEE_1', N'Gói biên 1đ', N'Mô tả ok', 5, 1, 10, N'DangMo', 'ND002', 'NN01';
EXEC dbo.sp_ThemGoiChaoBan 'TST_FEE_MAX', N'Gói biên 12 số', N'Mô tả ok', 5, 999999999999, 10, N'DangMo', 'ND002', 'NN01';
ROLLBACK TRANSACTION;

DECLARE @FeeBadCases TABLE (FeeRaw NVARCHAR(100));
INSERT INTO @FeeBadCases VALUES (N'1.01'), (N'1.001'), (N'0.999'), (N'0'), (N'-100'), (NULL), (N'1000000000000');

DECLARE @FeeVal NVARCHAR(100);
DECLARE curFee CURSOR LOCAL FAST_FORWARD FOR SELECT FeeRaw FROM @FeeBadCases;
OPEN curFee;
FETCH NEXT FROM curFee INTO @FeeVal;
WHILE @@FETCH_STATUS = 0
BEGIN
    BEGIN TRY
        EXEC dbo.sp_ThemGoiChaoBan 'TST_FEE_BAD', N'Gói phí lỗi', N'Mô tả ok', 5, @FeeVal, 10, N'DangMo', 'ND002', 'NN01';
        THROW 51190, N'FAIL [F08-ADD]: Không chặn học phí không hợp lệ.', 1;
    END TRY
    BEGIN CATCH
        IF ERROR_NUMBER() <> 51130 THROW;
    END CATCH;

    BEGIN TRY
        EXEC dbo.sp_CapNhatGoiChaoBan 'GOI001', N'IELTS Speaking 1-1 Cơ bản', N'Mô tả ok', 10, @FeeVal, 45, N'DangMo', 'ND002', 'NN01';
        THROW 51190, N'FAIL [F08-UPD]: Không chặn học phí không hợp lệ khi sửa.', 1;
    END TRY
    BEGIN CATCH
        IF ERROR_NUMBER() <> 51130 THROW;
    END CATCH;

    FETCH NEXT FROM curFee INTO @FeeVal;
END
CLOSE curFee;
DEALLOCATE curFee;

IF (SELECT TongHocPhi FROM dbo.GOI_CHAO_BAN WHERE MaGoi = 'GOI001') <> 3500000
    THROW 51190, N'FAIL [F08-PRESERVE]: Học phí GOI001 bị biến đổi sau lỗi UPDATE.', 1;
PRINT N'PASS [F08]: Chặn 1.01 / 1.001 / 0.999 / 0 / -100 / NULL / 1000000000000 ở cả Thêm & Sửa (51130), nhận 1 & 999999999999.';

-- F07-NONASCII: Mã chứa ký tự ngoài ASCII (vd QA_é = N'QA_' + NCHAR(233)) bị chặn ở cả 3 SP (51134)
DECLARE @NonAsciiCode NVARCHAR(20) = N'QA_' + NCHAR(233);
BEGIN TRY
    EXEC dbo.sp_ThemGoiChaoBan @NonAsciiCode, N'QA code', N'QA non-ascii', 5, '1000', 10, N'DangMo', 'ND002', 'NN01';
    THROW 51190, N'FAIL [F07-NONASCII-ADD]: Cho phép mã ngoài ASCII QA_é.', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 51134 THROW;
END CATCH;

BEGIN TRY
    EXEC dbo.sp_CapNhatGoiChaoBan @NonAsciiCode, N'QA code', N'QA non-ascii', 5, '1000', 10, N'DangMo', 'ND002', 'NN01';
    THROW 51190, N'FAIL [F07-NONASCII-UPD]: Cho phép mã ngoài ASCII khi sửa.', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 51134 THROW;
END CATCH;

BEGIN TRY
    EXEC dbo.sp_XoaGoiChaoBan @NonAsciiCode;
    THROW 51190, N'FAIL [F07-NONASCII-DEL]: Cho phép mã ngoài ASCII khi xóa.', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 51134 THROW;
END CATCH;
IF EXISTS (SELECT 1 FROM dbo.GOI_CHAO_BAN WHERE MaGoi = N'QA_é')
    THROW 51190, N'FAIL [F07-NONASCII-ROW]: Xuất hiện dòng QA_é trong GOI_CHAO_BAN.', 1;
PRINT N'PASS [F07-NONASCII]: Chặn mã ngoài ASCII QA_é ở cả Thêm, Sửa, Xóa (51134).';

-- F08-LONG-ZERO: Chuỗi > 100 ký tự (99 số 0 + 1.001) bị chặn 51130 ở cả Thêm & Sửa, không cắt mất .001
DECLARE @LongFeeZeroBad NVARCHAR(MAX) = REPLICATE(N'0', 99) + N'1.001';
BEGIN TRY
    EXEC dbo.sp_ThemGoiChaoBan N'QA_FEE_LONG', N'QA fee', N'QA', 5, @LongFeeZeroBad, 10, N'DangMo', 'ND002', 'NN01';
    THROW 51190, N'FAIL [F08-LONG-ADD]: Chuỗi 99 số 0 + 1.001 vẫn lưu được.', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 51130 THROW;
END CATCH;

BEGIN TRY
    EXEC dbo.sp_CapNhatGoiChaoBan 'GOI001', N'IELTS Speaking 1-1 Cơ bản', N'Mô tả ok', 10, @LongFeeZeroBad, 45, N'DangMo', 'ND002', 'NN01';
    THROW 51190, N'FAIL [F08-LONG-UPD]: Chuỗi 99 số 0 + 1.001 vẫn sửa được GOI001.', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 51130 THROW;
END CATCH;
IF (SELECT TongHocPhi FROM dbo.GOI_CHAO_BAN WHERE MaGoi = 'GOI001') <> 3500000
    THROW 51190, N'FAIL [F08-LONG-PRESERVE]: Học phí GOI001 thay đổi sau khi sửa lỗi.', 1;
PRINT N'PASS [F08-LONG-ZERO]: Chặn chuỗi 104 ký tự (99 số 0 + 1.001) ở cả Thêm & Sửa (51130).';

-- Mục 8.6: Filtered Unique Index UQ_GoiChaoBan_GiaSu_TenGoi_DangMo chặn trùng tên DangMo nhưng cho NgungBan trùng tên
BEGIN TRY
    BEGIN TRANSACTION;
    INSERT INTO dbo.GOI_CHAO_BAN
    VALUES ('TST_UQ_DANGMO', N'IELTS Speaking 1-1 Cơ bản', N'Mô tả hợp lệ', 5, 1500000, 15, N'DangMo', 'ND002', 'NN01');
    ROLLBACK TRANSACTION;
    THROW 51190, N'FAIL [8.6-UQ]: Cho phép INSERT 2 gói DangMo trùng tên của cùng gia sư.', 1;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    IF ERROR_NUMBER() NOT IN (2601, 2627) THROW;
    PRINT N'PASS [8.6-UQ-BLOCK]: Filtered unique index chặn 2 gói DangMo trùng tên cùng gia sư.';
END CATCH;

BEGIN TRANSACTION;
INSERT INTO dbo.GOI_CHAO_BAN
VALUES ('TST_UQ_NGUNGBAN', N'IELTS Speaking 1-1 Cơ bản', N'Gói đã ngừng bán được trùng tên', 5, 1500000, 15, N'NgungBan', 'ND002', 'NN01');
ROLLBACK TRANSACTION;
PRINT N'PASS [8.6-UQ-OK]: Cho phép gói NgungBan trùng tên với gói DangMo.';

PRINT N'=== TOAN BO CA KIEM THU GOI VA THANH TOAN DA PASS 100% ===';
GO
