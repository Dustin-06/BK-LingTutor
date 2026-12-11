-- Ca F11 và F14 dành cho Vinh, chạy sau 01, 04, 05 và 02 trên DB test.
SET NOCOUNT ON;

IF (SELECT COUNT(*) FROM dbo.DANH_GIA) < 5
   OR (SELECT COUNT(*) FROM dbo.TAI_LIEU) < 5
   OR (SELECT COUNT(*) FROM dbo.CHIA_SE_TAI_LIEU) < 5
   OR (SELECT COUNT(*) FROM dbo.BAI_TAP_DUOC_GIAO) < 5
   OR (SELECT COUNT(*) FROM dbo.LAN_NOP) < 5
    THROW 51901, N'Thiếu dữ liệu mẫu của B14 hoặc B19–B22.', 1;

DECLARE @MaBuoiHoc VARCHAR(20), @MaNguoiViet VARCHAR(20), @NguoiNgoai VARCHAR(20);

SELECT TOP (1) @MaBuoiHoc = d.MaBuoiHoc, @MaNguoiViet = d.MaNguoiViet
FROM dbo.DANH_GIA AS d
ORDER BY d.MaDanhGia;

SELECT TOP (1) @NguoiNgoai = nd.MaNguoiDung
FROM dbo.NGUOI_DUNG AS nd
JOIN dbo.BUOI_HOC AS bh ON bh.MaBuoiHoc = @MaBuoiHoc
JOIN dbo.KHUNG_GIO_RANH AS kh ON kh.MaKhungGio = bh.MaKhungGio
WHERE nd.MaNguoiDung NOT IN (bh.MaHocVien, kh.MaGiaSu)
ORDER BY nd.MaNguoiDung;

IF @NguoiNgoai IS NULL
    THROW 51902, N'Ca F14 cần ít nhất một người không tham gia buổi học.', 1;

BEGIN TRY
    INSERT INTO dbo.DANH_GIA (MaDanhGia, DiemDanhGia, MaBuoiHoc, MaNguoiViet)
    VALUES ('VT-DG-NGOAI', 4, @MaBuoiHoc, @NguoiNgoai);
    THROW 51903, N'RB10 cho phép người ngoài đánh giá.', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 51010 THROW;
END CATCH;

BEGIN TRY
    INSERT INTO dbo.DANH_GIA (MaDanhGia, DiemDanhGia, MaBuoiHoc, MaNguoiViet)
    VALUES ('VT-DG-LAP', 5, @MaBuoiHoc, @MaNguoiViet);
    THROW 51904, N'Một người đã đánh giá buổi này hai lần.', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() NOT IN (2601, 2627) THROW;
END CATCH;

IF EXISTS (SELECT 1 FROM dbo.DANH_GIA WHERE MaDanhGia IN ('VT-DG-NGOAI', 'VT-DG-LAP'))
    THROW 51905, N'Dòng đánh giá bị từ chối vẫn tồn tại.', 1;

PRINT N'F14 đạt với dữ liệu kiểm thử.';

-- Đối chiếu bộ đếm sau khi nạp seed của cả nhóm.
IF OBJECT_ID(N'dbo.trg_BuoiHoc_CapNhatSoBuoiGoiDaMua', N'TR') IS NULL
    THROW 51906, N'Chưa cài trigger 2.2.2.', 1;

IF EXISTS (
    SELECT 1
    FROM dbo.GOI_DA_MUA AS g
    WHERE g.SoBuoiDaTieuHao <> (
        SELECT COUNT(*)
        FROM dbo.BUOI_HOC AS bh
        WHERE bh.MaGoiDaMua = g.MaGoiDaMua
          AND bh.LoaiBuoiHoc = N'HocChinhThuc'
          AND bh.TrangThaiBuoiHoc IN (N'HoanThanh', N'DaHuyHVMuon', N'HocVienVangMat')
    )
)
    THROW 51907, N'Bộ đếm tiêu hao không khớp dữ liệu sau seed.', 1;

PRINT N'Bộ đếm khớp dữ liệu sau seed.';
GO
