-- Muc 2.4 - danh gia tien do lo trinh theo trong so muc do.
-- Prerequisites: LO_TRINH, MUC_HOC and CHU_DE_HOC_TAP.
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER FUNCTION dbo.fn_DanhGiaTienDoLoTrinh
(
    @MaLoTrinh VARCHAR(20)
)
RETURNS NVARCHAR(100)
AS
BEGIN
    IF @MaLoTrinh IS NULL
       OR NOT EXISTS (SELECT 1 FROM dbo.LO_TRINH WHERE MaLoTrinh = @MaLoTrinh)
        RETURN N'LOI: Khong ton tai lo trinh.';

    DECLARE @MucDo NVARCHAR(20);
    DECLARE @TrangThai NVARCHAR(20);
    DECLARE @TrongSo DECIMAL(5, 2);
    DECLARE @HeSoTienDo DECIMAL(3, 2);
    DECLARE @TongTrongSo DECIMAL(19, 4) = 0;
    DECLARE @TrongSoHoanThanh DECIMAL(19, 4) = 0;
    DECLARE @PhanTram DECIMAL(7, 2);
    DECLARE @XepLoai NVARCHAR(30);

    DECLARE MucHocCuaLoTrinh CURSOR LOCAL FOR
        SELECT c.MucDo, mh.TrangThaiTienDo
        FROM dbo.MUC_HOC AS mh
        JOIN dbo.CHU_DE_HOC_TAP AS c
            ON c.MaChuDe = mh.MaChuDe
        WHERE mh.MaLoTrinh = @MaLoTrinh
        ORDER BY mh.SoThuTuDinhDanh
        FOR READ ONLY;

    OPEN MucHocCuaLoTrinh;
    FETCH NEXT FROM MucHocCuaLoTrinh INTO @MucDo, @TrangThai;

    WHILE @@FETCH_STATUS = 0
    BEGIN
        IF @MucDo = N'CoBan'
            SET @TrongSo = 1.0;
        ELSE IF @MucDo = N'TrungCap'
            SET @TrongSo = 1.5;
        ELSE IF @MucDo = N'NangCao'
            SET @TrongSo = 2.0;
        ELSE
            SET @TrongSo = 0;

        IF @TrangThai = N'HoanThanh'
            SET @HeSoTienDo = 1.0;
        ELSE IF @TrangThai = N'DangHoc'
            SET @HeSoTienDo = 0.5;
        ELSE
            SET @HeSoTienDo = 0.0;

        SET @TongTrongSo = @TongTrongSo + @TrongSo;
        SET @TrongSoHoanThanh = @TrongSoHoanThanh + @TrongSo * @HeSoTienDo;

        FETCH NEXT FROM MucHocCuaLoTrinh INTO @MucDo, @TrangThai;
    END;

    CLOSE MucHocCuaLoTrinh;
    DEALLOCATE MucHocCuaLoTrinh;

    IF @TongTrongSo > 0
       AND @TrongSoHoanThanh = @TongTrongSo
    BEGIN
        SET @PhanTram = 100.00;
        SET @XepLoai = N'Hoàn thành';
    END
    ELSE
    BEGIN
        IF @TongTrongSo = 0
            SET @PhanTram = 0;
        ELSE
            SET @PhanTram = ROUND(@TrongSoHoanThanh * 100.0 / @TongTrongSo, 2);

        IF @PhanTram >= 100
            SET @PhanTram = 99.99;

        IF @TrongSoHoanThanh > 0
            SET @XepLoai = N'Đang tiến triển';
        ELSE
            SET @XepLoai = N'Chưa bắt đầu';
    END;

    RETURN @XepLoai + N' - '
        + CAST(@PhanTram AS NVARCHAR(20)) + N'%';
END;
GO
