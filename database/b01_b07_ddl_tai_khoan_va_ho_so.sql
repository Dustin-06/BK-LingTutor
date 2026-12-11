-- BTL2 A01 Nhóm 8 | Nguyễn Ngọc Duy | B01–B07
-- Ánh xạ theo mục 3.2, trang 25–27 của PDF BTL1 bản cuối.
-- Tạo trước các bảng tham chiếu tài khoản, vai trò và ngôn ngữ.

CREATE TABLE dbo.NGUOI_DUNG (
    MaNguoiDung          VARCHAR(20)   NOT NULL,
    Ho                   NVARCHAR(50)  NOT NULL,
    TenDem               NVARCHAR(100) NULL,
    Ten                  NVARCHAR(50)  NOT NULL,
    EmailDangNhap        NVARCHAR(254) NOT NULL,
    ThongTinXacThucDaBam VARCHAR(255)  NOT NULL,
    NgayTao              DATETIME2(0)  NOT NULL CONSTRAINT DF_NguoiDung_NgayTao DEFAULT SYSUTCDATETIME(),
    TrangThaiTaiKhoan    NVARCHAR(30)  NOT NULL,
    MuiGio               VARCHAR(64)   NOT NULL,
    CONSTRAINT PK_NguoiDung PRIMARY KEY (MaNguoiDung),
    CONSTRAINT UQ_NguoiDung_EmailDangNhap UNIQUE (EmailDangNhap),
    CONSTRAINT CK_NguoiDung_EmailDangNhap CHECK (EmailDangNhap LIKE N'%_@_%._%'),
    CONSTRAINT CK_NguoiDung_TrangThaiTaiKhoan
        CHECK (TrangThaiTaiKhoan IN (N'DangHoatDong', N'BiKhoa', N'NgungSuDung'))
);
GO

CREATE TABLE dbo.NGUOI_DUNG_SDT (
    MaNguoiDung VARCHAR(20) NOT NULL,
    SoDienThoai VARCHAR(20) NOT NULL,
    CONSTRAINT PK_NguoiDungSDT PRIMARY KEY (MaNguoiDung, SoDienThoai),
    CONSTRAINT FK_NguoiDungSDT_NguoiDung FOREIGN KEY (MaNguoiDung) REFERENCES dbo.NGUOI_DUNG(MaNguoiDung)
);
GO

CREATE TABLE dbo.HOC_VIEN (
    MaNguoiDung       VARCHAR(20)   NOT NULL,
    NhuCauHocTap      NVARCHAR(500) NOT NULL,
    HinhThucHocUaThich NVARCHAR(100) NOT NULL,
    TrinhDoHienTai    NVARCHAR(100) NOT NULL,
    CONSTRAINT PK_HocVien PRIMARY KEY (MaNguoiDung),
    CONSTRAINT FK_HocVien_NguoiDung FOREIGN KEY (MaNguoiDung) REFERENCES dbo.NGUOI_DUNG(MaNguoiDung)
);
GO

CREATE TABLE dbo.GIA_SU (
    MaNguoiDung                   VARCHAR(20)   NOT NULL,
    GioiThieuChuyenMon            NVARCHAR(500) NOT NULL,
    URLVideoGioiThieu             NVARCHAR(500) NOT NULL,
    SoNamKinhNghiem               INT           NOT NULL,
    ThoiDiemBatDauNhanHocVien      DATETIME2(0)  NOT NULL,
    CONSTRAINT PK_GiaSu PRIMARY KEY (MaNguoiDung),
    CONSTRAINT FK_GiaSu_NguoiDung FOREIGN KEY (MaNguoiDung) REFERENCES dbo.NGUOI_DUNG(MaNguoiDung),
    CONSTRAINT CK_GiaSu_SoNamKinhNghiem CHECK (SoNamKinhNghiem >= 0)
);
GO

CREATE TABLE dbo.CHUNG_CHI (
    MaChungChi          VARCHAR(20)   NOT NULL,
    TenChungChi         NVARCHAR(150) NOT NULL,
    ToChucCap           NVARCHAR(150) NOT NULL,
    NgayCap             DATE          NOT NULL,
    NgayHetHan          DATE          NULL,
    DuongDanChungMinh   NVARCHAR(500) NOT NULL,
    MaGiaSu             VARCHAR(20)   NOT NULL,
    CONSTRAINT PK_ChungChi PRIMARY KEY (MaChungChi),
    CONSTRAINT FK_ChungChi_GiaSu FOREIGN KEY (MaGiaSu) REFERENCES dbo.GIA_SU(MaNguoiDung),
    CONSTRAINT CK_ChungChi_NgayHetHan CHECK (NgayHetHan IS NULL OR NgayHetHan > NgayCap)
);
GO

CREATE TABLE dbo.NGON_NGU (
    MaNgonNgu  VARCHAR(20)   NOT NULL,
    TenNgonNgu NVARCHAR(100) NOT NULL,
    CONSTRAINT PK_NgonNgu PRIMARY KEY (MaNgonNgu),
    CONSTRAINT UQ_NgonNgu_TenNgonNgu UNIQUE (TenNgonNgu)
);
GO

CREATE TABLE dbo.GIA_SU_DAY_NGON_NGU (
    MaGiaSu              VARCHAR(20)   NOT NULL,
    MaNgonNgu            VARCHAR(20)   NOT NULL,
    GioiThieuKinhNghiem   NVARCHAR(500) NOT NULL,
    CONSTRAINT PK_GiaSuDayNgonNgu PRIMARY KEY (MaGiaSu, MaNgonNgu),
    CONSTRAINT FK_GiaSuDayNgonNgu_GiaSu FOREIGN KEY (MaGiaSu) REFERENCES dbo.GIA_SU(MaNguoiDung),
    CONSTRAINT FK_GiaSuDayNgonNgu_NgonNgu FOREIGN KEY (MaNgonNgu) REFERENCES dbo.NGON_NGU(MaNgonNgu)
);
GO
