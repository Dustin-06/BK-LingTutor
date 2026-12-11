# Bảo vệ thao tác mới, vẫn giữ khả năng xử lý lịch sử sau khi khóa tài khoản.
Test-Sql 'B01 thật bật CHECK trạng thái tài khoản và không bỏ qua dữ liệu cũ' @'
IF NOT EXISTS(SELECT 1 FROM sys.check_constraints
 WHERE parent_object_id=OBJECT_ID('dbo.NGUOI_DUNG')
 AND name='CK_NguoiDung_TrangThaiTaiKhoan' AND is_disabled=0 AND is_not_trusted=0)
 THROW 51999,'Thieu CHECK B01 that',1;
'@
Test-Sql 'B01 thật từ chối tên trạng thái sai NgungHoatDong trước RB17' @'
BEGIN TRAN;
UPDATE dbo.NGUOI_DUNG SET TrangThaiTaiKhoan=N'NgungHoatDong' WHERE MaNguoiDung='ND006';
ROLLBACK;
'@ 547 'CK_NguoiDung_TrangThaiTaiKhoan'
foreach($state in @('BiKhoa','NgungSuDung')) {
    Test-Sql "RB17 học viên $state không đặt buổi mới" @"
BEGIN TRAN;
INSERT dbo.KHUNG_GIO_RANH VALUES ('R17_BOOK',DATEADD(DAY,52,SYSUTCDATETIME()),'ND005');
UPDATE dbo.NGUOI_DUNG SET TrangThaiTaiKhoan=N'$state' WHERE MaNguoiDung='ND006';
INSERT dbo.BUOI_HOC(URLPhongHoc,MaBuoiHoc,LoaiBuoiHoc,TrangThaiBuoiHoc,MaHocVien,MaKhungGio)
 VALUES(N'https://example.org/room/test','R17_BOOK',N'HocThu',N'DaDat','ND006','R17_BOOK');
ROLLBACK;
"@ 51019
    Test-Sql "RB17 không đặt vào khung của gia sư $state" @"
BEGIN TRAN;
INSERT dbo.KHUNG_GIO_RANH VALUES ('R17_TUTOR',DATEADD(DAY,53,SYSUTCDATETIME()),'ND005');
UPDATE dbo.NGUOI_DUNG SET TrangThaiTaiKhoan=N'$state' WHERE MaNguoiDung='ND005';
INSERT dbo.BUOI_HOC(URLPhongHoc,MaBuoiHoc,LoaiBuoiHoc,TrangThaiBuoiHoc,MaHocVien,MaKhungGio)
 VALUES(N'https://example.org/room/test','R17_TUTOR',N'HocThu',N'DaDat','ND006','R17_TUTOR');
ROLLBACK;
"@ 51019
    Test-Sql "RB17 gia sư $state không công bố khung mới" @"
BEGIN TRAN;
UPDATE dbo.NGUOI_DUNG SET TrangThaiTaiKhoan=N'$state' WHERE MaNguoiDung='ND005';
INSERT dbo.KHUNG_GIO_RANH VALUES ('R17_NEW',DATEADD(DAY,54,SYSUTCDATETIME()),'ND005');
ROLLBACK;
"@ 51019
}
Test-Sql 'RB17 học viên NgungSuDung có sẵn trong seed Duy bị chặn đặt mới' @'
BEGIN TRAN;
INSERT dbo.KHUNG_GIO_RANH VALUES ('R17_SEED_HV',DATEADD(DAY,51,SYSUTCDATETIME()),'ND005');
INSERT dbo.BUOI_HOC(URLPhongHoc,MaBuoiHoc,LoaiBuoiHoc,TrangThaiBuoiHoc,MaHocVien,MaKhungGio)
 VALUES (N'https://example.org/room/test','R17_SEED_HV',N'HocThu',N'DaDat','ND010','R17_SEED_HV');
ROLLBACK;
'@ 51019
foreach($tutor in @('ND009','ND010')) {
    Test-Sql "RB17 gia sư $tutor khóa hoặc ngừng sử dụng sẵn trong seed Duy bị chặn" @"
BEGIN TRAN;
INSERT dbo.KHUNG_GIO_RANH VALUES ('R17_SEED_GS',DATEADD(DAY,51,SYSUTCDATETIME()),'$tutor');
ROLLBACK;
"@ 51019
}
Test-Sql 'RB17 UPDATE đổi giờ khung cũng kiểm tài khoản gia sư' @'
BEGIN TRAN;
INSERT dbo.KHUNG_GIO_RANH VALUES ('R17_UPDATE',DATEADD(DAY,55,SYSUTCDATETIME()),'ND005');
UPDATE dbo.NGUOI_DUNG SET TrangThaiTaiKhoan=N'BiKhoa' WHERE MaNguoiDung='ND005';
UPDATE dbo.KHUNG_GIO_RANH SET ThoiDiemBatDau=DATEADD(HOUR,2,ThoiDiemBatDau) WHERE MaKhungGio='R17_UPDATE';
ROLLBACK;
'@ 51019
Test-Sql 'RB17 INSERT nhiều buổi có học viên khóa thì hủy cả lệnh' @'
BEGIN TRAN;
DECLARE @t datetime2(0)=DATEADD(DAY,56,SYSUTCDATETIME());
INSERT dbo.KHUNG_GIO_RANH VALUES ('R17_M1',@t,'ND005'),('R17_M2',DATEADD(HOUR,2,@t),'ND005');
UPDATE dbo.NGUOI_DUNG SET TrangThaiTaiKhoan=N'BiKhoa' WHERE MaNguoiDung='ND006';
INSERT dbo.BUOI_HOC(URLPhongHoc,MaBuoiHoc,LoaiBuoiHoc,TrangThaiBuoiHoc,MaHocVien,MaKhungGio) VALUES
 (N'https://example.org/room/test','R17_M1',N'HocThu',N'DaDat','ND007','R17_M1'),(N'https://example.org/room/test','R17_M2',N'HocThu',N'DaDat','ND006','R17_M2');
ROLLBACK;
'@ 51019
Test-Sql 'RB17 không còn dòng dở dang sau lệnh nhiều buổi bị từ chối' @'
IF EXISTS(SELECT 1 FROM dbo.BUOI_HOC WHERE MaBuoiHoc LIKE 'R17%') THROW 51999,'Con dong dang do',1;
IF EXISTS(SELECT 1 FROM dbo.NGUOI_DUNG WHERE MaNguoiDung='ND006' AND TrangThaiTaiKhoan<>N'DangHoatDong')
 THROW 51999,'Trang thai tai khoan chua rollback',1;
'@
Test-Sql 'RB17 tài khoản hoạt động vẫn đặt và công bố bình thường' @'
BEGIN TRAN;
INSERT dbo.KHUNG_GIO_RANH VALUES ('R17_OK',DATEADD(DAY,57,SYSUTCDATETIME()),'ND005');
INSERT dbo.BUOI_HOC(URLPhongHoc,MaBuoiHoc,LoaiBuoiHoc,TrangThaiBuoiHoc,MaHocVien,MaKhungGio)
 VALUES(N'https://example.org/room/test','R17_OK',N'HocThu',N'DaDat','ND006','R17_OK');
ROLLBACK;
'@
Test-Sql 'RB17 khóa tài khoản không xóa lịch sử hoặc chặn sửa ghi chú' @'
BEGIN TRAN;
UPDATE dbo.NGUOI_DUNG SET TrangThaiTaiKhoan=N'BiKhoa' WHERE MaNguoiDung IN ('ND001','ND002');
UPDATE dbo.BUOI_HOC SET LyDoDoiHuy=N'Đối chiếu lịch sử' WHERE MaBuoiHoc='BH001';
IF NOT EXISTS(SELECT 1 FROM dbo.BUOI_HOC WHERE MaBuoiHoc='BH001') THROW 51999,'Mat lich su',1;
ROLLBACK;
'@
Test-Sql 'RB17 vẫn xác nhận kết quả buổi cũ khi học viên bị khóa sau khi đặt' @'
BEGIN TRAN;
UPDATE dbo.NGUOI_DUNG SET TrangThaiTaiKhoan=N'BiKhoa' WHERE MaNguoiDung='ND006';
UPDATE dbo.BUOI_HOC SET TrangThaiBuoiHoc=N'HoanThanh' WHERE MaBuoiHoc='BH008';
ROLLBACK;
'@
Test-Sql 'RB17 người bị khóa không tạo đề nghị đổi lịch qua SP' @'
BEGIN TRAN;
UPDATE dbo.NGUOI_DUNG SET TrangThaiTaiKhoan=N'BiKhoa' WHERE MaNguoiDung='ND001';
EXEC dbo.sp_TaoYeuCauDoiLich 'TC_MOVE','ND001','TC_OLD';
ROLLBACK;
'@ 51025
Test-Sql 'RB17 người bị khóa không duyệt đổi lịch qua SP' @'
BEGIN TRAN;
UPDATE dbo.NGUOI_DUNG SET TrangThaiTaiKhoan=N'BiKhoa' WHERE MaNguoiDung='ND002';
EXEC dbo.sp_DuyetYeuCauDoiLich 'BH014','ND002',1;
ROLLBACK;
'@ 51025
Test-Sql 'RB17 người NgungSuDung không tạo đề nghị đổi lịch qua SP' @'
BEGIN TRAN;
UPDATE dbo.NGUOI_DUNG SET TrangThaiTaiKhoan=N'NgungSuDung' WHERE MaNguoiDung='ND001';
EXEC dbo.sp_TaoYeuCauDoiLich 'TC_MOVE','ND001','TC_OLD';
ROLLBACK;
'@ 51025
Test-Sql 'RB17 người NgungSuDung không duyệt đổi lịch qua SP' @'
BEGIN TRAN;
UPDATE dbo.NGUOI_DUNG SET TrangThaiTaiKhoan=N'NgungSuDung' WHERE MaNguoiDung='ND002';
EXEC dbo.sp_DuyetYeuCauDoiLich 'BH014','ND002',1;
ROLLBACK;
'@ 51025
Test-Sql 'RB17 đổi lịch trực tiếp không bỏ qua tài khoản học viên khóa' @'
BEGIN TRAN;
UPDATE dbo.NGUOI_DUNG SET TrangThaiTaiKhoan=N'BiKhoa' WHERE MaNguoiDung='ND001';
UPDATE dbo.BUOI_HOC SET TrangThaiBuoiHoc=N'YeuCauDoiLich',MaKhungGioDeNghi='KG015',
 MaNguoiYeuCauDoi='ND001',ThoiDiemYeuCau=SYSUTCDATETIME() WHERE MaBuoiHoc='BH006';
ROLLBACK;
'@ 51019
