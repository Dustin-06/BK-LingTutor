# Được dot-source bởi run-sql-tests.ps1, chỉ tác động DB test mới của runner.
Test-Sql 'Tích hợp seed Vinh thật nhận đủ cặp đánh giá và mục học' @'
IF (SELECT COUNT(*) FROM dbo.DANH_GIA)<5 THROW 51999,'Thieu cap danh gia',1;
IF (SELECT COUNT(*) FROM dbo.TAI_LIEU)<5 THROW 51999,'Thieu tai lieu Vinh',1;
IF (SELECT COUNT(*) FROM dbo.LAN_NOP)<5 THROW 51999,'Thieu lan nop Vinh',1;
IF EXISTS(SELECT 1 FROM dbo.GOI_DA_MUA g WHERE g.SoBuoiDaTieuHao <>
 (SELECT COUNT(*) FROM dbo.BUOI_HOC b WHERE b.MaGoiDaMua=g.MaGoiDaMua
 AND b.LoaiBuoiHoc=N'HocChinhThuc' AND b.TrangThaiBuoiHoc IN(N'HoanThanh',N'DaHuyHVMuon',N'HocVienVangMat')))
 THROW 51999,'Bo dem Vinh khong khop',1;
'@
Test-Sql 'F05: INSERT B08 trực tiếp khác giờ bắt đầu nhưng giao nhau' @'
BEGIN TRAN;
INSERT dbo.KHUNG_GIO_RANH VALUES ('V_OV1',DATEADD(DAY,40,SYSUTCDATETIME()),'ND005');
INSERT dbo.KHUNG_GIO_RANH SELECT 'V_OV2',DATEADD(MINUTE,30,ThoiDiemBatDau),'ND005'
FROM dbo.KHUNG_GIO_RANH WHERE MaKhungGio='V_OV1';
ROLLBACK;
'@ 51016
Test-Sql 'F05: UPDATE khung chưa dùng thành giao nhau cũng bị chặn' @'
BEGIN TRAN;
INSERT dbo.KHUNG_GIO_RANH VALUES ('V_UP1',DATEADD(DAY,40,SYSUTCDATETIME()),'ND005'),
 ('V_UP2',DATEADD(HOUR,2,DATEADD(DAY,40,SYSUTCDATETIME())),'ND005');
UPDATE dbo.KHUNG_GIO_RANH SET ThoiDiemBatDau=DATEADD(MINUTE,30,
 (SELECT ThoiDiemBatDau FROM dbo.KHUNG_GIO_RANH WHERE MaKhungGio='V_UP1')) WHERE MaKhungGio='V_UP2';
ROLLBACK;
'@ 51016
Test-Sql 'F05: hai khung giao nhau trong một INSERT bị rollback toàn bộ' @'
BEGIN TRAN;
DECLARE @t datetime2(0)=DATEADD(DAY,41,SYSUTCDATETIME());
INSERT dbo.KHUNG_GIO_RANH VALUES ('V_M1',@t,'ND005'),('V_M2',DATEADD(MINUTE,49,@t),'ND005');
ROLLBACK;
'@ 51016
Test-Sql 'RB03 INSERT thiếu một giây so với 2 giờ bị chặn' @'
BEGIN TRAN;
INSERT dbo.KHUNG_GIO_RANH VALUES ('V_2H',DATEADD(SECOND,7199,SYSUTCDATETIME()),'ND005');
ROLLBACK;
'@ 51018
Test-Sql 'RB03 UPDATE giờ tương lai về gần hiện tại bị chặn' @'
BEGIN TRAN;
INSERT dbo.KHUNG_GIO_RANH VALUES ('V_2HU',DATEADD(DAY,44,SYSUTCDATETIME()),'ND005');
UPDATE dbo.KHUNG_GIO_RANH SET ThoiDiemBatDau=DATEADD(SECOND,7199,SYSUTCDATETIME()) WHERE MaKhungGio='V_2HU';
ROLLBACK;
'@ 51018
Test-Sql 'RB03 đổi gia sư của khung cũ cũng phải qua mốc 2 giờ' @'
BEGIN TRAN;
-- Khung này chưa được dùng nhưng đã ở quá khứ.
UPDATE dbo.KHUNG_GIO_RANH SET MaGiaSu='ND004' WHERE MaKhungGio='V_HIST';
ROLLBACK;
'@ 51018
Test-Sql 'RB03 khung dư 2 giờ được nhận, hai khung tiếp giáp hợp lệ' @'
BEGIN TRAN;
DECLARE @t datetime2(0)=DATEADD(HOUR,3,SYSUTCDATETIME());
INSERT dbo.KHUNG_GIO_RANH VALUES ('V_OK1',@t,'ND005'),('V_OK2',DATEADD(MINUTE,50,@t),'ND005');
ROLLBACK;
'@
# Thay đồng hồ trong nội dung trigger CHỈ ở DB test mới. Không thêm tham số
# hoặc cờ bỏ qua vào SQL vận hành. finally luôn cài lại bản dùng đồng hồ của kịch bản hiện hành.
$runtimePath = 'database/04b_trg_lich_hoc_khi_van_hanh.sql'
$runtimeSql = Get-Content -LiteralPath (Join-Path $repoRoot $runtimePath) -Raw -Encoding UTF8
$fixedClockSql = $runtimeSql.Replace('SYSUTCDATETIME()', "CONVERT(datetime2(7),'2090-01-01T00:00:00')")
try {
    foreach($batch in [regex]::Split($fixedClockSql,'(?im)^\s*GO\s*$')) {
        if(-not [string]::IsNullOrWhiteSpace($batch)){Invoke-Sql $batch}
    }
    Test-Sql 'RB03 trigger thật nhận khung bắt đầu đúng 2 giờ' @'
BEGIN TRAN;
INSERT dbo.KHUNG_GIO_RANH VALUES ('V_EXACT2H','2090-01-01T02:00:00','ND005');
ROLLBACK;
'@
    Test-Sql 'RB03 trigger thật chặn khung thiếu một giây so với 2 giờ' @'
BEGIN TRAN;
INSERT dbo.KHUNG_GIO_RANH VALUES ('V_LESS2H','2090-01-01T01:59:59','ND005');
ROLLBACK;
'@ 51018
} finally { Invoke-SqlFile $runtimePath }
Test-Sql 'Q05 không đổi giữa hai kết quả hủy/vắng của gia sư' @'
BEGIN TRAN;
UPDATE dbo.BUOI_HOC SET TrangThaiBuoiHoc=N'GiaSuVangMat' WHERE MaBuoiHoc='BH011';
ROLLBACK;
'@ 51010
Test-Sql 'F11: trigger Vinh tăng rồi về 0 khi xóa dòng cuối của gói test riêng' @'
BEGIN TRAN;
UPDATE dbo.GOI_DA_MUA SET TrangThaiThanhToan=N'DaThanhToan' WHERE MaGoiDaMua='GDM008';
INSERT dbo.BUOI_HOC(URLPhongHoc,MaBuoiHoc,ThoiDiemDat,LoaiBuoiHoc,TrangThaiBuoiHoc,MaHocVien,MaKhungGio,MaGoiDaMua)
 VALUES(N'https://example.org/room/test','V_COUNT','2026-11-01',N'HocChinhThuc',N'HoanThanh','ND001','KG004','GDM008');
IF (SELECT SoBuoiDaTieuHao FROM dbo.GOI_DA_MUA WHERE MaGoiDaMua='GDM008')<>1 THROW 51999,'Khong tang',1;
DELETE dbo.BUOI_HOC WHERE MaBuoiHoc='V_COUNT';
IF (SELECT SoBuoiDaTieuHao FROM dbo.GOI_DA_MUA WHERE MaGoiDaMua='GDM008')<>0 THROW 51999,'Khong ve 0',1;
ROLLBACK;
'@
Test-Sql 'F14 Vinh chặn người ngoài viết đánh giá' @'
BEGIN TRAN;
INSERT dbo.DANH_GIA(MaDanhGia,DiemDanhGia,MaBuoiHoc,MaNguoiViet) VALUES('V_WRONG',5,'BH001','ND008');
ROLLBACK;
'@ 51010
Test-Sql 'F14 Vinh chặn tài khoản khóa viết đánh giá mới' @'
BEGIN TRAN;
DELETE dbo.DANH_GIA WHERE MaBuoiHoc='BH001' AND MaNguoiViet='ND001';
UPDATE dbo.NGUOI_DUNG SET TrangThaiTaiKhoan=N'BiKhoa' WHERE MaNguoiDung='ND001';
INSERT dbo.DANH_GIA(MaDanhGia,DiemDanhGia,MaBuoiHoc,MaNguoiViet) VALUES('V_LOCKED',5,'BH001','ND001');
ROLLBACK;
'@ 51017

foreach($column in @('MaKhungGioDeNghi','MaNguoiYeuCauDoi','ThoiDiemYeuCau')) {
    Test-Sql "RB08 thiếu riêng $column trong yêu cầu đang chờ" "BEGIN TRAN; UPDATE dbo.BUOI_HOC SET $column=NULL WHERE MaBuoiHoc='BH014'; ROLLBACK;" 547 'CK_BuoiHoc_ThongTinDoiLich'
}
Test-Sql 'RB08 procedure nhận lý do NULL và từ chối đề nghị đúng bên' @'
BEGIN TRAN;
DECLARE @t datetime2(0)=DATEADD(DAY,48,SYSUTCDATETIME());
INSERT dbo.KHUNG_GIO_RANH VALUES ('V_REASON1',@t,'ND005'),('V_REASON2',DATEADD(HOUR,2,@t),'ND005');
INSERT dbo.BUOI_HOC(URLPhongHoc,MaBuoiHoc,LoaiBuoiHoc,TrangThaiBuoiHoc,MaHocVien,MaKhungGio)
 VALUES(N'https://example.org/room/test','V_REASON',N'HocThu',N'DaDat','ND006','V_REASON1');
EXEC dbo.sp_TaoYeuCauDoiLich 'V_REASON','ND006','V_REASON2';
IF NOT EXISTS(SELECT 1 FROM dbo.BUOI_HOC WHERE MaBuoiHoc='V_REASON' AND LyDoDoiHuy IS NULL)
 THROW 51999,'Ly do nullable sai',1;
EXEC dbo.sp_DuyetYeuCauDoiLich 'V_REASON','ND005',0;
IF NOT EXISTS(SELECT 1 FROM dbo.BUOI_HOC WHERE MaBuoiHoc='V_REASON' AND MaKhungGio='V_REASON1'
 AND TrangThaiBuoiHoc=N'DaDat' AND MaKhungGioDeNghi IS NULL AND MaNguoiYeuCauDoi IS NULL AND ThoiDiemYeuCau IS NULL)
 THROW 51999,'Tu choi doi lich sai',1;
ROLLBACK;
'@
