-- BTL2 — Phần 1.1 của Nguyễn Đoàn Quang Vinh.
-- Tạo sau các bảng cha NGUOI_DUNG, GIA_SU, BUOI_HOC và MUC_HOC.

-- B14
CREATE TABLE dbo.DANH_GIA (
    MaDanhGia           VARCHAR(20)    NOT NULL,
    DiemDanhGia         TINYINT        NOT NULL,
    NhanXetTraiNghiem   NVARCHAR(1000) NULL,
    ThoiDiemTao         DATETIME2(0)   NOT NULL CONSTRAINT DF_DanhGia_ThoiDiemTao DEFAULT SYSUTCDATETIME(),
    MaBuoiHoc           VARCHAR(20)    NOT NULL,
    MaNguoiViet         VARCHAR(20)    NOT NULL,

    CONSTRAINT PK_DanhGia PRIMARY KEY (MaDanhGia),
    CONSTRAINT FK_DanhGia_BuoiHoc FOREIGN KEY (MaBuoiHoc) REFERENCES dbo.BUOI_HOC (MaBuoiHoc),
    CONSTRAINT FK_DanhGia_NguoiViet FOREIGN KEY (MaNguoiViet) REFERENCES dbo.NGUOI_DUNG (MaNguoiDung),
    CONSTRAINT UQ_DanhGia_BuoiHoc_NguoiViet UNIQUE (MaBuoiHoc, MaNguoiViet),
    CONSTRAINT CK_DanhGia_Diem CHECK (DiemDanhGia BETWEEN 1 AND 5)
);
GO

-- B19
CREATE TABLE dbo.TAI_LIEU (
    MaTaiLieu      VARCHAR(20)   NOT NULL,
    TieuDe         NVARCHAR(150) NOT NULL,
    MoTa           NVARCHAR(500) NULL,
    LoaiTaiLieu    NVARCHAR(30)  NOT NULL,
    ViTriLuuTep    NVARCHAR(2048) NOT NULL,
    ThoiDiemTaiLen DATETIME2(0)  NOT NULL CONSTRAINT DF_TaiLieu_ThoiDiemTaiLen DEFAULT SYSUTCDATETIME(),
    MaGiaSu        VARCHAR(20)   NOT NULL,

    CONSTRAINT PK_TaiLieu PRIMARY KEY (MaTaiLieu),
    CONSTRAINT FK_TaiLieu_GiaSu FOREIGN KEY (MaGiaSu) REFERENCES dbo.GIA_SU (MaNguoiDung)
);
GO

-- B20
CREATE TABLE dbo.CHIA_SE_TAI_LIEU (
    MaTaiLieu       VARCHAR(20)  NOT NULL,
    MaLoTrinh       VARCHAR(20)  NOT NULL,
    SoThuTuDinhDanh INT          NOT NULL,
    ThoiDiemChiaSe  DATETIME2(0) NOT NULL CONSTRAINT DF_ChiaSeTaiLieu_ThoiDiemChiaSe DEFAULT SYSUTCDATETIME(),

    CONSTRAINT PK_ChiaSeTaiLieu PRIMARY KEY (MaTaiLieu, MaLoTrinh, SoThuTuDinhDanh),
    CONSTRAINT FK_ChiaSeTaiLieu_TaiLieu FOREIGN KEY (MaTaiLieu) REFERENCES dbo.TAI_LIEU (MaTaiLieu),
    CONSTRAINT FK_ChiaSeTaiLieu_MucHoc FOREIGN KEY (MaLoTrinh, SoThuTuDinhDanh)
        REFERENCES dbo.MUC_HOC (MaLoTrinh, SoThuTuDinhDanh)
);
GO

-- B21
CREATE TABLE dbo.BAI_TAP_DUOC_GIAO (
    MaBaiTap         VARCHAR(20)    NOT NULL,
    TieuDe           NVARCHAR(150)  NOT NULL,
    YeuCau           NVARCHAR(1000) NOT NULL,
    NgayGiao         DATETIME2(0)   NOT NULL,
    HanNop           DATETIME2(0)   NOT NULL,
    URLTepDinhKem    NVARCHAR(2048) NULL,
    SoLanNopToiDa    INT            NOT NULL,
    TrangThaiBaiTap  NVARCHAR(20)   NOT NULL,
    MaLoTrinh        VARCHAR(20)    NOT NULL,
    SoThuTuDinhDanh  INT            NOT NULL,

    CONSTRAINT PK_BaiTapDuocGiao PRIMARY KEY (MaBaiTap),
    CONSTRAINT FK_BaiTapDuocGiao_MucHoc FOREIGN KEY (MaLoTrinh, SoThuTuDinhDanh)
        REFERENCES dbo.MUC_HOC (MaLoTrinh, SoThuTuDinhDanh),
    CONSTRAINT CK_BaiTapDuocGiao_HanNop CHECK (HanNop > NgayGiao),
    CONSTRAINT CK_BaiTapDuocGiao_SoLanNop CHECK (SoLanNopToiDa > 0),
    CONSTRAINT CK_BaiTapDuocGiao_TrangThai CHECK (TrangThaiBaiTap IN (N'DangMo', N'DaDong'))
);
GO

-- B22
CREATE TABLE dbo.LAN_NOP (
    MaBaiTap          VARCHAR(20)    NOT NULL,
    SoThuTuLanNop     INT            NOT NULL,
    ThoiDiemNop       DATETIME2(0)   NOT NULL CONSTRAINT DF_LanNop_ThoiDiemNop DEFAULT SYSUTCDATETIME(),
    NoiDungTraLoi     NVARCHAR(MAX)  NULL,
    URLTep            NVARCHAR(2048) NULL,
    DiemSo            DECIMAL(4,2)   NULL,
    NhanXet           NVARCHAR(1000) NULL,
    ThoiDiemPhanHoi   DATETIME2(0)   NULL,

    CONSTRAINT PK_LanNop PRIMARY KEY (MaBaiTap, SoThuTuLanNop),
    CONSTRAINT FK_LanNop_BaiTap FOREIGN KEY (MaBaiTap) REFERENCES dbo.BAI_TAP_DUOC_GIAO (MaBaiTap),
    CONSTRAINT CK_LanNop_SoThuTu CHECK (SoThuTuLanNop > 0),
    CONSTRAINT CK_LanNop_Diem CHECK (DiemSo IS NULL OR DiemSo BETWEEN 0 AND 10),
    CONSTRAINT CK_LanNop_ThuTuThoiGian CHECK (ThoiDiemPhanHoi IS NULL OR ThoiDiemPhanHoi >= ThoiDiemNop),
    CONSTRAINT CK_LanNop_CoThoiDiemPhanHoi
        CHECK ((DiemSo IS NULL AND NhanXet IS NULL) OR ThoiDiemPhanHoi IS NOT NULL)
);
GO
