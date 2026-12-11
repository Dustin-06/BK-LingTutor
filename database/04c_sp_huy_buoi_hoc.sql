-- Hủy buổi đã đặt. MaNguoiHuy phải lấy từ phiên đăng nhập ở backend.
-- Không nhận thời điểm/trạng thái do client cung cấp. Principal ứng dụng chỉ
-- được EXECUTE thủ tục, không được INSERT/UPDATE/DELETE trực tiếp BUOI_HOC.
-- Người tham gia bị khóa vẫn có thể hủy buổi cũ, không phát sinh giữ chỗ mới.
-- LyDo có thể bỏ trống khi học viên hủy; gia sư hủy phải có lý do theo RB07.
-- SP/IF/TRY/CATCH/THROW theo 4B PDF 4-6, 16-17, 38, 42-46.
-- Hint khóa, XACT_ABORT/XACT_STATE và UTC là bổ sung triển khai SQL Server.
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO
CREATE OR ALTER PROCEDURE dbo.sp_HuyBuoiHoc
    @MaBuoiHoc VARCHAR(20), @MaNguoiHuy VARCHAR(20), @LyDo NVARCHAR(1000)=NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    BEGIN TRY
        BEGIN TRANSACTION;
        -- Khóa cả hai người trước buổi, cùng hướng với trigger kiểm lịch.
        DECLARE @SoDongKhoa INT;
        SELECT @SoDongKhoa=COUNT(*) FROM dbo.NGUOI_DUNG u WITH (UPDLOCK,HOLDLOCK)
        WHERE u.MaNguoiDung IN (
            SELECT MaHocVien FROM dbo.BUOI_HOC WHERE MaBuoiHoc=@MaBuoiHoc
            UNION
            SELECT k.MaGiaSu FROM dbo.BUOI_HOC b JOIN dbo.KHUNG_GIO_RANH k
              ON k.MaKhungGio=b.MaKhungGio WHERE b.MaBuoiHoc=@MaBuoiHoc);

        DECLARE @MaHocVien VARCHAR(20), @MaGiaSu VARCHAR(20),
            @BatDau DATETIME2(0), @TrangThai NVARCHAR(20);
        SELECT @MaHocVien=b.MaHocVien, @MaGiaSu=k.MaGiaSu,
            @BatDau=k.ThoiDiemBatDau, @TrangThai=b.TrangThaiBuoiHoc
        FROM dbo.BUOI_HOC b WITH (UPDLOCK,HOLDLOCK)
        JOIN dbo.KHUNG_GIO_RANH k ON k.MaKhungGio=b.MaKhungGio
        WHERE b.MaBuoiHoc=@MaBuoiHoc;
        IF @MaHocVien IS NULL
            THROW 51030, N'Không tìm thấy buổi học cần hủy.', 1;
        IF @MaNguoiHuy IS NULL OR @MaNguoiHuy NOT IN (@MaHocVien,@MaGiaSu)
            THROW 51031, N'Chỉ học viên hoặc gia sư của buổi được hủy lịch.', 1;
        IF @TrangThai NOT IN (N'DaDat',N'YeuCauDoiLich')
            THROW 51032, N'Chỉ hủy buổi đã đặt hoặc đang chờ đổi lịch, không xử lý lại kết quả.', 1;

        -- Lấy giờ sau khi đã giữ khóa, độ chính xác giây giống cột thời điểm B12.
        DECLARE @LucHuy DATETIME2(0)=SYSUTCDATETIME();
        IF @LucHuy>=@BatDau
            THROW 51033, N'Buổi đã bắt đầu, cần ghi nhận tham gia hoặc vắng mặt.', 1;
        IF @MaNguoiHuy=@MaGiaSu
            SET @TrangThai=N'DaHuyGS';
        ELSE IF @LucHuy<=DATEADD(HOUR,-24,@BatDau)
            SET @TrangThai=N'DaHuyHV';
        ELSE
            SET @TrangThai=N'DaHuyHVMuon';

        UPDATE dbo.BUOI_HOC SET TrangThaiBuoiHoc=@TrangThai,
            ThoiDiemYeuCau=@LucHuy, LyDoDoiHuy=@LyDo,
            MaKhungGioDeNghi=NULL, MaNguoiYeuCauDoi=NULL
        WHERE MaBuoiHoc=@MaBuoiHoc;
        -- Trigger hiện có ghi tiêu hao hoặc cộng hạn, không tính lặp ở thủ tục.
        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF XACT_STATE()<>0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END;
GO
