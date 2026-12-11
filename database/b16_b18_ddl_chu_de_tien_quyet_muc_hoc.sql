
/*
    BTL2 - A01 - Nhom 8
    Thanh vien: Lai Quang Minh
    Phu trach:
        B16 - MUC_HOC
        B17 - CHU_DE_HOC_TAP
        B18 - TIEN_QUYET

    DBMS: SQL Server
*/

-- =============================================
-- B17: CHU_DE_HOC_TAP
-- =============================================

CREATE TABLE dbo.CHU_DE_HOC_TAP
(
    MaChuDe       VARCHAR(20)    NOT NULL,
    TenChuDe      NVARCHAR(150) NOT NULL,
    MoTa          NVARCHAR(500) NULL,
    MucDo         NVARCHAR(20)  NOT NULL,
    MaNgonNgu     VARCHAR(20)    NOT NULL,

    CONSTRAINT PK_CHU_DE_HOC_TAP
        PRIMARY KEY (MaChuDe),

    CONSTRAINT FK_CHU_DE_HOC_TAP_NGON_NGU
        FOREIGN KEY (MaNgonNgu)
        REFERENCES dbo.NGON_NGU(MaNgonNgu),

    CONSTRAINT CK_CHU_DE_HOC_TAP_MUC_DO
        CHECK
        (
            MucDo IN
            (
                N'CoBan',
                N'TrungCap',
                N'NangCao'
            )
        )
);
GO


-- =============================================
-- B16: MUC_HOC
-- Thuc the yeu cua LO_TRINH
-- PK = MaLoTrinh + SoThuTuDinhDanh
-- =============================================

CREATE TABLE dbo.MUC_HOC
(
    MaLoTrinh             VARCHAR(20)    NOT NULL,
    SoThuTuDinhDanh       INT            NOT NULL,
    TenMucHoc             NVARCHAR(150) NOT NULL,
    YeuCauCanDat          NVARCHAR(500) NOT NULL,
    TrangThaiTienDo       NVARCHAR(20)  NOT NULL,
    NgayHoanThanhThucTe   DATE           NULL,
    NhanXetCuaGiaSu       NVARCHAR(500) NULL,
    MaChuDe               VARCHAR(20)    NOT NULL,

    CONSTRAINT PK_MUC_HOC
        PRIMARY KEY
        (
            MaLoTrinh,
            SoThuTuDinhDanh
        ),

    CONSTRAINT FK_MUC_HOC_LO_TRINH
        FOREIGN KEY (MaLoTrinh)
        REFERENCES dbo.LO_TRINH(MaLoTrinh),

    CONSTRAINT FK_MUC_HOC_CHU_DE
        FOREIGN KEY (MaChuDe)
        REFERENCES dbo.CHU_DE_HOC_TAP(MaChuDe),

    CONSTRAINT CK_MUC_HOC_SO_THU_TU
        CHECK (SoThuTuDinhDanh > 0),

    CONSTRAINT CK_MUC_HOC_TRANG_THAI
        CHECK
        (
            TrangThaiTienDo IN
            (
                N'ChuaBatDau',
                N'DangHoc',
                N'HoanThanh'
            )
        )
);
GO


CREATE TABLE dbo.TIEN_QUYET
(
    MaChuDeCanHoc       VARCHAR(20) NOT NULL,
    MaChuDeTienQuyet    VARCHAR(20) NOT NULL,

    CONSTRAINT PK_TIEN_QUYET
        PRIMARY KEY
        (
            MaChuDeCanHoc,
            MaChuDeTienQuyet
        ),

    CONSTRAINT FK_TIEN_QUYET_CHU_DE_CAN_HOC
        FOREIGN KEY (MaChuDeCanHoc)
        REFERENCES dbo.CHU_DE_HOC_TAP(MaChuDe),

    CONSTRAINT FK_TIEN_QUYET_CHU_DE_TIEN_QUYET
        FOREIGN KEY (MaChuDeTienQuyet)
        REFERENCES dbo.CHU_DE_HOC_TAP(MaChuDe),

    CONSTRAINT CK_TIEN_QUYET_KHAC_CHU_DE
        CHECK (MaChuDeCanHoc <> MaChuDeTienQuyet)
);
GO
