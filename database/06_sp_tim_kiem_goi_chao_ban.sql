-- BTL2 A01 Nhóm 8 | Mục 2.3a | Nguyễn Ngọc Duy
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER PROCEDURE dbo.sp_TimKiemGoiChaoBan
    @TuKhoa           NVARCHAR(150) = NULL,
    @MaNgonNgu        VARCHAR(20)   = NULL,
    @GiaMin           DECIMAL(12,0) = NULL,
    @GiaMax           DECIMAL(12,0) = NULL,
    @TrangThaiMoBan   NVARCHAR(20)  = NULL,
    @TieuChiSapXep    VARCHAR(20)   = 'TenGoi'
AS
BEGIN
    SET NOCOUNT ON;

    SET @TuKhoa = LTRIM(RTRIM(@TuKhoa));
    IF @TuKhoa = N'' SET @TuKhoa = NULL;

    -- Escape ký tự wildcard của LIKE để tìm nguyên văn từ khóa (chú ý thứ tự '[' trước).
    DECLARE @TuKhoaLike NVARCHAR(1000);
    SET @TuKhoaLike = REPLACE(@TuKhoa, N'[', N'[[]');
    SET @TuKhoaLike = REPLACE(@TuKhoaLike, N'%', N'[%]');
    SET @TuKhoaLike = REPLACE(@TuKhoaLike, N'_', N'[_]');

    SET @MaNgonNgu = LTRIM(RTRIM(@MaNgonNgu));
    IF @MaNgonNgu = '' SET @MaNgonNgu = NULL;

    SET @TrangThaiMoBan = LTRIM(RTRIM(@TrangThaiMoBan));
    IF @TrangThaiMoBan = N'' SET @TrangThaiMoBan = NULL;

    SET @TieuChiSapXep = LTRIM(RTRIM(@TieuChiSapXep));
    IF @TieuChiSapXep IS NULL OR @TieuChiSapXep = ''
        SET @TieuChiSapXep = 'TenGoi';

    IF @GiaMin < 0 OR @GiaMax < 0 OR @GiaMin > @GiaMax
        THROW 51230, N'Khoảng học phí không hợp lệ.', 1;
    IF @TrangThaiMoBan IS NOT NULL AND @TrangThaiMoBan NOT IN (N'DangMo', N'TamNgung', N'NgungBan')
        THROW 51231, N'Trạng thái mở bán không hợp lệ.', 1;
    IF @TieuChiSapXep NOT IN ('GiaTang', 'GiaGiam', 'SoBuoiTang', 'SoBuoiGiam', 'TenGoi')
        THROW 51232, N'Tiêu chí sắp xếp không hợp lệ.', 1;

    IF @TieuChiSapXep = 'GiaTang'
    BEGIN
        SELECT g.MaGoi, g.TenGoi, g.MoTa, g.SoBuoi, g.TongHocPhi,
               g.SoNgaySuDung, g.TrangThaiMoBan, g.MaGiaSu,
               nd.Ho + N' ' + CASE WHEN nd.TenDem IS NULL OR nd.TenDem = N'' THEN N'' ELSE nd.TenDem + N' ' END + nd.Ten AS TenGiaSu,
               g.MaNgonNgu, nn.TenNgonNgu
        FROM dbo.GOI_CHAO_BAN AS g
        INNER JOIN dbo.GIA_SU AS gs ON gs.MaNguoiDung = g.MaGiaSu
        INNER JOIN dbo.NGUOI_DUNG AS nd ON nd.MaNguoiDung = gs.MaNguoiDung
        INNER JOIN dbo.NGON_NGU AS nn ON nn.MaNgonNgu = g.MaNgonNgu
        WHERE (@TuKhoa IS NULL OR g.TenGoi LIKE N'%' + @TuKhoaLike + N'%' OR g.MoTa LIKE N'%' + @TuKhoaLike + N'%')
          AND (@MaNgonNgu IS NULL OR g.MaNgonNgu = @MaNgonNgu)
          AND (@GiaMin IS NULL OR g.TongHocPhi >= @GiaMin)
          AND (@GiaMax IS NULL OR g.TongHocPhi <= @GiaMax)
          AND (@TrangThaiMoBan IS NULL OR g.TrangThaiMoBan = @TrangThaiMoBan)
        ORDER BY g.TongHocPhi ASC, g.MaGoi ASC;
    END
    ELSE IF @TieuChiSapXep = 'GiaGiam'
    BEGIN
        SELECT g.MaGoi, g.TenGoi, g.MoTa, g.SoBuoi, g.TongHocPhi,
               g.SoNgaySuDung, g.TrangThaiMoBan, g.MaGiaSu,
               nd.Ho + N' ' + CASE WHEN nd.TenDem IS NULL OR nd.TenDem = N'' THEN N'' ELSE nd.TenDem + N' ' END + nd.Ten AS TenGiaSu,
               g.MaNgonNgu, nn.TenNgonNgu
        FROM dbo.GOI_CHAO_BAN AS g
        INNER JOIN dbo.GIA_SU AS gs ON gs.MaNguoiDung = g.MaGiaSu
        INNER JOIN dbo.NGUOI_DUNG AS nd ON nd.MaNguoiDung = gs.MaNguoiDung
        INNER JOIN dbo.NGON_NGU AS nn ON nn.MaNgonNgu = g.MaNgonNgu
        WHERE (@TuKhoa IS NULL OR g.TenGoi LIKE N'%' + @TuKhoaLike + N'%' OR g.MoTa LIKE N'%' + @TuKhoaLike + N'%')
          AND (@MaNgonNgu IS NULL OR g.MaNgonNgu = @MaNgonNgu)
          AND (@GiaMin IS NULL OR g.TongHocPhi >= @GiaMin)
          AND (@GiaMax IS NULL OR g.TongHocPhi <= @GiaMax)
          AND (@TrangThaiMoBan IS NULL OR g.TrangThaiMoBan = @TrangThaiMoBan)
        ORDER BY g.TongHocPhi DESC, g.MaGoi ASC;
    END
    ELSE IF @TieuChiSapXep = 'SoBuoiTang'
    BEGIN
        SELECT g.MaGoi, g.TenGoi, g.MoTa, g.SoBuoi, g.TongHocPhi,
               g.SoNgaySuDung, g.TrangThaiMoBan, g.MaGiaSu,
               nd.Ho + N' ' + CASE WHEN nd.TenDem IS NULL OR nd.TenDem = N'' THEN N'' ELSE nd.TenDem + N' ' END + nd.Ten AS TenGiaSu,
               g.MaNgonNgu, nn.TenNgonNgu
        FROM dbo.GOI_CHAO_BAN AS g
        INNER JOIN dbo.GIA_SU AS gs ON gs.MaNguoiDung = g.MaGiaSu
        INNER JOIN dbo.NGUOI_DUNG AS nd ON nd.MaNguoiDung = gs.MaNguoiDung
        INNER JOIN dbo.NGON_NGU AS nn ON nn.MaNgonNgu = g.MaNgonNgu
        WHERE (@TuKhoa IS NULL OR g.TenGoi LIKE N'%' + @TuKhoaLike + N'%' OR g.MoTa LIKE N'%' + @TuKhoaLike + N'%')
          AND (@MaNgonNgu IS NULL OR g.MaNgonNgu = @MaNgonNgu)
          AND (@GiaMin IS NULL OR g.TongHocPhi >= @GiaMin)
          AND (@GiaMax IS NULL OR g.TongHocPhi <= @GiaMax)
          AND (@TrangThaiMoBan IS NULL OR g.TrangThaiMoBan = @TrangThaiMoBan)
        ORDER BY g.SoBuoi ASC, g.MaGoi ASC;
    END
    ELSE IF @TieuChiSapXep = 'SoBuoiGiam'
    BEGIN
        SELECT g.MaGoi, g.TenGoi, g.MoTa, g.SoBuoi, g.TongHocPhi,
               g.SoNgaySuDung, g.TrangThaiMoBan, g.MaGiaSu,
               nd.Ho + N' ' + CASE WHEN nd.TenDem IS NULL OR nd.TenDem = N'' THEN N'' ELSE nd.TenDem + N' ' END + nd.Ten AS TenGiaSu,
               g.MaNgonNgu, nn.TenNgonNgu
        FROM dbo.GOI_CHAO_BAN AS g
        INNER JOIN dbo.GIA_SU AS gs ON gs.MaNguoiDung = g.MaGiaSu
        INNER JOIN dbo.NGUOI_DUNG AS nd ON nd.MaNguoiDung = gs.MaNguoiDung
        INNER JOIN dbo.NGON_NGU AS nn ON nn.MaNgonNgu = g.MaNgonNgu
        WHERE (@TuKhoa IS NULL OR g.TenGoi LIKE N'%' + @TuKhoaLike + N'%' OR g.MoTa LIKE N'%' + @TuKhoaLike + N'%')
          AND (@MaNgonNgu IS NULL OR g.MaNgonNgu = @MaNgonNgu)
          AND (@GiaMin IS NULL OR g.TongHocPhi >= @GiaMin)
          AND (@GiaMax IS NULL OR g.TongHocPhi <= @GiaMax)
          AND (@TrangThaiMoBan IS NULL OR g.TrangThaiMoBan = @TrangThaiMoBan)
        ORDER BY g.SoBuoi DESC, g.MaGoi ASC;
    END
    ELSE
    BEGIN
        SELECT g.MaGoi, g.TenGoi, g.MoTa, g.SoBuoi, g.TongHocPhi,
               g.SoNgaySuDung, g.TrangThaiMoBan, g.MaGiaSu,
               nd.Ho + N' ' + CASE WHEN nd.TenDem IS NULL OR nd.TenDem = N'' THEN N'' ELSE nd.TenDem + N' ' END + nd.Ten AS TenGiaSu,
               g.MaNgonNgu, nn.TenNgonNgu
        FROM dbo.GOI_CHAO_BAN AS g
        INNER JOIN dbo.GIA_SU AS gs ON gs.MaNguoiDung = g.MaGiaSu
        INNER JOIN dbo.NGUOI_DUNG AS nd ON nd.MaNguoiDung = gs.MaNguoiDung
        INNER JOIN dbo.NGON_NGU AS nn ON nn.MaNgonNgu = g.MaNgonNgu
        WHERE (@TuKhoa IS NULL OR g.TenGoi LIKE N'%' + @TuKhoaLike + N'%' OR g.MoTa LIKE N'%' + @TuKhoaLike + N'%')
          AND (@MaNgonNgu IS NULL OR g.MaNgonNgu = @MaNgonNgu)
          AND (@GiaMin IS NULL OR g.TongHocPhi >= @GiaMin)
          AND (@GiaMax IS NULL OR g.TongHocPhi <= @GiaMax)
          AND (@TrangThaiMoBan IS NULL OR g.TrangThaiMoBan = @TrangThaiMoBan)
        ORDER BY g.TenGoi ASC, g.MaGoi ASC;
    END
END;
GO
