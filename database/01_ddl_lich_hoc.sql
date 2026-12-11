-- Huỳnh Duy Khang. SQL Server 2022.
-- Nguồn: PDF final SUB1 và bản chốt quy ước nghiệp vụ ngày 28/11/2026.
-- Tạo trước: NGUOI_DUNG, HOC_VIEN, GIA_SU và GOI_DA_MUA.
-- File bàn giao để Vinh ghép vào 01_create_tables.sql, không thay bộ 22 bảng.
-- Nguồn PDF: 4A_SQL trang 10, 16-18, 24; 5_Normalization trang 22-24, 62, 64.
-- DATETIME2, SYSUTCDATETIME và GO là phần triển khai SQL Server bổ sung.
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE TABLE dbo.KHUNG_GIO_RANH (
    MaKhungGio      VARCHAR(20) NOT NULL,
    ThoiDiemBatDau  DATETIME2(0) NOT NULL,
    MaGiaSu        VARCHAR(20) NOT NULL,
    CONSTRAINT PK_KhungGioRanh PRIMARY KEY (MaKhungGio),
    -- Khóa ứng viên suy từ RB02: một gia sư không công bố hai khung trùng giờ.
    CONSTRAINT UQ_KhungGioRanh_GiaSu_BatDau UNIQUE (MaGiaSu, ThoiDiemBatDau),
    CONSTRAINT FK_KhungGioRanh_GiaSu FOREIGN KEY (MaGiaSu)
        REFERENCES dbo.GIA_SU(MaNguoiDung)
);
GO

-- B10 phải được tạo trước, có UNIQUE(MaGoiDaMua, MaHocVien) theo 7c52579/8c2b6ce.
-- Vinh ghép ràng buộc đó đúng một lần trong B10, không ALTER lại ở phần Khang.
CREATE TABLE dbo.BUOI_HOC (
    MaBuoiHoc          VARCHAR(20) NOT NULL,
    ThoiDiemDat        DATETIME2(0) NOT NULL
        CONSTRAINT DF_BuoiHoc_ThoiDiemDat DEFAULT SYSUTCDATETIME(),
    LoaiBuoiHoc        NVARCHAR(20) NOT NULL,
    URLPhongHoc        NVARCHAR(500) NOT NULL,
    TrangThaiBuoiHoc   NVARCHAR(20) NOT NULL,
    ThoiDiemYeuCau     DATETIME2(0) NULL,
    LyDoDoiHuy         NVARCHAR(1000) NULL,
    MaHocVien          VARCHAR(20) NOT NULL,
    MaKhungGio         VARCHAR(20) NOT NULL,
    MaKhungGioDeNghi   VARCHAR(20) NULL,
    MaGoiDaMua         VARCHAR(20) NULL,
    -- Cột bổ sung vật lý đã được chốt cho SUB2, không sửa PDF SUB1.
    MaNguoiYeuCauDoi   VARCHAR(20) NULL,
    CONSTRAINT PK_BuoiHoc PRIMARY KEY (MaBuoiHoc),
    CONSTRAINT FK_BuoiHoc_HocVien FOREIGN KEY (MaHocVien)
        REFERENCES dbo.HOC_VIEN(MaNguoiDung),
    CONSTRAINT FK_BuoiHoc_KhungGio FOREIGN KEY (MaKhungGio)
        REFERENCES dbo.KHUNG_GIO_RANH(MaKhungGio),
    CONSTRAINT FK_BuoiHoc_KhungGioDeNghi FOREIGN KEY (MaKhungGioDeNghi)
        REFERENCES dbo.KHUNG_GIO_RANH(MaKhungGio),
    CONSTRAINT FK_BuoiHoc_GoiDaMua FOREIGN KEY (MaGoiDaMua)
        REFERENCES dbo.GOI_DA_MUA(MaGoiDaMua),
    -- Buổi chính thức phải dùng gói của đúng học viên. FK này cũng chặn sửa
    -- chủ gói ở bảng cha làm lệch các buổi đang tham chiếu.
    -- Buổi thử không có gói: CHECK bên dưới cho phép NULL ở MaGoiDaMua,
    -- MaHocVien vẫn bắt buộc và được kiểm bằng FK riêng tới HOC_VIEN.
    CONSTRAINT FK_BuoiHoc_Goi_HocVien FOREIGN KEY (MaGoiDaMua, MaHocVien)
        REFERENCES dbo.GOI_DA_MUA(MaGoiDaMua, MaHocVien),
    CONSTRAINT FK_BuoiHoc_NguoiYeuCauDoi FOREIGN KEY (MaNguoiYeuCauDoi)
        REFERENCES dbo.NGUOI_DUNG(MaNguoiDung),
    CONSTRAINT CK_BuoiHoc_Loai CHECK (LoaiBuoiHoc IN (N'HocThu', N'HocChinhThuc')),
    CONSTRAINT CK_BuoiHoc_TrangThai CHECK (TrangThaiBuoiHoc IN (
        N'DaDat', N'DangDienRa', N'ChoXacNhan', N'HoanThanh', N'DaHuyHV',
        N'DaHuyHVMuon', N'DaHuyGS', N'HocVienVangMat', N'GiaSuVangMat', N'YeuCauDoiLich')),
    CONSTRAINT CK_BuoiHoc_GoiTheoLoai CHECK (
        (LoaiBuoiHoc = N'HocThu' AND MaGoiDaMua IS NULL) OR
        (LoaiBuoiHoc = N'HocChinhThuc' AND MaGoiDaMua IS NOT NULL)),
    CONSTRAINT CK_BuoiHoc_KhungGioDeNghi CHECK (
        MaKhungGioDeNghi IS NULL OR MaKhungGioDeNghi <> MaKhungGio),
    CONSTRAINT CK_BuoiHoc_ThoiDiemYeuCau CHECK (
        ThoiDiemYeuCau IS NULL OR ThoiDiemYeuCau >= ThoiDiemDat),
    -- RB07: lý do bắt buộc riêng cho hai kết quả thuộc về gia sư.
    CONSTRAINT CK_BuoiHoc_LyDoGiaSu CHECK (
        TrangThaiBuoiHoc NOT IN (N'DaHuyGS', N'GiaSuVangMat')
        OR NULLIF(LTRIM(RTRIM(LyDoDoiHuy)), N'') IS NOT NULL),
    CONSTRAINT CK_BuoiHoc_ThongTinDoiLich CHECK (
        (TrangThaiBuoiHoc = N'YeuCauDoiLich' AND MaKhungGioDeNghi IS NOT NULL
            AND MaNguoiYeuCauDoi IS NOT NULL AND ThoiDiemYeuCau IS NOT NULL) OR
        (TrangThaiBuoiHoc <> N'YeuCauDoiLich' AND MaKhungGioDeNghi IS NULL
            AND MaNguoiYeuCauDoi IS NULL))
    -- Ngoài trạng thái chờ đổi, ThoiDiemYeuCau vẫn có thể lưu thời điểm hủy.
    -- Không đặt UNIQUE(MaKhungGio): lịch sử buổi hủy vẫn tham chiếu khung cũ.
);
GO

CREATE TABLE dbo.BIEN_BAN_BUOI_HOC (
    MaBienBan          VARCHAR(20) NOT NULL,
    MaBuoiHoc          VARCHAR(20) NOT NULL,
    NoiDungTrongTam    NVARCHAR(2000) NOT NULL,
    NhanXetTienDo      NVARCHAR(2000) NOT NULL,
    BaiTapCanOnLuyen   NVARCHAR(2000) NOT NULL,
    ThoiDiemLap        DATETIME2(0) NOT NULL
        CONSTRAINT DF_BienBanBuoiHoc_ThoiDiemLap DEFAULT SYSUTCDATETIME(),
    CONSTRAINT PK_BienBanBuoiHoc PRIMARY KEY (MaBienBan),
    CONSTRAINT UQ_BienBanBuoiHoc_MaBuoiHoc UNIQUE (MaBuoiHoc),
    CONSTRAINT FK_BienBanBuoiHoc_BuoiHoc FOREIGN KEY (MaBuoiHoc)
        REFERENCES dbo.BUOI_HOC(MaBuoiHoc)
);
GO

-- PK và UNIQUE đã tạo chỉ mục cho khóa. Chưa thêm chỉ mục phủ INCLUDE:
-- dữ liệu demo nhỏ và chưa có số đo chứng minh cần tối ưu vật lý này.
