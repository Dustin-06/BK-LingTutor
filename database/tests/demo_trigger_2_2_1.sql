-- BTL2 Nhóm 8 | Phần 2.2.1 | Khang
-- Mở trên SSMS, chọn BK_LingTutor_Demo của bản tích hợp đang kiểm.
-- Chạy từng khối đến trước GO hoặc chạy cả file. Mỗi khối tự rollback.
-- Mở database/04_trg_lich_hoc.sql để xem trg_BuoiHoc_KiemTraNghiepVu.
-- Dùng kết nối có quyền INSERT/UPDATE trên DB demo.

SET NOCOUNT ON;
IF @@TRANCOUNT <> 0 THROW 51990, N'Hãy mở tab SSMS riêng cho demo.', 1;

-- RB01 | ND002 là học viên và gia sư. Đặt vào chính khung của mình: 51001.
BEGIN TRY
    BEGIN TRAN;
    INSERT dbo.KHUNG_GIO_RANH (MaKhungGio, ThoiDiemBatDau, MaGiaSu)
    VALUES ('DEMO_RB01_TU_DAT', DATEADD(DAY, 3, SYSUTCDATETIME()), 'ND002');

    INSERT dbo.BUOI_HOC (MaBuoiHoc, LoaiBuoiHoc, TrangThaiBuoiHoc, MaHocVien, MaKhungGio, URLPhongHoc)
    VALUES ('DEMO_RB01_TU_DAT', N'HocThu', N'DaDat', 'ND002', 'DEMO_RB01_TU_DAT', N'https://example.invalid/room/demo');

    THROW 51990, N'RB01: đáng lẽ phải chặn học với chính mình.', 1;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    IF ERROR_NUMBER() <> 51001 THROW;
    SELECT N'RB01 - Bị chặn đúng' AS KetQua, ERROR_NUMBER() AS MaLoi, ERROR_MESSAGE() AS ThongBao;
END CATCH;
GO

-- RB02 | ND001 học từ 19:00 đến 19:50, rồi dạy từ 19:50: được phép.
-- Chạy lại với buổi dạy bắt đầu 19:30: 51002 do một người có hai lịch giao nhau.
SET NOCOUNT ON;
IF @@TRANCOUNT <> 0 THROW 51990, N'Hãy mở tab SSMS riêng cho demo.', 1;
DECLARE @Gio19VietNamUtc datetime2(0) =
    DATEADD(HOUR, 12, CONVERT(datetime2(0), DATEADD(DAY, 3, CONVERT(date, SYSUTCDATETIME()))));
DECLARE @PhutBatDauDay int = 50;

WHILE @PhutBatDauDay >= 30
BEGIN
    BEGIN TRY
        BEGIN TRAN;
        INSERT dbo.KHUNG_GIO_RANH (MaKhungGio, ThoiDiemBatDau, MaGiaSu)
        VALUES ('DEMO_RB02_BUOI_HOC', @Gio19VietNamUtc, 'ND002'),
               ('DEMO_RB02_BUOI_DAY', DATEADD(MINUTE, @PhutBatDauDay, @Gio19VietNamUtc), 'ND001');

        INSERT dbo.BUOI_HOC (MaBuoiHoc, LoaiBuoiHoc, TrangThaiBuoiHoc, MaHocVien, MaKhungGio, URLPhongHoc)
        VALUES ('DEMO_RB02_BUOI_HOC', N'HocThu', N'DaDat', 'ND001', 'DEMO_RB02_BUOI_HOC', N'https://example.invalid/room/demo');

        INSERT dbo.BUOI_HOC (MaBuoiHoc, LoaiBuoiHoc, TrangThaiBuoiHoc, MaHocVien, MaKhungGio, URLPhongHoc)
        VALUES ('DEMO_RB02_BUOI_DAY', N'HocThu', N'DaDat', 'ND006', 'DEMO_RB02_BUOI_DAY', N'https://example.invalid/room/demo');

        IF @PhutBatDauDay = 30 THROW 51990, N'RB02: đáng lẽ phải chặn buổi dạy giao giờ.', 1;
        SELECT N'RB02 - Tiếp giáp được phép' AS KetQua, b.MaBuoiHoc, b.MaHocVien, k.MaGiaSu,
               CONVERT(char(5), DATEADD(HOUR, 7, k.ThoiDiemBatDau), 108) AS BatDauVietNam,
               CONVERT(char(5), DATEADD(HOUR, 7, DATEADD(MINUTE, 50, k.ThoiDiemBatDau)), 108) AS KetThucVietNam
        FROM dbo.BUOI_HOC b JOIN dbo.KHUNG_GIO_RANH k ON k.MaKhungGio = b.MaKhungGio
        WHERE b.MaBuoiHoc IN ('DEMO_RB02_BUOI_HOC', 'DEMO_RB02_BUOI_DAY')
        ORDER BY k.ThoiDiemBatDau;
        ROLLBACK;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK;
        IF @PhutBatDauDay <> 30 OR ERROR_NUMBER() <> 51002 THROW;
        SELECT N'RB02 - Bị chặn đúng' AS KetQua, N'19:30' AS BatDauDayVietNam,
               ERROR_NUMBER() AS MaLoi, ERROR_MESSAGE() AS ThongBao;
    END CATCH;
    SET @PhutBatDauDay -= 20;
END;
GO

-- RB04 | GDM008 của ND001, đúng gia sư ND003 nhưng đang chờ thanh toán: 51005.
SET NOCOUNT ON;
IF @@TRANCOUNT <> 0 THROW 51990, N'Hãy mở tab SSMS riêng cho demo.', 1;
IF NOT EXISTS (
    SELECT 1
    FROM dbo.GOI_DA_MUA g JOIN dbo.GOI_CHAO_BAN c ON c.MaGoi = g.MaGoi
    WHERE g.MaGoiDaMua = 'GDM008' AND g.MaHocVien = 'ND001'
      AND c.MaGiaSu = 'ND003' AND g.TrangThaiThanhToan = N'ChoThanhToan'
)
    THROW 51990, N'RB04 cần GDM008 còn chờ thanh toán. Hãy dùng DB demo mới cài.', 1;

SELECT MaGoiDaMua, MaHocVien, TrangThaiThanhToan, SoBuoiDaTieuHao
FROM dbo.GOI_DA_MUA WHERE MaGoiDaMua = 'GDM008';

BEGIN TRY
    BEGIN TRAN;
    INSERT dbo.KHUNG_GIO_RANH (MaKhungGio, ThoiDiemBatDau, MaGiaSu)
    VALUES ('DEMO_RB04_DAT_GOI', DATEADD(DAY, 3, SYSUTCDATETIME()), 'ND003');

    INSERT dbo.BUOI_HOC (MaBuoiHoc, LoaiBuoiHoc, TrangThaiBuoiHoc, MaHocVien, MaKhungGio, MaGoiDaMua, URLPhongHoc)
    VALUES ('DEMO_RB04_DAT_GOI', N'HocChinhThuc', N'DaDat', 'ND001', 'DEMO_RB04_DAT_GOI', 'GDM008', N'https://example.invalid/room/demo');

    THROW 51990, N'RB04: đáng lẽ phải chặn gói chưa thanh toán.', 1;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    IF ERROR_NUMBER() <> 51005 THROW;
    SELECT N'RB04 - Bị chặn đúng' AS KetQua, ERROR_NUMBER() AS MaLoi, ERROR_MESSAGE() AS ThongBao,
           (SELECT COUNT(*) FROM dbo.BUOI_HOC WHERE MaBuoiHoc = 'DEMO_RB04_DAT_GOI') AS BuoiDuocTao;
END CATCH;
GO

-- RB08 | Đề nghị với đúng gia sư chỉ lưu khung đề nghị, vẫn giữ lịch hiện tại.
-- Đổi đề nghị sang khung của gia sư khác: 51008.
SET NOCOUNT ON;
IF @@TRANCOUNT <> 0 THROW 51990, N'Hãy mở tab SSMS riêng cho demo.', 1;
DECLARE @BatDau datetime2(0) = DATEADD(DAY, 3, SYSUTCDATETIME());

BEGIN TRY
    BEGIN TRAN;
    INSERT dbo.KHUNG_GIO_RANH (MaKhungGio, ThoiDiemBatDau, MaGiaSu)
    VALUES ('DEMO_RB08_LICH_CU', @BatDau, 'ND002'),
           ('DEMO_RB08_LICH_MOI', DATEADD(HOUR, 1, @BatDau), 'ND002'),
           ('DEMO_RB08_KHAC_GS', DATEADD(HOUR, 1, @BatDau), 'ND003');

    INSERT dbo.BUOI_HOC (MaBuoiHoc, LoaiBuoiHoc, TrangThaiBuoiHoc, MaHocVien, MaKhungGio, URLPhongHoc)
    VALUES ('DEMO_RB08_DOI_LICH', N'HocThu', N'DaDat', 'ND001', 'DEMO_RB08_LICH_CU', N'https://example.invalid/room/demo');

    SELECT N'RB08 - Trước khi đề nghị' AS Buoc, MaBuoiHoc, TrangThaiBuoiHoc, MaKhungGio, MaKhungGioDeNghi
    FROM dbo.BUOI_HOC WHERE MaBuoiHoc = 'DEMO_RB08_DOI_LICH';

    UPDATE dbo.BUOI_HOC
    SET TrangThaiBuoiHoc = N'YeuCauDoiLich', MaKhungGioDeNghi = 'DEMO_RB08_LICH_MOI',
        MaNguoiYeuCauDoi = 'ND001', ThoiDiemYeuCau = SYSUTCDATETIME()
    WHERE MaBuoiHoc = 'DEMO_RB08_DOI_LICH';

    IF NOT EXISTS (
        SELECT 1 FROM dbo.BUOI_HOC WHERE MaBuoiHoc = 'DEMO_RB08_DOI_LICH'
          AND TrangThaiBuoiHoc = N'YeuCauDoiLich'
          AND MaKhungGio = 'DEMO_RB08_LICH_CU' AND MaKhungGioDeNghi = 'DEMO_RB08_LICH_MOI'
    )
        THROW 51990, N'RB08: đề nghị hợp lệ phải giữ khung hiện tại.', 1;

    SELECT N'RB08 - Đang chờ duyệt' AS Buoc, MaBuoiHoc, TrangThaiBuoiHoc, MaKhungGio, MaKhungGioDeNghi
    FROM dbo.BUOI_HOC WHERE MaBuoiHoc = 'DEMO_RB08_DOI_LICH';

    UPDATE dbo.BUOI_HOC SET MaKhungGioDeNghi = 'DEMO_RB08_KHAC_GS' WHERE MaBuoiHoc = 'DEMO_RB08_DOI_LICH';
    THROW 51990, N'RB08: đáng lẽ phải chặn đề nghị với gia sư khác.', 1;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    IF ERROR_NUMBER() <> 51008 THROW;
    SELECT N'RB08 - Bị chặn đúng' AS KetQua, ERROR_NUMBER() AS MaLoi, ERROR_MESSAGE() AS ThongBao;
END CATCH;

-- Kết quả cuối file phải đều bằng 0. Có thể chạy lại toàn bộ trong cùng DB.
SELECT (SELECT COUNT(*) FROM dbo.BUOI_HOC WHERE MaBuoiHoc LIKE 'DEMO[_]RB%') AS BuoiDemoConLai,
       (SELECT COUNT(*) FROM dbo.KHUNG_GIO_RANH WHERE MaKhungGio LIKE 'DEMO[_]RB%') AS KhungDemoConLai,
       @@TRANCOUNT AS TransactionConMo;
GO
