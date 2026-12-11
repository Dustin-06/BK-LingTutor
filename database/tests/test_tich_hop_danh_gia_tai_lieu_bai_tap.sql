-- Chạy từ thư mục gốc repo bằng sqlcmd, dùng -b -I.
-- Truyền tên database thử nghiệm mới qua -v IntegrationTestDb=lingtutor_test_tai_lieu_01.
-- Bảng cha tối thiểu phục vụ kiểm thử phần Vinh. DDL và seed B09–B11 là script thật của nhóm.
SET NOCOUNT ON;
IF N'$(IntegrationTestDb)' NOT LIKE N'lingtutor[_]test[_]tai[_]lieu[_]%'
   OR DB_ID(N'$(IntegrationTestDb)') IS NOT NULL
    THROW 51900, N'Chọn database mới với tiền tố lingtutor_test_tai_lieu_.', 1;

DECLARE @Lenh NVARCHAR(300) = N'CREATE DATABASE ' + QUOTENAME(N'$(IntegrationTestDb)');
EXEC sys.sp_executesql @Lenh;
GO
USE [$(IntegrationTestDb)];
GO
CREATE TABLE dbo.NGUOI_DUNG (
    MaNguoiDung VARCHAR(20) NOT NULL PRIMARY KEY,
    Ho NVARCHAR(50), TenDem NVARCHAR(100), Ten NVARCHAR(50),
    TrangThaiTaiKhoan NVARCHAR(20) NOT NULL DEFAULT N'DangHoatDong'
);
CREATE TABLE dbo.HOC_VIEN (MaNguoiDung VARCHAR(20) NOT NULL PRIMARY KEY REFERENCES dbo.NGUOI_DUNG(MaNguoiDung));
CREATE TABLE dbo.GIA_SU (MaNguoiDung VARCHAR(20) NOT NULL PRIMARY KEY REFERENCES dbo.NGUOI_DUNG(MaNguoiDung));
CREATE TABLE dbo.NGON_NGU (MaNgonNgu VARCHAR(20) NOT NULL PRIMARY KEY, TenNgonNgu NVARCHAR(100));
CREATE TABLE dbo.GIA_SU_DAY_NGON_NGU (
    MaGiaSu VARCHAR(20) NOT NULL REFERENCES dbo.GIA_SU(MaNguoiDung),
    MaNgonNgu VARCHAR(20) NOT NULL REFERENCES dbo.NGON_NGU(MaNgonNgu),
    PRIMARY KEY (MaGiaSu, MaNgonNgu)
);
CREATE TABLE dbo.KHUNG_GIO_RANH (
    MaKhungGio VARCHAR(20) NOT NULL PRIMARY KEY,
    MaGiaSu VARCHAR(20) NOT NULL REFERENCES dbo.GIA_SU(MaNguoiDung),
    ThoiDiemBatDau DATETIME2(0) NOT NULL
);
CREATE TABLE dbo.LO_TRINH (
    MaLoTrinh VARCHAR(20) NOT NULL PRIMARY KEY,
    MaGiaSu VARCHAR(20) NOT NULL REFERENCES dbo.GIA_SU(MaNguoiDung),
    NgayTao DATETIME2(0) NOT NULL
);
CREATE TABLE dbo.MUC_HOC (
    MaLoTrinh VARCHAR(20) NOT NULL REFERENCES dbo.LO_TRINH(MaLoTrinh),
    SoThuTuDinhDanh INT NOT NULL,
    PRIMARY KEY (MaLoTrinh, SoThuTuDinhDanh)
);
GO
:r ./database/b09_b11_ddl_goi_va_giao_dich.sql
CREATE TABLE dbo.BUOI_HOC (
    MaBuoiHoc VARCHAR(20) NOT NULL PRIMARY KEY,
    MaHocVien VARCHAR(20) NOT NULL REFERENCES dbo.HOC_VIEN(MaNguoiDung),
    MaKhungGio VARCHAR(20) NOT NULL REFERENCES dbo.KHUNG_GIO_RANH(MaKhungGio),
    MaGoiDaMua VARCHAR(20) NULL REFERENCES dbo.GOI_DA_MUA(MaGoiDaMua),
    LoaiBuoiHoc NVARCHAR(20) NOT NULL,
    TrangThaiBuoiHoc NVARCHAR(20) NOT NULL
);
GO
ALTER TABLE dbo.BUOI_HOC ADD CONSTRAINT FK_Test_BuoiHoc_DungChuGoi
    FOREIGN KEY (MaGoiDaMua, MaHocVien) REFERENCES dbo.GOI_DA_MUA(MaGoiDaMua, MaHocVien);
GO
:r ./database/b14_b19_b22_ddl_danh_gia_tai_lieu_bai_tap.sql
-- Kiểm tra cả trên máy chủ đặt múi giờ UTC, nơi giờ local và UTC có thể trùng nhau.
IF EXISTS (
    SELECT 1
    FROM (VALUES
        ('dbo.DANH_GIA', 'ThoiDiemTao'),
        ('dbo.TAI_LIEU', 'ThoiDiemTaiLen'),
        ('dbo.CHIA_SE_TAI_LIEU', 'ThoiDiemChiaSe'),
        ('dbo.LAN_NOP', 'ThoiDiemNop')
    ) AS cot(Bang, TenCot)
    WHERE NOT EXISTS (
        SELECT 1 FROM sys.columns AS c
        WHERE c.object_id = OBJECT_ID(cot.Bang) AND c.name = cot.TenCot
          AND LOWER(OBJECT_DEFINITION(c.default_object_id)) LIKE '%sysutcdatetime()%'
    )
)
    THROW 51936, N'Có cột thời điểm của phân hệ tài liệu thiếu default SYSUTCDATETIME().', 1;
GO
:r ./database/b14_b19_b22_trg_danh_gia_tai_lieu_bai_tap.sql
:r ./database/05_trg_cap_nhat_so_buoi_tieu_hao.sql
:r ./database/04d_trg_goi_va_sp_thanh_toan.sql
:r ./database/03_sp_crud_goi_chao_ban.sql
INSERT dbo.NGUOI_DUNG (MaNguoiDung)
VALUES ('ND001'),('ND002'),('ND003'),('ND004'),('ND005'),('ND006'),('ND007'),('ND008');
INSERT dbo.HOC_VIEN (MaNguoiDung) VALUES ('ND001'),('ND006'),('ND007'),('ND008');
INSERT dbo.GIA_SU (MaNguoiDung) VALUES ('ND002'),('ND003'),('ND004'),('ND005');
INSERT dbo.NGON_NGU (MaNgonNgu) VALUES ('NN01'),('NN02'),('NN03'),('NN04'),('NN05');
INSERT dbo.GIA_SU_DAY_NGON_NGU (MaGiaSu, MaNgonNgu)
VALUES ('ND002','NN01'),('ND002','NN02'),('ND003','NN01'),
       ('ND004','NN03'),('ND004','NN04'),('ND005','NN05');
INSERT dbo.KHUNG_GIO_RANH (MaKhungGio, MaGiaSu, ThoiDiemBatDau)
-- 19:00 giờ Việt Nam là 12:00 UTC.
VALUES
('TEST-KH-01','ND002','20261123 12:00:00'),('TEST-KH-02','ND002','20261124 12:00:00'),
('TEST-KH-03','ND002','20261125 12:00:00'),('TEST-KH-04','ND003','20261126 12:00:00');
INSERT dbo.LO_TRINH (MaLoTrinh, MaGiaSu, NgayTao)
-- 00:00 ngày 06/11 và 07/11 giờ Việt Nam, lưu theo UTC.
VALUES ('LT001','ND002','20261105 17:00:00'),('LT002','ND003','20261106 17:00:00');
INSERT dbo.MUC_HOC (MaLoTrinh, SoThuTuDinhDanh)
VALUES ('LT001',1),('LT001',2),('LT001',3),('LT002',1),('LT002',2);
GO
:r ./database/b09_b11_du_lieu_mau_goi_va_giao_dich.sql
INSERT dbo.BUOI_HOC (MaBuoiHoc, MaHocVien, MaKhungGio, MaGoiDaMua, LoaiBuoiHoc, TrangThaiBuoiHoc)
VALUES
('TEST-BH-01','ND001','TEST-KH-01','GDM001',N'HocChinhThuc',N'HoanThanh'),
('TEST-BH-02','ND006','TEST-KH-02','GDM002',N'HocChinhThuc',N'HoanThanh'),
('TEST-BH-03','ND007','TEST-KH-03','GDM003',N'HocChinhThuc',N'HoanThanh'),
('TEST-BH-04','ND006','TEST-KH-04','GDM004',N'HocChinhThuc',N'HoanThanh');
GO
:r ./database/b14_b19_b22_du_lieu_mau_danh_gia_tai_lieu_bai_tap.sql
:r ./database/tests/test_quyen_chia_se_va_lan_nop.sql
IF NOT EXISTS (SELECT 1 FROM dbo.DANH_GIA WHERE MaBuoiHoc = 'TEST-BH-01' AND ThoiDiemTao = '20261123 12:55:00')
   OR NOT EXISTS (SELECT 1 FROM dbo.BAI_TAP_DUOC_GIAO WHERE MaBaiTap = 'BT-V01' AND NgayGiao = '20261106 17:00:00')
    THROW 51937, N'Dữ liệu mẫu tài liệu và bài tập tính sai thời điểm UTC từ khung giờ hoặc lộ trình.', 1;
PRINT N'UTC đạt cho 4 default và thời điểm seed lấy từ B08/B15.';
GO
:r ./database/b14_b19_b22_demo_danh_gia_tai_lieu_bai_tap.sql
IF (SELECT COUNT(*) FROM dbo.DANH_GIA) <> 8
   OR (SELECT COUNT(*) FROM dbo.TAI_LIEU) <> 5
   OR (SELECT COUNT(*) FROM dbo.CHIA_SE_TAI_LIEU) <> 5
   OR (SELECT COUNT(*) FROM dbo.BAI_TAP_DUOC_GIAO) <> 5
   OR (SELECT COUNT(*) FROM dbo.LAN_NOP) <> 6
    THROW 51920, N'Dữ liệu mẫu tài liệu và bài tập: số dòng không đúng với ca kiểm thử.', 1;
PRINT N'Dữ liệu mẫu tài liệu và bài tập: 8 đánh giá, 5 tài liệu, 5 chia sẻ, 5 bài tập, 6 lần nộp.';

BEGIN TRY
    INSERT dbo.CHIA_SE_TAI_LIEU (MaTaiLieu, MaLoTrinh, SoThuTuDinhDanh)
    VALUES ('TL-V01','LT002',1);
    THROW 51921, N'RB13 cho phép chia sẻ vào lộ trình của gia sư khác.', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 51013 THROW;
END CATCH;

BEGIN TRY
    INSERT dbo.LAN_NOP (MaBaiTap, SoThuTuLanNop, ThoiDiemNop, NoiDungTraLoi)
    SELECT MaBaiTap, 3, NgayGiao, N'Lượt nộp thứ ba.'
    FROM dbo.BAI_TAP_DUOC_GIAO WHERE MaBaiTap = 'BT-V02';
    THROW 51922, N'RB14 cho phép vượt số lần nộp.', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 51014 THROW;
END CATCH;

BEGIN TRY
    INSERT dbo.LAN_NOP (MaBaiTap, SoThuTuLanNop, ThoiDiemNop, NoiDungTraLoi)
    SELECT MaBaiTap, 2, DATEADD(SECOND, 1, HanNop), N'Bài nộp trễ.'
    FROM dbo.BAI_TAP_DUOC_GIAO WHERE MaBaiTap = 'BT-V03';
    THROW 51923, N'RB14 cho phép nộp quá hạn.', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 51014 THROW;
END CATCH;

UPDATE dbo.BAI_TAP_DUOC_GIAO SET TrangThaiBaiTap = N'DaDong' WHERE MaBaiTap = 'BT-V03';
UPDATE dbo.LAN_NOP SET DiemSo = 8, ThoiDiemPhanHoi = DATEADD(DAY, 1, ThoiDiemNop)
WHERE MaBaiTap = 'BT-V03' AND SoThuTuLanNop = 1;
IF NOT EXISTS (SELECT 1 FROM dbo.LAN_NOP WHERE MaBaiTap = 'BT-V03' AND DiemSo = 8)
    THROW 51924, N'Không lưu được điểm khi chấm bài đã đóng.', 1;

BEGIN TRY
    INSERT dbo.LAN_NOP (MaBaiTap, SoThuTuLanNop, ThoiDiemNop)
    SELECT MaBaiTap, 2, NgayGiao FROM dbo.BAI_TAP_DUOC_GIAO WHERE MaBaiTap = 'BT-V03';
    THROW 51925, N'RB14 nhận bài mới khi bài tập đóng.', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 51014 THROW;
END CATCH;

BEGIN TRY
    UPDATE dbo.LAN_NOP SET ThoiDiemPhanHoi = NULL WHERE MaBaiTap = 'BT-V03';
    THROW 51926, N'RB15 nhận điểm mà thiếu thời điểm phản hồi.', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 547 THROW;
END CATCH;
PRINT N'RB13–RB15 đạt các ca kiểm thử.';
GO

INSERT dbo.GOI_DA_MUA
    (MaGoiDaMua, TenGoiDaChot, GiaDaChot, SoBuoiDaMua, SoNgaySuDungDaChot, TrangThaiThanhToan, MaHocVien, MaGoi)
VALUES
    ('TEST-GDM-A',N'Gói test A',100000,2,30,N'ChoThanhToan','ND001','GOI001'),
    ('TEST-GDM-B',N'Gói test B',100000,2,30,N'ChoThanhToan','ND001','GOI001');
EXEC dbo.sp_XacNhanThanhToanGoi 'TEST-GD-A','TEST-GDM-A',N'VNPay',N'100000';
EXEC dbo.sp_XacNhanThanhToanGoi 'TEST-GD-B','TEST-GDM-B',N'VNPay',N'100000';

BEGIN TRY
    INSERT dbo.BUOI_HOC (MaBuoiHoc, MaHocVien, MaKhungGio, MaGoiDaMua, LoaiBuoiHoc, TrangThaiBuoiHoc)
    VALUES ('TEST-BH-SAI', 'ND006', 'TEST-KH-01', 'TEST-GDM-A', N'HocChinhThuc', N'DaDat');
    THROW 51927, N'1B nhận buổi có gói của người khác.', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 547 THROW;
END CATCH;

INSERT dbo.BUOI_HOC (MaBuoiHoc, MaHocVien, MaKhungGio, MaGoiDaMua, LoaiBuoiHoc, TrangThaiBuoiHoc)
VALUES
('TEST-BH-A1','ND001','TEST-KH-01','TEST-GDM-A',N'HocChinhThuc',N'HoanThanh'),
('TEST-BH-A2','ND001','TEST-KH-02','TEST-GDM-A',N'HocChinhThuc',N'DaDat'),
('TEST-BH-B1','ND001','TEST-KH-03','TEST-GDM-B',N'HocChinhThuc',N'DaHuyHVMuon'),
('TEST-BH-THU','ND006','TEST-KH-04',NULL,N'HocThu',N'HoanThanh');

IF (SELECT SUM(SoBuoiDaTieuHao) FROM dbo.GOI_DA_MUA WHERE MaGoiDaMua IN ('TEST-GDM-A','TEST-GDM-B')) <> 2
    THROW 51928, N'F11: đếm sai sau INSERT nhiều dòng.', 1;

BEGIN TRY
    INSERT dbo.DANH_GIA (MaDanhGia, DiemDanhGia, MaBuoiHoc, MaNguoiViet)
    VALUES ('TEST-DG-CHUAHOC', 5, 'TEST-BH-A2', 'ND001');
    THROW 51934, N'RB10 cho phép đánh giá khi buổi chưa hoàn thành.', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 51010 THROW;
END CATCH;

UPDATE dbo.NGUOI_DUNG SET TrangThaiTaiKhoan = N'BiKhoa' WHERE MaNguoiDung = 'ND001';
BEGIN TRY
    INSERT dbo.DANH_GIA (MaDanhGia, DiemDanhGia, MaBuoiHoc, MaNguoiViet)
    VALUES ('TEST-DG-BIKHOA', 5, 'TEST-BH-A1', 'ND001');
    THROW 51935, N'RB17 cho tài khoản bị khóa viết đánh giá mới.', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 51017 THROW;
END CATCH;
UPDATE dbo.NGUOI_DUNG SET TrangThaiTaiKhoan = N'DangHoatDong' WHERE MaNguoiDung = 'ND001';

UPDATE dbo.BUOI_HOC SET TrangThaiBuoiHoc = N'HoanThanh' WHERE MaBuoiHoc = 'TEST-BH-A2';
IF (SELECT SoBuoiDaTieuHao FROM dbo.GOI_DA_MUA WHERE MaGoiDaMua = 'TEST-GDM-A') <> 2
    THROW 51929, N'F11: buổi chuyển sang HoanThanh chưa được tính.', 1;

UPDATE dbo.BUOI_HOC SET MaGoiDaMua = 'TEST-GDM-B' WHERE MaBuoiHoc = 'TEST-BH-A2';
IF (SELECT SoBuoiDaTieuHao FROM dbo.GOI_DA_MUA WHERE MaGoiDaMua = 'TEST-GDM-A') <> 1
   OR (SELECT SoBuoiDaTieuHao FROM dbo.GOI_DA_MUA WHERE MaGoiDaMua = 'TEST-GDM-B') <> 2
    THROW 51930, N'F11: thay mã gói không cập nhật cả gói cũ và mới.', 1;

DELETE FROM dbo.BUOI_HOC WHERE MaBuoiHoc IN ('TEST-BH-A2', 'TEST-BH-B1');
IF (SELECT SoBuoiDaTieuHao FROM dbo.GOI_DA_MUA WHERE MaGoiDaMua = 'TEST-GDM-B') <> 0
    THROW 51931, N'F11: bộ đếm không về 0 sau khi xóa hết.', 1;

BEGIN TRY
    INSERT dbo.BUOI_HOC (MaBuoiHoc, MaHocVien, MaKhungGio, MaGoiDaMua, LoaiBuoiHoc, TrangThaiBuoiHoc)
    VALUES ('TEST-BH-LOI-A','ND001','TEST-KH-02','TEST-GDM-A',N'HocChinhThuc',N'HocVienVangMat'),
           ('TEST-BH-LOI-B','ND001','TEST-KH-03','TEST-GDM-A',N'HocChinhThuc',N'HoanThanh');
    THROW 51932, N'F11: cho phép tiêu hao quá số buổi đã mua.', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 51022 THROW;
END CATCH;
IF EXISTS (SELECT 1 FROM dbo.BUOI_HOC WHERE MaBuoiHoc IN ('TEST-BH-LOI-A','TEST-BH-LOI-B'))
   OR (SELECT SoBuoiDaTieuHao FROM dbo.GOI_DA_MUA WHERE MaGoiDaMua = 'TEST-GDM-A') <> 1
    THROW 51933, N'F11: dữ liệu bị ghi dù lệnh vượt số buổi.', 1;

PRINT N'1B và F11 đạt: thêm/sửa/xóa nhiều dòng, chuyển gói và chặn vượt số buổi.';
GO
