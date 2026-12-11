-- Khang. Cài SAU seed lịch sử và TRƯỚC khi ứng dụng được phép ghi.
-- Cài lỗi phải dừng bootstrap. Không có cờ bỏ qua dành cho người dùng ứng dụng.
-- Trigger/DATEADD/THROW: 4B PDF 27-30, 38. Hint khóa và UTC là bổ sung SQL Server.
CREATE OR ALTER TRIGGER dbo.trg_KhungGioRanh_KiemTraTruocHaiGio
ON dbo.KHUNG_GIO_RANH
AFTER INSERT, UPDATE
AS
BEGIN
    IF NOT EXISTS (SELECT 1 FROM inserted) RETURN;
    SET NOCOUNT ON;
    -- RB17 cùng pha vận hành sau seed: tài khoản cũ bị khóa vẫn giữ lịch sử,
    -- nhưng không được công bố mới, đổi giờ hoặc chuyển chủ khung.
    IF EXISTS(SELECT 1 FROM inserted i
        LEFT JOIN deleted d ON d.MaKhungGio = i.MaKhungGio
        JOIN dbo.NGUOI_DUNG u WITH (UPDLOCK, HOLDLOCK) ON u.MaNguoiDung = i.MaGiaSu
        WHERE u.TrangThaiTaiKhoan <> N'DangHoatDong'
          AND (d.MaKhungGio IS NULL OR i.ThoiDiemBatDau <> d.ThoiDiemBatDau
               OR i.MaGiaSu <> d.MaGiaSu))
        THROW 51019, N'RB17: Gia sư không hoạt động, không được công bố hoặc đổi khung giờ.', 1;
    DECLARE @LucCongBo datetime2(7) = SYSUTCDATETIME();
    IF EXISTS (SELECT 1 FROM inserted i
        LEFT JOIN deleted d ON d.MaKhungGio = i.MaKhungGio
        WHERE (d.MaKhungGio IS NULL OR i.ThoiDiemBatDau <> d.ThoiDiemBatDau
               OR i.MaGiaSu <> d.MaGiaSu)
          AND i.ThoiDiemBatDau < DATEADD(HOUR, 2, @LucCongBo))
        THROW 51018, N'RB03: Khung mới hoặc khung được đổi phải bắt đầu sau ít nhất 2 giờ.', 1;
END;
GO

-- Cài cùng pha sau seed: không biến một khung lịch sử thành lượt đặt mới.
-- Không chặn sửa ghi chú, xác nhận kết quả hoặc từ chối đề nghị của buổi cũ.
CREATE OR ALTER TRIGGER dbo.trg_BuoiHoc_KiemTraDatMoiTrongTuongLai
ON dbo.BUOI_HOC
AFTER INSERT, UPDATE
AS
BEGIN
    IF NOT EXISTS (SELECT 1 FROM inserted) RETURN;
    SET NOCOUNT ON;
    IF EXISTS (SELECT 1 FROM inserted i
        LEFT JOIN deleted d ON d.MaBuoiHoc=i.MaBuoiHoc
        JOIN dbo.KHUNG_GIO_RANH k ON k.MaKhungGio=i.MaKhungGio
        WHERE i.TrangThaiBuoiHoc IN (N'DaDat',N'DangDienRa',N'ChoXacNhan',N'YeuCauDoiLich')
          AND (d.MaBuoiHoc IS NULL OR i.MaKhungGio<>d.MaKhungGio)
          AND k.ThoiDiemBatDau<=SYSUTCDATETIME())
        THROW 51026, N'Không đặt mới hoặc chuyển lịch vào khung đã bắt đầu.', 1;

    -- Default DATETIME2(0) làm tròn tới giây, so cùng độ chính xác.
    IF EXISTS (SELECT 1 FROM inserted i LEFT JOIN deleted d ON d.MaBuoiHoc=i.MaBuoiHoc
        WHERE d.MaBuoiHoc IS NULL AND i.ThoiDiemDat>CONVERT(datetime2(0),SYSUTCDATETIME()))
        THROW 51036, N'Thời điểm đặt mới không được nằm trong tương lai.', 1;

    -- Chỉ kiểm khi ghi nhận trạng thái/lịch mới. Giữ snapshot lịch sử khi chỉ sửa ghi chú.
    IF EXISTS (SELECT 1 FROM inserted i LEFT JOIN deleted d ON d.MaBuoiHoc=i.MaBuoiHoc
        JOIN dbo.KHUNG_GIO_RANH k ON k.MaKhungGio=i.MaKhungGio
        WHERE i.TrangThaiBuoiHoc=N'DangDienRa'
          AND (d.MaBuoiHoc IS NULL OR d.TrangThaiBuoiHoc<>i.TrangThaiBuoiHoc OR d.MaKhungGio<>i.MaKhungGio)
          AND (SYSUTCDATETIME()<k.ThoiDiemBatDau OR SYSUTCDATETIME()>=DATEADD(MINUTE,50,k.ThoiDiemBatDau)))
        THROW 51028, N'Chỉ ghi nhận đang diễn ra từ giờ bắt đầu đến trước giờ kết thúc.', 1;

    IF EXISTS (SELECT 1 FROM inserted i LEFT JOIN deleted d ON d.MaBuoiHoc=i.MaBuoiHoc
        JOIN dbo.KHUNG_GIO_RANH k ON k.MaKhungGio=i.MaKhungGio
        WHERE i.TrangThaiBuoiHoc=N'ChoXacNhan'
          AND (d.MaBuoiHoc IS NULL OR d.TrangThaiBuoiHoc<>i.TrangThaiBuoiHoc OR d.MaKhungGio<>i.MaKhungGio)
          AND SYSUTCDATETIME()<DATEADD(MINUTE,50,k.ThoiDiemBatDau))
        THROW 51029, N'Chỉ chuyển sang chờ xác nhận khi thời gian dự kiến kết thúc.', 1;
END;
GO
