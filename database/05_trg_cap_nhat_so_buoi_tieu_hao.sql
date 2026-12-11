-- BTL2 — Mục 2.2.2 của Nguyễn Đoàn Quang Vinh.
-- Cài trước 02_insert_sample_data.sql.
-- B10 đã có CHECK bảo vệ SoBuoiDaTieuHao <= SoBuoiDaMua khi cập nhật trực tiếp B10.
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER TRIGGER dbo.trg_BuoiHoc_CapNhatSoBuoiGoiDaMua
ON dbo.BUOI_HOC
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;

    IF NOT EXISTS (SELECT 1 FROM inserted WHERE MaGoiDaMua IS NOT NULL)
       AND NOT EXISTS (SELECT 1 FROM deleted WHERE MaGoiDaMua IS NOT NULL)
        RETURN;

    -- Giữ khóa trên từng gói tới hết transaction trước khi đếm lại.
    DECLARE @SoGoiKhoa INT;
    SELECT @SoGoiKhoa = COUNT(*)
    FROM dbo.GOI_DA_MUA AS g WITH (UPDLOCK, HOLDLOCK)
    WHERE g.MaGoiDaMua IN (
        SELECT MaGoiDaMua FROM inserted WHERE MaGoiDaMua IS NOT NULL
        UNION
        SELECT MaGoiDaMua FROM deleted WHERE MaGoiDaMua IS NOT NULL
    );

    IF EXISTS (
        SELECT 1
        FROM dbo.GOI_DA_MUA AS g
        WHERE g.MaGoiDaMua IN (
            SELECT MaGoiDaMua FROM inserted WHERE MaGoiDaMua IS NOT NULL
            UNION
            SELECT MaGoiDaMua FROM deleted WHERE MaGoiDaMua IS NOT NULL
        )
          AND (
              SELECT COUNT(*)
              FROM dbo.BUOI_HOC AS bh WITH (READCOMMITTEDLOCK)
              WHERE bh.MaGoiDaMua = g.MaGoiDaMua
                AND bh.LoaiBuoiHoc = N'HocChinhThuc'
                AND bh.TrangThaiBuoiHoc IN (N'HoanThanh', N'DaHuyHVMuon', N'HocVienVangMat')
          ) > g.SoBuoiDaMua
    )
        THROW 51022, N'Số buổi đã tiêu hao vượt số buổi đã mua của gói.', 1;

    UPDATE dbo.GOI_DA_MUA
    SET SoBuoiDaTieuHao = (
        SELECT COUNT(*)
        FROM dbo.BUOI_HOC AS bh WITH (READCOMMITTEDLOCK)
        WHERE bh.MaGoiDaMua = dbo.GOI_DA_MUA.MaGoiDaMua
          AND bh.LoaiBuoiHoc = N'HocChinhThuc'
          AND bh.TrangThaiBuoiHoc IN (N'HoanThanh', N'DaHuyHVMuon', N'HocVienVangMat')
    )
    WHERE MaGoiDaMua IN (
        SELECT MaGoiDaMua FROM inserted WHERE MaGoiDaMua IS NOT NULL
        UNION
        SELECT MaGoiDaMua FROM deleted WHERE MaGoiDaMua IS NOT NULL
    )
      AND SoBuoiDaTieuHao <> (
        SELECT COUNT(*)
        FROM dbo.BUOI_HOC AS bh WITH (READCOMMITTEDLOCK)
        WHERE bh.MaGoiDaMua = dbo.GOI_DA_MUA.MaGoiDaMua
          AND bh.LoaiBuoiHoc = N'HocChinhThuc'
          AND bh.TrangThaiBuoiHoc IN (N'HoanThanh', N'DaHuyHVMuon', N'HocVienVangMat')
    );
END;
GO
