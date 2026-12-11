-- Muc 2.4 - thu nhap thuc nhan gia su.
-- @TuNgay inclusive, @DenNgay exclusive; both are UTC DATETIME2 values.
-- Prerequisites: GOI_CHAO_BAN, GOI_DA_MUA and GIAO_DICH.
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER FUNCTION dbo.fn_TinhThuNhapThucNhanGiaSu
(
    @MaGiaSu VARCHAR(20),
    @TuNgay DATETIME2(0),
    @DenNgay DATETIME2(0)
)
RETURNS DECIMAL(18, 2)
AS
BEGIN
    IF @MaGiaSu IS NULL
       OR NOT EXISTS (SELECT 1 FROM dbo.GIA_SU WHERE MaNguoiDung = @MaGiaSu)
       OR @TuNgay IS NULL
       OR @DenNgay IS NULL
       OR @TuNgay > @DenNgay
        RETURN -1;

    DECLARE @DoanhThuGoi DECIMAL(18, 2);
    DECLARE @SoBuoi INT;
    DECLARE @TyLePhi DECIMAL(5, 4);
    DECLARE @TongThucNhan DECIMAL(19, 2) = 0;

    DECLARE GoiDaThanhToan CURSOR LOCAL FOR
        SELECT gdm.GiaDaChot, gdm.SoBuoiDaMua
        FROM dbo.GIAO_DICH AS gd
        JOIN dbo.GOI_DA_MUA AS gdm
            ON gdm.MaGoiDaMua = gd.MaGoiDaMua
        JOIN dbo.GOI_CHAO_BAN AS gcb
            ON gcb.MaGoi = gdm.MaGoi
        WHERE gcb.MaGiaSu = @MaGiaSu
          AND gd.TrangThaiGiaoDich = N'ThanhCong'
          AND gdm.TrangThaiThanhToan = N'DaThanhToan'
          AND gd.ThoiDiemCoKetQua >= @TuNgay
          AND gd.ThoiDiemCoKetQua < @DenNgay
        FOR READ ONLY;

    OPEN GoiDaThanhToan;
    FETCH NEXT FROM GoiDaThanhToan INTO @DoanhThuGoi, @SoBuoi;

    WHILE @@FETCH_STATUS = 0
    BEGIN
        IF @SoBuoi < 5
            SET @TyLePhi = 0.20;
        ELSE IF @SoBuoi <= 10
            SET @TyLePhi = 0.15;
        ELSE
            SET @TyLePhi = 0.10;

        SET @TongThucNhan = @TongThucNhan + @DoanhThuGoi * (1 - @TyLePhi);
        FETCH NEXT FROM GoiDaThanhToan INTO @DoanhThuGoi, @SoBuoi;
    END;

    CLOSE GoiDaThanhToan;
    DEALLOCATE GoiDaThanhToan;

    -- Tutor cancellations restore a lesson credit and extend package expiry by
    -- seven days per RB07; the source specification defines no monetary fine.
    RETURN CAST(@TongThucNhan AS DECIMAL(18, 2));
END;
GO
