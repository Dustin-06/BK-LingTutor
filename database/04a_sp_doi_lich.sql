-- Hai SP hỗ trợ RB08, không thay phần ba SP CRUD gói chào bán của Tuấn.
-- MaNguoiYeuCau/MaNguoiDuyet phải do tầng đăng nhập cung cấp; tham số SQL
-- tự nó không phải bằng chứng xác thực người dùng. Không cấp UPDATE trực tiếp
-- BUOI_HOC cho tài khoản người dùng cuối nếu đưa luồng này lên ứng dụng.
-- SP/TRY/CATCH/THROW có trong 4B PDF 16-17, 38, 42-46.
-- Hint khóa, XACT_ABORT/XACT_STATE và UTC là bổ sung triển khai SQL Server.
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO
CREATE OR ALTER PROCEDURE dbo.sp_TaoYeuCauDoiLich
    @MaBuoiHoc VARCHAR(20), @MaNguoiYeuCau VARCHAR(20),
    @MaKhungGioMoi VARCHAR(20), @LyDo NVARCHAR(1000) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    BEGIN TRY
        BEGIN TRANSACTION;
        IF NOT EXISTS(SELECT 1 FROM dbo.NGUOI_DUNG WITH (UPDLOCK,HOLDLOCK)
            WHERE MaNguoiDung=@MaNguoiYeuCau AND TrangThaiTaiKhoan=N'DangHoatDong')
            THROW 51025, N'RB17: Người yêu cầu phải có tài khoản đang hoạt động.', 1;
        IF NOT EXISTS (SELECT 1 FROM dbo.BUOI_HOC b WITH (UPDLOCK, HOLDLOCK)
            JOIN dbo.KHUNG_GIO_RANH k ON k.MaKhungGio = b.MaKhungGio
            WHERE b.MaBuoiHoc = @MaBuoiHoc AND b.TrangThaiBuoiHoc = N'DaDat'
              AND @MaNguoiYeuCau IN (b.MaHocVien, k.MaGiaSu)
              AND k.ThoiDiemBatDau > SYSUTCDATETIME())
            THROW 51020, N'Không có buổi đã đặt hợp lệ hoặc người gửi không tham gia buổi.', 1;
        IF NOT EXISTS (SELECT 1 FROM dbo.KHUNG_GIO_RANH
            WHERE MaKhungGio = @MaKhungGioMoi AND ThoiDiemBatDau > SYSUTCDATETIME())
            THROW 51021, N'Khung mới không tồn tại hoặc đã bắt đầu.', 1;
        UPDATE dbo.BUOI_HOC SET TrangThaiBuoiHoc = N'YeuCauDoiLich',
            MaKhungGioDeNghi = @MaKhungGioMoi, MaNguoiYeuCauDoi = @MaNguoiYeuCau,
            ThoiDiemYeuCau = SYSUTCDATETIME(), LyDoDoiHuy = @LyDo
        WHERE MaBuoiHoc = @MaBuoiHoc;
        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END;
GO

CREATE OR ALTER PROCEDURE dbo.sp_DuyetYeuCauDoiLich
    @MaBuoiHoc VARCHAR(20), @MaNguoiDuyet VARCHAR(20), @ChapNhan BIT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    IF @ChapNhan IS NULL THROW 51022, N'Phải chỉ rõ chấp nhận hoặc từ chối.', 1;
    BEGIN TRY
        BEGIN TRANSACTION;
        IF NOT EXISTS(SELECT 1 FROM dbo.NGUOI_DUNG WITH (UPDLOCK,HOLDLOCK)
            WHERE MaNguoiDung=@MaNguoiDuyet AND TrangThaiTaiKhoan=N'DangHoatDong')
            THROW 51025, N'RB17: Người duyệt phải có tài khoản đang hoạt động.', 1;
        IF NOT EXISTS (SELECT 1 FROM dbo.BUOI_HOC b WITH (UPDLOCK, HOLDLOCK)
            JOIN dbo.KHUNG_GIO_RANH k ON k.MaKhungGio = b.MaKhungGio
            WHERE b.MaBuoiHoc = @MaBuoiHoc AND b.TrangThaiBuoiHoc = N'YeuCauDoiLich'
              AND @MaNguoiDuyet IN (b.MaHocVien, k.MaGiaSu)
              AND @MaNguoiDuyet <> b.MaNguoiYeuCauDoi)
            THROW 51023, N'Chỉ bên còn lại được duyệt yêu cầu đang chờ.', 1;

        IF @ChapNhan = 1 AND EXISTS (SELECT 1 FROM dbo.BUOI_HOC b
            JOIN dbo.KHUNG_GIO_RANH k ON k.MaKhungGio = b.MaKhungGio
            JOIN dbo.KHUNG_GIO_RANH n ON n.MaKhungGio = b.MaKhungGioDeNghi
            WHERE b.MaBuoiHoc = @MaBuoiHoc
              AND (k.ThoiDiemBatDau <= SYSUTCDATETIME() OR n.ThoiDiemBatDau <= SYSUTCDATETIME()))
            THROW 51024, N'Lịch cũ hoặc lịch mới đã bắt đầu, không thể đổi.', 1;

        -- Trigger kiểm tra lại trùng lịch, hạn và số lượt ở chính lần UPDATE này.
        -- Nếu thất bại, cả giao dịch rollback: vẫn giữ nguyên lịch cũ và đề nghị.
        IF @ChapNhan = 1
            UPDATE dbo.BUOI_HOC SET MaKhungGio = MaKhungGioDeNghi,
                TrangThaiBuoiHoc = N'DaDat', MaKhungGioDeNghi = NULL,
                MaNguoiYeuCauDoi = NULL, ThoiDiemYeuCau = NULL
            WHERE MaBuoiHoc = @MaBuoiHoc;
        ELSE
            UPDATE dbo.BUOI_HOC SET TrangThaiBuoiHoc = N'DaDat',
                MaKhungGioDeNghi = NULL, MaNguoiYeuCauDoi = NULL, ThoiDiemYeuCau = NULL
            WHERE MaBuoiHoc = @MaBuoiHoc;
        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END;
GO
