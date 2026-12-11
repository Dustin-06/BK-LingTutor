/* Các thao tác ghi của cổng học viên/gia sư. Các trigger và FK vẫn kiểm quy tắc liên bảng. */
CREATE OR ALTER PROCEDURE dbo.sp_TaoGoiChoThanhToan
    @MaGoiDaMua VARCHAR(20),
    @MaHocVien VARCHAR(20),
    @MaGoi VARCHAR(20)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Inserted TABLE (MaGoiDaMua VARCHAR(20));
    INSERT INTO dbo.GOI_DA_MUA
        (MaGoiDaMua, TenGoiDaChot, GiaDaChot, SoBuoiDaMua, SoNgaySuDungDaChot,
         TrangThaiThanhToan, MaHocVien, MaGoi)
    OUTPUT inserted.MaGoiDaMua INTO @Inserted
    SELECT @MaGoiDaMua, g.TenGoi, g.TongHocPhi, g.SoBuoi, g.SoNgaySuDung,
           N'ChoThanhToan', @MaHocVien, g.MaGoi
    FROM dbo.GOI_CHAO_BAN AS g WITH (HOLDLOCK)
    WHERE g.MaGoi = @MaGoi
      AND g.TrangThaiMoBan = N'DangMo'
      AND g.SoNgaySuDung <= DATEDIFF(DAY, CONVERT(date, SYSUTCDATETIME()), CONVERT(date, '99991231', 112));

    IF NOT EXISTS (SELECT 1 FROM @Inserted)
        THROW 51270, N'Gói không còn mở bán hoặc hạn sử dụng không hợp lệ.', 1;

    SELECT MaGoiDaMua FROM @Inserted;
END;
GO

CREATE OR ALTER PROCEDURE dbo.sp_DatBuoiHocTuPortal
    @MaBuoiHoc VARCHAR(20),
    @MaHocVien VARCHAR(20),
    @MaGiaSu VARCHAR(20),
    @MaKhungGio VARCHAR(20),
    @MaGoiDaMua VARCHAR(20) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Inserted TABLE (MaBuoiHoc VARCHAR(20));
    INSERT INTO dbo.BUOI_HOC
        (MaBuoiHoc, MaHocVien, MaKhungGio, LoaiBuoiHoc, TrangThaiBuoiHoc, MaGoiDaMua, URLPhongHoc)
    OUTPUT inserted.MaBuoiHoc INTO @Inserted
    SELECT @MaBuoiHoc, @MaHocVien, k.MaKhungGio,
           CASE WHEN @MaGoiDaMua IS NULL THEN N'HocThu' ELSE N'HocChinhThuc' END,
           N'DaDat', @MaGoiDaMua, N'/schedule#' + @MaBuoiHoc
    FROM dbo.KHUNG_GIO_RANH AS k
    WHERE k.MaKhungGio = @MaKhungGio
      AND k.MaGiaSu = @MaGiaSu;

    IF NOT EXISTS (SELECT 1 FROM @Inserted)
        THROW 51271, N'Khung giờ không thuộc gia sư này hoặc không còn tồn tại.', 1;

    SELECT MaBuoiHoc FROM @Inserted;
END;
GO

CREATE OR ALTER PROCEDURE dbo.sp_CongBoKhungGio
    @MaKhungGio VARCHAR(20),
    @MaGiaSu VARCHAR(20),
    @ThoiDiemBatDau DATETIME2(0)
AS
BEGIN
    SET NOCOUNT ON;

    IF @ThoiDiemBatDau IS NULL OR @ThoiDiemBatDau <= SYSUTCDATETIME()
        THROW 51272, N'Khung giờ phải bắt đầu trong tương lai.', 1;
    IF @ThoiDiemBatDau > DATETIME2FROMPARTS(9999, 12, 31, 23, 9, 59, 0, 0)
        THROW 51272, N'Giờ kết thúc vượt giới hạn của hệ thống.', 1;

    INSERT INTO dbo.KHUNG_GIO_RANH (MaKhungGio, MaGiaSu, ThoiDiemBatDau)
    VALUES (@MaKhungGio, @MaGiaSu, @ThoiDiemBatDau);

    SELECT @MaKhungGio AS MaKhungGio;
END;
GO

CREATE OR ALTER PROCEDURE dbo.sp_GuiDanhGiaBuoiHoc
    @MaDanhGia VARCHAR(20),
    @MaNguoiViet VARCHAR(20),
    @MaBuoiHoc VARCHAR(20),
    @DiemDanhGia TINYINT,
    @NhanXetTraiNghiem NVARCHAR(1000) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    INSERT INTO dbo.DANH_GIA (MaDanhGia, MaNguoiViet, MaBuoiHoc, DiemDanhGia, NhanXetTraiNghiem)
    VALUES (@MaDanhGia, @MaNguoiViet, @MaBuoiHoc, @DiemDanhGia, @NhanXetTraiNghiem);

    SELECT @MaDanhGia AS MaDanhGia;
END;
GO
