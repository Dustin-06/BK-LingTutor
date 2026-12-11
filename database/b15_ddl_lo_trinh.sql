-- B15 - LO_TRINH
-- Prerequisites: dbo.HOC_VIEN, dbo.GIA_SU, dbo.NGON_NGU,
-- dbo.GIA_SU_DAY_NGON_NGU (B07).
-- Run before B16 (MUC_HOC).
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE TABLE dbo.LO_TRINH (
    MaLoTrinh               VARCHAR(20)    NOT NULL,
    TenLoTrinh              NVARCHAR(150)  NOT NULL,
    MucTieu                 NVARCHAR(500)  NOT NULL,
    NgayTao                 DATETIME2(0)   NOT NULL
        CONSTRAINT DF_LoTrinh_NgayTao DEFAULT SYSUTCDATETIME(),
    NgayBatDauDuKien        DATE           NOT NULL,
    NgayHoanThanhDuKien     DATE           NOT NULL,
    TrangThaiLoTrinh        NVARCHAR(20)   NOT NULL,
    MaHocVien               VARCHAR(20)    NOT NULL,
    MaGiaSu                 VARCHAR(20)    NOT NULL,
    MaNgonNgu               VARCHAR(20)    NOT NULL,

    CONSTRAINT PK_LoTrinh PRIMARY KEY (MaLoTrinh),
    CONSTRAINT FK_LoTrinh_HocVien
        FOREIGN KEY (MaHocVien) REFERENCES dbo.HOC_VIEN(MaNguoiDung),
    CONSTRAINT FK_LoTrinh_GiaSu
        FOREIGN KEY (MaGiaSu) REFERENCES dbo.GIA_SU(MaNguoiDung),
    CONSTRAINT FK_LoTrinh_NgonNgu
        FOREIGN KEY (MaNgonNgu) REFERENCES dbo.NGON_NGU(MaNgonNgu),
    CONSTRAINT FK_LoTrinh_GiaSuDayNgonNgu
        FOREIGN KEY (MaGiaSu, MaNgonNgu)
        REFERENCES dbo.GIA_SU_DAY_NGON_NGU(MaGiaSu, MaNgonNgu),
    CONSTRAINT CK_LoTrinh_Ten
        CHECK (LEN(LTRIM(RTRIM(TenLoTrinh))) > 0),
    CONSTRAINT CK_LoTrinh_NgayDuKien
        CHECK (NgayHoanThanhDuKien >= NgayBatDauDuKien),
    CONSTRAINT CK_LoTrinh_TrangThai
        CHECK (TrangThaiLoTrinh IN (N'DangThucHien', N'TamDung', N'DaHoanThanh'))
);
GO
