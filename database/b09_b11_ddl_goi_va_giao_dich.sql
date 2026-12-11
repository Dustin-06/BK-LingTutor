-- ============================================================================
-- BTL2 - HỆ CƠ SỞ DỮ LIỆU (CO2013) - LỚP A01 - NHÓM 8
-- PHẦN 1.1: DDL NHÓM BẢNG B09 - B11 (GÓI CHÀO BÁN, GÓI ĐÃ MUA, GIAO DỊCH)
-- Phụ trách: Thái Phụng Tuấn
-- Hệ quản trị CSDL: MS SQL Server (T-SQL)
-- Nguồn chuẩn: PDF final 6 MSSV (Bảng 3.2 - Mục B09, B10, B11) + Chot_Audit_BTL2
-- Phụ thuộc bảng cha (cần tạo trước):
--   GIA_SU(MaNguoiDung), HOC_VIEN(MaNguoiDung), NGON_NGU(MaNgonNgu),
--   GIA_SU_DAY_NGON_NGU(MaGiaSu, MaNgonNgu)
-- ============================================================================
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

-- ----------------------------------------------------------------------------
-- B09: GOI_CHAO_BAN
-- Lưu ý chốt 30/11 (F03 & F06):
-- 1) MoTa đặt NOT NULL + CHECK không rỗng/toàn khoảng trắng (theo SUB1 tr. 22).
-- 2) Thêm FK ghép (MaGiaSu, MaNgonNgu) -> GIA_SU_DAY_NGON_NGU đảm bảo gia sư
--    có nhận dạy ngôn ngữ của gói ngay tại tầng DDL.
-- ----------------------------------------------------------------------------
CREATE TABLE dbo.GOI_CHAO_BAN (
    MaGoi          VARCHAR(20)   NOT NULL,
    TenGoi         NVARCHAR(150) NOT NULL,
    MoTa           NVARCHAR(500) NOT NULL,
    SoBuoi         INT           NOT NULL,
    TongHocPhi     DECIMAL(12,0) NOT NULL,
    SoNgaySuDung   INT           NOT NULL,
    TrangThaiMoBan NVARCHAR(20)  NOT NULL,
    MaGiaSu        VARCHAR(20)   NOT NULL,
    MaNgonNgu      VARCHAR(20)   NOT NULL,

    CONSTRAINT PK_GoiChaoBan PRIMARY KEY (MaGoi),
    CONSTRAINT FK_GoiChaoBan_GiaSu
        FOREIGN KEY (MaGiaSu) REFERENCES dbo.GIA_SU(MaNguoiDung),
    CONSTRAINT FK_GoiChaoBan_NgonNgu
        FOREIGN KEY (MaNgonNgu) REFERENCES dbo.NGON_NGU(MaNgonNgu),
    CONSTRAINT FK_GoiChaoBan_GiaSuDayNgonNgu
        FOREIGN KEY (MaGiaSu, MaNgonNgu) REFERENCES dbo.GIA_SU_DAY_NGON_NGU(MaGiaSu, MaNgonNgu),

    CONSTRAINT CK_GoiChaoBan_TenGoi
        CHECK (LEN(LTRIM(RTRIM(TenGoi))) > 0),
    CONSTRAINT CK_GoiChaoBan_MoTa
        CHECK (LEN(LTRIM(RTRIM(MoTa))) > 0),
    CONSTRAINT CK_GoiChaoBan_SoBuoi
        CHECK (SoBuoi > 0),
    CONSTRAINT CK_GoiChaoBan_TongHocPhi
        CHECK (TongHocPhi >= 0),
    CONSTRAINT CK_GoiChaoBan_SoNgaySuDung
        CHECK (SoNgaySuDung > 0),
    CONSTRAINT CK_GoiChaoBan_TrangThaiMoBan
        CHECK (TrangThaiMoBan IN (N'DangMo', N'TamNgung', N'NgungBan'))
);
GO

-- Mỗi gia sư không có hai gói đang mở bán trùng tên
CREATE UNIQUE INDEX UQ_GoiChaoBan_GiaSu_TenGoi_DangMo
    ON dbo.GOI_CHAO_BAN(MaGiaSu, TenGoi)
    WHERE TrangThaiMoBan = N'DangMo';
GO

-- ----------------------------------------------------------------------------
-- B10: GOI_DA_MUA
-- Lưu ý giải trình BTL2:
-- 1) Bổ sung 1 cột dẫn xuất vật lý SoBuoiDaTieuHao (DEFAULT 0) phục vụ Trigger 2.2.2.
--    Số buổi có thể đặt thêm được tính động lúc đọc/đặt để tránh sai lệch khi gói hết hạn.
-- 2) Phương án 1B (chốt 29/11): Thêm UNIQUE(MaGoiDaMua, MaHocVien) làm đích cho FK ghép từ BUOI_HOC
--    nhằm cưỡng chế đúng chủ gói ngay tại tầng DDL (không phải candidate key mới).
-- 3) Chốt 30/11 (K09): Khi TrangThaiThanhToan = 'DaThanhToan' bắt buộc có ThoiDiemHetHanHienHanh.
-- ----------------------------------------------------------------------------
CREATE TABLE dbo.GOI_DA_MUA (
    MaGoiDaMua             VARCHAR(20)   NOT NULL,
    TenGoiDaChot           NVARCHAR(150) NOT NULL,
    GiaDaChot              DECIMAL(12,0) NOT NULL,
    SoBuoiDaMua            INT           NOT NULL,
    SoNgaySuDungDaChot     INT           NOT NULL,
    ThoiDiemMua            DATETIME2(0)  NOT NULL CONSTRAINT DF_GoiDaMua_ThoiDiemMua DEFAULT SYSUTCDATETIME(),
    TrangThaiThanhToan     NVARCHAR(20)  NOT NULL,
    ThoiDiemHetHanHienHanh DATETIME2(0)  NULL,
    SoBuoiDaTieuHao        INT           NOT NULL CONSTRAINT DF_GoiDaMua_SoBuoiDaTieuHao DEFAULT 0,
    MaHocVien              VARCHAR(20)   NOT NULL,
    MaGoi                  VARCHAR(20)   NOT NULL,

    CONSTRAINT PK_GoiDaMua PRIMARY KEY (MaGoiDaMua),
    CONSTRAINT UQ_GoiDaMua_MaGoiDaMua_MaHocVien UNIQUE (MaGoiDaMua, MaHocVien),
    CONSTRAINT FK_GoiDaMua_HocVien
        FOREIGN KEY (MaHocVien) REFERENCES dbo.HOC_VIEN(MaNguoiDung),
    CONSTRAINT FK_GoiDaMua_GoiChaoBan
        FOREIGN KEY (MaGoi) REFERENCES dbo.GOI_CHAO_BAN(MaGoi),

    CONSTRAINT CK_GoiDaMua_TenGoiDaChot
        CHECK (LEN(LTRIM(RTRIM(TenGoiDaChot))) > 0),
    CONSTRAINT CK_GoiDaMua_GiaDaChot
        CHECK (GiaDaChot >= 0),
    CONSTRAINT CK_GoiDaMua_SoBuoiDaMua
        CHECK (SoBuoiDaMua > 0),
    CONSTRAINT CK_GoiDaMua_SoNgaySuDungDaChot
        CHECK (SoNgaySuDungDaChot > 0),
    CONSTRAINT CK_GoiDaMua_TrangThaiThanhToan
        CHECK (TrangThaiThanhToan IN (N'ChoThanhToan', N'DaThanhToan', N'Huy')),
    CONSTRAINT CK_GoiDaMua_SoBuoiDaTieuHao
        CHECK (SoBuoiDaTieuHao >= 0 AND SoBuoiDaTieuHao <= SoBuoiDaMua),
    CONSTRAINT CK_GoiDaMua_ThoiDiemHetHan
        CHECK (ThoiDiemHetHanHienHanh IS NULL OR ThoiDiemHetHanHienHanh >= ThoiDiemMua),
    CONSTRAINT CK_GoiDaMua_DaThanhToanCoHan
        CHECK (TrangThaiThanhToan <> N'DaThanhToan' OR ThoiDiemHetHanHienHanh IS NOT NULL)
);
GO

-- ----------------------------------------------------------------------------
-- B11: GIAO_DICH
-- ----------------------------------------------------------------------------
CREATE TABLE dbo.GIAO_DICH (
    MaGiaoDich                VARCHAR(20)   NOT NULL,
    MaThamChieuBenThanhToan   VARCHAR(50)   NULL,
    PhuongThucThanhToan       NVARCHAR(30)  NOT NULL,
    SoTien                    DECIMAL(12,0) NOT NULL,
    ThoiDiemTao               DATETIME2(0)  NOT NULL CONSTRAINT DF_GiaoDich_ThoiDiemTao DEFAULT SYSUTCDATETIME(),
    ThoiDiemCoKetQua          DATETIME2(0)  NULL,
    TrangThaiGiaoDich         NVARCHAR(20)  NOT NULL,
    MaGoiDaMua                VARCHAR(20)   NOT NULL,

    CONSTRAINT PK_GiaoDich PRIMARY KEY (MaGiaoDich),
    CONSTRAINT FK_GiaoDich_GoiDaMua
        FOREIGN KEY (MaGoiDaMua) REFERENCES dbo.GOI_DA_MUA(MaGoiDaMua),

    CONSTRAINT CK_GiaoDich_PhuongThuc
        CHECK (PhuongThucThanhToan IN (N'ChuyenKhoan', N'TheQuocTe', N'ViMoMo', N'VNPay', N'ZaloPay')),
    CONSTRAINT CK_GiaoDich_SoTien
        CHECK (SoTien >= 0),
    CONSTRAINT CK_GiaoDich_TrangThai
        CHECK (TrangThaiGiaoDich IN (N'DangXuLy', N'ThanhCong', N'ThatBai')),
    CONSTRAINT CK_GiaoDich_ThoiDiemKetQua
        CHECK (ThoiDiemCoKetQua IS NULL OR ThoiDiemCoKetQua >= ThoiDiemTao),
    CONSTRAINT CK_GiaoDich_ThanhCongCoKetQua
        CHECK (TrangThaiGiaoDich <> N'ThanhCong' OR ThoiDiemCoKetQua IS NOT NULL)
);
GO

-- RB16: Mỗi gói đã mua chỉ có tối đa một giao dịch thành công
CREATE UNIQUE INDEX UQ_GiaoDich_ThanhCong_MoiGoi
    ON dbo.GIAO_DICH(MaGoiDaMua)
    WHERE TrangThaiGiaoDich = N'ThanhCong';
GO
