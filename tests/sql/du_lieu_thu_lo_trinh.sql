-- Chỉ hai bảng cha LO_TRINH/MUC_HOC chưa có DDL thật trên các nhánh đã nhận.
-- Các bảng tài khoản/vai trò/ngôn ngữ phải dùng nguyên DDL và seed của Duy.
-- KHÔNG ghép fixture vào DDL hoặc báo cáo như đã nghiệm thu 22 bảng.
CREATE TABLE dbo.LO_TRINH (
    MaLoTrinh VARCHAR(20) NOT NULL PRIMARY KEY, TenLoTrinh NVARCHAR(150) NOT NULL,
    MaGiaSu VARCHAR(20) NOT NULL DEFAULT 'ND002' REFERENCES dbo.GIA_SU(MaNguoiDung),
    MaHocVien VARCHAR(20) NOT NULL DEFAULT 'ND001' REFERENCES dbo.HOC_VIEN(MaNguoiDung),
    NgayTao datetime2(0) NOT NULL DEFAULT '2026-11-01T00:00:00'
);
INSERT dbo.LO_TRINH (MaLoTrinh,TenLoTrinh) VALUES
('LT001',N'Luyện giao tiếp cơ bản'), ('LT002',N'Luyện IELTS Writing'),
('LT003',N'Tiếng Nhật N4'), ('LT004',N'Tiếng Hàn sơ cấp'), ('LT005',N'Tiếng Pháp A2');
GO
CREATE TABLE dbo.MUC_HOC (
    MaLoTrinh VARCHAR(20) NOT NULL REFERENCES dbo.LO_TRINH(MaLoTrinh),
    SoThuTuDinhDanh INT NOT NULL,
    PRIMARY KEY (MaLoTrinh,SoThuTuDinhDanh)
);
INSERT dbo.MUC_HOC VALUES ('LT001',1),('LT002',1),('LT003',1),('LT004',1),('LT005',1);
GO
