SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER PROCEDURE dbo.sp_ThongKeDoanhThuGiaSu
    @TuNgay DATETIME2(0),
    @DenNgay DATETIME2(0),
    @MaNgonNgu VARCHAR(20) = NULL,
    @DoanhThuToiThieu DECIMAL(18, 2) = 0,
    @SoGoiToiThieu INT = 1
AS
BEGIN
    SET NOCOUNT ON;

    IF @TuNgay IS NULL OR @DenNgay IS NULL OR @TuNgay > @DenNgay
    BEGIN
        THROW 50001,
            N'Từ ngày không được lớn hơn đến ngày.',
            1;
    END;

    IF @DoanhThuToiThieu < 0 OR @SoGoiToiThieu < 0
    BEGIN
        THROW 50002,
            N'Ngưỡng lọc doanh thu và số gói tối thiểu không được âm.',
            1;
    END;

    SELECT
        gs.MaNguoiDung AS MaGiaSu,
        CONCAT
        (
            nd.Ho, N' ',
            COALESCE(NULLIF(nd.TenDem, N'') + N' ', N''),
            nd.Ten
        ) AS HoTenGiaSu,

        COUNT(gdm.MaGoiDaMua) AS SoGoiDaMua,
        SUM(gdm.GiaDaChot) AS TongDoanhThu,
        AVG(gdm.GiaDaChot) AS DoanhThuTrungBinh,
        SUM(gdm.SoBuoiDaMua) AS TongSoBuoiDaMua

    FROM dbo.GIA_SU AS gs

    INNER JOIN dbo.NGUOI_DUNG AS nd
        ON nd.MaNguoiDung = gs.MaNguoiDung

    INNER JOIN dbo.GOI_CHAO_BAN AS gcb
        ON gcb.MaGiaSu = gs.MaNguoiDung

    INNER JOIN dbo.GOI_DA_MUA AS gdm
        ON gdm.MaGoi = gcb.MaGoi

    INNER JOIN dbo.GIAO_DICH AS gd
        ON gd.MaGoiDaMua = gdm.MaGoiDaMua

    WHERE
        gd.ThoiDiemCoKetQua >= @TuNgay
        AND gd.ThoiDiemCoKetQua < @DenNgay
        AND gd.TrangThaiGiaoDich = N'ThanhCong'
        AND
        (
            @MaNgonNgu IS NULL
            OR gcb.MaNgonNgu = @MaNgonNgu
        )

    GROUP BY
        gs.MaNguoiDung,
        nd.Ho,
        nd.TenDem,
        nd.Ten

    HAVING
        SUM(gdm.GiaDaChot) >= @DoanhThuToiThieu
        AND COUNT(gdm.MaGoiDaMua) >= @SoGoiToiThieu

    ORDER BY
        TongDoanhThu DESC,
        gs.MaNguoiDung ASC;
END;
GO
