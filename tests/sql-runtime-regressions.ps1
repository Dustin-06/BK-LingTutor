# Chạy sau bộ nghiệp vụ hiện có, chỉ trong DB test mới do runner tạo.
function New-CancelFixture([int]$SecondsToStart=172800, [switch]$Trial) {
    $kind=if($Trial){'HocThu'}else{'HocChinhThuc'}
    $package=if($Trial){'NULL'}else{"'RT_GDM'"}
    return @"
BEGIN TRAN;
DECLARE @before datetime2(0)=SYSUTCDATETIME();
INSERT dbo.GOI_DA_MUA(MaGoiDaMua,TenGoiDaChot,GiaDaChot,SoBuoiDaMua,
 SoNgaySuDungDaChot,ThoiDiemMua,TrangThaiThanhToan,ThoiDiemHetHanHienHanh,MaHocVien,MaGoi)
SELECT 'RT_GDM',TenGoi,TongHocPhi,SoBuoi,SoNgaySuDung,DATEADD(DAY,-3,@before),
 N'DaThanhToan',DATEADD(DAY,90,@before),'ND006',MaGoi
FROM dbo.GOI_CHAO_BAN WHERE MaGoi='GOI007' AND MaGiaSu='ND005';
IF @@ROWCOUNT<>1 THROW 51999,'Thieu goi cha cho fixture',1;
INSERT dbo.GIAO_DICH(MaGiaoDich,PhuongThucThanhToan,SoTien,ThoiDiemTao,ThoiDiemCoKetQua,TrangThaiGiaoDich,MaGoiDaMua)
SELECT 'RT_TX',N'VNPay',GiaDaChot,@before,@before,N'ThanhCong',MaGoiDaMua FROM dbo.GOI_DA_MUA WHERE MaGoiDaMua='RT_GDM';
DECLARE @han datetime2(0)=(SELECT ThoiDiemHetHanHienHanh FROM dbo.GOI_DA_MUA WHERE MaGoiDaMua='RT_GDM');
INSERT dbo.KHUNG_GIO_RANH VALUES
 ('RT_SLOT',DATEADD(SECOND,$SecondsToStart,@before),'ND005'),
 ('RT_NEW',DATEADD(HOUR,2,DATEADD(SECOND,$SecondsToStart,@before)),'ND005');
INSERT dbo.BUOI_HOC(URLPhongHoc,MaBuoiHoc,LoaiBuoiHoc,TrangThaiBuoiHoc,MaHocVien,MaKhungGio,MaGoiDaMua)
 VALUES(N'https://example.org/room/test','RT_TEST',N'$kind',N'DaDat','ND006','RT_SLOT',$package);
"@
}
Test-Sql 'RT01 không đặt mới DaDat vào khung đã kết thúc' @'
BEGIN TRAN;
INSERT dbo.BUOI_HOC(URLPhongHoc,MaBuoiHoc,ThoiDiemDat,LoaiBuoiHoc,TrangThaiBuoiHoc,MaHocVien,MaKhungGio)
 VALUES(N'https://example.org/room/test','RT_PAST','2026-11-01',N'HocThu',N'DaDat','ND006','KG001');
ROLLBACK;
'@ 51026
Test-Sql 'RT02 không sửa thời điểm đặt của buổi đã hoàn thành' @'
BEGIN TRAN;
UPDATE dbo.BUOI_HOC SET ThoiDiemDat=DATEADD(DAY,1,SYSUTCDATETIME()) WHERE MaBuoiHoc='BH001';
ROLLBACK;
'@ 51027
Test-Sql 'RT03 hủy bằng SP lấy giờ server, buổi còn 3 giờ phải tính hủy muộn' ((New-CancelFixture 10800)+@'
EXEC dbo.sp_HuyBuoiHoc @MaBuoiHoc='RT_TEST',@MaNguoiHuy='ND006',@LyDo=N'Xin hủy';
IF NOT EXISTS(SELECT 1 FROM dbo.BUOI_HOC WHERE MaBuoiHoc='RT_TEST'
 AND TrangThaiBuoiHoc=N'DaHuyHVMuon' AND ThoiDiemYeuCau>=@before
 AND ThoiDiemYeuCau<=CONVERT(datetime2(0),SYSUTCDATETIME())) THROW 51999,'Sai gio huy server',1;
IF (SELECT SoBuoiDaTieuHao FROM dbo.GOI_DA_MUA WHERE MaGoiDaMua='RT_GDM')<>1
 THROW 51999,'Huy muon khong tinh tieu hao',1;
ROLLBACK;
'@)

foreach($state in @('DangDienRa','ChoXacNhan','YeuCauDoiLich')) {
    $proposal=if($state -eq 'YeuCauDoiLich'){",'RT_NEW','ND006',SYSUTCDATETIME()"}else{",NULL,NULL,NULL"}
    Test-Sql "RT04 không dùng trạng thái $state để đặt mới vào khung quá khứ" @"
BEGIN TRAN;
INSERT dbo.KHUNG_GIO_RANH VALUES('RT_NEW',DATEADD(DAY,2,SYSUTCDATETIME()),'ND002');
INSERT dbo.BUOI_HOC(URLPhongHoc,MaBuoiHoc,ThoiDiemDat,LoaiBuoiHoc,TrangThaiBuoiHoc,MaHocVien,MaKhungGio,
 MaKhungGioDeNghi,MaNguoiYeuCauDoi,ThoiDiemYeuCau)
 VALUES(N'https://example.org/room/test','RT_OTHER_STATE','2026-11-01',N'HocThu',N'$state','ND006','KG001'$proposal);
ROLLBACK;
"@ 51026
}
Test-Sql 'RT05 nhiều buổi có một khung quá khứ bị hủy cả lệnh' @'
BEGIN TRAN;
INSERT dbo.KHUNG_GIO_RANH VALUES('RT_FUTURE',DATEADD(DAY,72,SYSUTCDATETIME()),'ND005');
INSERT dbo.BUOI_HOC(URLPhongHoc,MaBuoiHoc,ThoiDiemDat,LoaiBuoiHoc,TrangThaiBuoiHoc,MaHocVien,MaKhungGio)
 VALUES(N'https://example.org/room/test','RT_MULTI_OLD','2026-11-01',N'HocThu',N'DaDat','ND006','KG001'),
 (N'https://example.org/room/test','RT_MULTI_NEW',SYSUTCDATETIME(),N'HocThu',N'DaDat','ND007','RT_FUTURE');
ROLLBACK;
'@ 51026
Test-Sql 'RT06 không còn dòng của INSERT nhiều buổi bị từ chối' @'
IF EXISTS(SELECT 1 FROM dbo.BUOI_HOC WHERE MaBuoiHoc IN ('RT_MULTI_OLD','RT_MULTI_NEW'))
 THROW 51999,'Con dong luu do',1;
'@
Test-Sql 'RT07 không sửa thời điểm đặt của buổi chưa kết thúc' @'
BEGIN TRAN;
UPDATE dbo.BUOI_HOC SET ThoiDiemDat=DATEADD(DAY,-1,ThoiDiemDat) WHERE MaBuoiHoc='BH006';
ROLLBACK;
'@ 51027
Test-Sql 'RT08 đổi thời điểm đặt nhiều dòng bị chặn toàn bộ' @'
BEGIN TRAN;
UPDATE dbo.BUOI_HOC SET ThoiDiemDat=DATEADD(DAY,-1,ThoiDiemDat) WHERE MaBuoiHoc IN ('BH001','BH006');
ROLLBACK;
'@ 51027
Test-Sql 'RT09 ghi lại cùng thời điểm đặt và sửa ghi chú vẫn hợp lệ' @'
BEGIN TRAN;
UPDATE dbo.BUOI_HOC SET ThoiDiemDat=ThoiDiemDat,LyDoDoiHuy=N'Đối chiếu' WHERE MaBuoiHoc='BH001';
ROLLBACK;
'@

# Exact 24h dùng clock cố định; giờ thật thêm 60s để không lệch vì lệnh chạy qua giây.
$earlySeconds=if($AsOfUtc){86400}else{86460}
Test-Sql 'RT10 hủy đúng 24h với clock cố định hoặc sớm 24h+1phút với giờ thật' ((New-CancelFixture $earlySeconds)+@'
EXEC dbo.sp_HuyBuoiHoc 'RT_TEST','ND006';
IF NOT EXISTS(SELECT 1 FROM dbo.BUOI_HOC WHERE MaBuoiHoc='RT_TEST' AND TrangThaiBuoiHoc=N'DaHuyHV')
 THROW 51999,'Huy som sai trang thai',1;
IF (SELECT SoBuoiDaTieuHao FROM dbo.GOI_DA_MUA WHERE MaGoiDaMua='RT_GDM')<>0
 OR (SELECT ThoiDiemHetHanHienHanh FROM dbo.GOI_DA_MUA WHERE MaGoiDaMua='RT_GDM')<>@han
 THROW 51999,'Huy som bi tinh tieu hao hoac doi han',1;
ROLLBACK;
'@)
Test-Sql 'RT11 thiếu một giây so với 24h phải tính tiêu hao' ((New-CancelFixture 86399)+@'
EXEC dbo.sp_HuyBuoiHoc 'RT_TEST','ND006';
IF NOT EXISTS(SELECT 1 FROM dbo.BUOI_HOC WHERE MaBuoiHoc='RT_TEST' AND TrangThaiBuoiHoc=N'DaHuyHVMuon')
 THROW 51999,'Sai bien 23h59m59s',1;
IF (SELECT SoBuoiDaTieuHao FROM dbo.GOI_DA_MUA WHERE MaGoiDaMua='RT_GDM')<>1
 THROW 51999,'Thieu tieu hao',1;
ROLLBACK;
'@)
Test-Sql 'RT12 gia sư hủy chỉ cộng 7 ngày và sửa lý do không cộng lại' ((New-CancelFixture)+@'
EXEC dbo.sp_HuyBuoiHoc 'RT_TEST','ND005',N'Gia sư có việc đột xuất';
UPDATE dbo.BUOI_HOC SET LyDoDoiHuy=N'Bổ sung lý do' WHERE MaBuoiHoc='RT_TEST';
IF NOT EXISTS(SELECT 1 FROM dbo.BUOI_HOC WHERE MaBuoiHoc='RT_TEST' AND TrangThaiBuoiHoc=N'DaHuyGS')
 THROW 51999,'Sai nguoi huy',1;
IF (SELECT ThoiDiemHetHanHienHanh FROM dbo.GOI_DA_MUA WHERE MaGoiDaMua='RT_GDM')<>DATEADD(DAY,7,@han)
 OR (SELECT SoBuoiDaTieuHao FROM dbo.GOI_DA_MUA WHERE MaGoiDaMua='RT_GDM')<>0
 THROW 51999,'Gia han hoac tieu hao sai',1;
ROLLBACK;
'@)
Test-Sql 'RT13 người ngoài không được hủy' ((New-CancelFixture)+"
EXEC dbo.sp_HuyBuoiHoc 'RT_TEST','ND008'; ROLLBACK;") 51031
Test-Sql 'RT14 người hủy NULL không lọt qua phép NOT IN' ((New-CancelFixture)+"
EXEC dbo.sp_HuyBuoiHoc 'RT_TEST',NULL; ROLLBACK;") 51031
Test-Sql 'RT15 buổi không tồn tại không được hủy' "EXEC dbo.sp_HuyBuoiHoc 'NO_SUCH_LESSON','ND006';" 51030
Test-Sql 'RT16 buổi đã có kết quả không được xử lý lại' "EXEC dbo.sp_HuyBuoiHoc 'BH011','ND003';" 51032
Test-Sql 'RT17 không được hủy khi giờ bắt đầu đã qua' @'
BEGIN TRAN;
-- Đưa bản ghi lịch sử về DaDat chỉ để kiểm riêng mốc giờ, tránh bị chặn bởi trạng thái trước.
UPDATE dbo.BUOI_HOC SET TrangThaiBuoiHoc=N'DaDat' WHERE MaBuoiHoc='BH008';
EXEC dbo.sp_HuyBuoiHoc 'BH008','ND006';
ROLLBACK;
'@ 51033
Test-Sql 'RT18 hủy buổi chờ đổi xóa khung/người đề nghị và ghi giờ hủy mới' ((New-CancelFixture)+@'
EXEC dbo.sp_TaoYeuCauDoiLich 'RT_TEST','ND006','RT_NEW',N'Xin đổi';
EXEC dbo.sp_HuyBuoiHoc 'RT_TEST','ND005',N'Gia sư có việc đột xuất';
IF NOT EXISTS(SELECT 1 FROM dbo.BUOI_HOC WHERE MaBuoiHoc='RT_TEST'
 AND TrangThaiBuoiHoc=N'DaHuyGS' AND MaKhungGioDeNghi IS NULL
 AND MaNguoiYeuCauDoi IS NULL AND ThoiDiemYeuCau>=@before)
 THROW 51999,'Con de nghi sau huy',1;
ROLLBACK;
'@)
foreach($actor in @('ND006','ND005')) {
    foreach($state in @('BiKhoa','NgungSuDung')) {
        Test-Sql "RT19 người tham gia $actor $state vẫn hủy được buổi đã đặt" ((New-CancelFixture)+"
UPDATE dbo.NGUOI_DUNG SET TrangThaiTaiKhoan=N'$state' WHERE MaNguoiDung='$actor';
EXEC dbo.sp_HuyBuoiHoc 'RT_TEST','$actor',N'Người tham gia xin hủy'; ROLLBACK;")
    }
}
foreach($actor in @('ND006','ND005')) {
    Test-Sql "RT20 buổi thử hủy bởi $actor không đụng quyền/hạn gói" ((New-CancelFixture -Trial)+"
EXEC dbo.sp_HuyBuoiHoc 'RT_TEST','$actor',N'Người tham gia xin hủy';
IF (SELECT SoBuoiDaTieuHao FROM dbo.GOI_DA_MUA WHERE MaGoiDaMua='RT_GDM')<>0
 OR (SELECT ThoiDiemHetHanHienHanh FROM dbo.GOI_DA_MUA WHERE MaGoiDaMua='RT_GDM')<>@han
 THROW 51999,'Huy buoi thu doi goi',1;
ROLLBACK;")
}

# Đặt đúng giờ bắt đầu: chỉ cố định clock của trigger cần kiểm, luôn khôi phục.
$pastTrigger=Invoke-Sql "SELECT OBJECT_DEFINITION(OBJECT_ID('dbo.trg_BuoiHoc_KiemTraDatMoiTrongTuongLai'))" -Scalar
$pastTrigger=$pastTrigger -replace '(?i)CREATE\s+(?:OR\s+ALTER\s+)?TRIGGER','CREATE OR ALTER TRIGGER'
$start=Invoke-Sql "SELECT CONVERT(varchar(19),CONVERT(datetime2(0),DATEADD(DAY,37,SYSUTCDATETIME())),126)" -Scalar
Invoke-Sql "INSERT dbo.KHUNG_GIO_RANH VALUES('RT_AT_START','$start','ND005');"
try {
    $exactTrigger=$pastTrigger.Replace('dbo.fn_SqlTestClock()', "CONVERT(datetime2(7),'$start')")
    if($exactTrigger -eq $pastTrigger){throw 'Không tìm được clock của trigger để kiểm biên'}
    Invoke-Sql $exactTrigger
    Test-Sql 'RT21 không đặt mới đúng tại giờ bắt đầu' @'
BEGIN TRAN;
INSERT dbo.BUOI_HOC(URLPhongHoc,MaBuoiHoc,LoaiBuoiHoc,TrangThaiBuoiHoc,MaHocVien,MaKhungGio)
 VALUES(N'https://example.org/room/test','RT_AT_START',N'HocThu',N'DaDat','ND006','RT_AT_START');
ROLLBACK;
'@ 51026
} finally {
    Invoke-Sql $pastTrigger
    Invoke-Sql "DELETE dbo.KHUNG_GIO_RANH WHERE MaKhungGio='RT_AT_START';"
}

# Hai kết nối cùng hủy: chỉ một kết quả và một lần cộng hạn.
Invoke-Sql @'
INSERT dbo.GOI_DA_MUA(MaGoiDaMua,TenGoiDaChot,GiaDaChot,SoBuoiDaMua,SoNgaySuDungDaChot,
 ThoiDiemMua,TrangThaiThanhToan,ThoiDiemHetHanHienHanh,MaHocVien,MaGoi)
SELECT 'RT_CC_GDM',TenGoi,TongHocPhi,SoBuoi,SoNgaySuDung,DATEADD(DAY,-3,SYSUTCDATETIME()),
 N'DaThanhToan',DATEADD(DAY,90,SYSUTCDATETIME()),'ND006',MaGoi
FROM dbo.GOI_CHAO_BAN WHERE MaGoi='GOI007' AND MaGiaSu='ND005';
INSERT dbo.GIAO_DICH(MaGiaoDich,PhuongThucThanhToan,SoTien,ThoiDiemTao,ThoiDiemCoKetQua,TrangThaiGiaoDich,MaGoiDaMua)
SELECT 'RT_CC_TX',N'VNPay',GiaDaChot,SYSUTCDATETIME(),SYSUTCDATETIME(),N'ThanhCong',MaGoiDaMua
FROM dbo.GOI_DA_MUA WHERE MaGoiDaMua='RT_CC_GDM';
INSERT dbo.KHUNG_GIO_RANH VALUES('RT_CC_SLOT',DATEADD(DAY,74,SYSUTCDATETIME()),'ND005');
INSERT dbo.BUOI_HOC(URLPhongHoc,MaBuoiHoc,LoaiBuoiHoc,TrangThaiBuoiHoc,MaHocVien,MaKhungGio,MaGoiDaMua)
 VALUES(N'https://example.org/room/test','RT_CC_BH',N'HocChinhThuc',N'DaDat','ND006','RT_CC_SLOT','RT_CC_GDM');
'@
$oldExpiry=Invoke-Sql "SELECT CONVERT(varchar(30),ThoiDiemHetHanHienHanh,126) FROM dbo.GOI_DA_MUA WHERE MaGoiDaMua='RT_CC_GDM'" -Scalar
Test-Concurrent 'F15e hai người cùng hủy không cộng hạn hai lần' "EXEC dbo.sp_HuyBuoiHoc 'RT_CC_BH','ND005',N'Gia sư xin hủy';" "EXEC dbo.sp_HuyBuoiHoc 'RT_CC_BH','ND005',N'Gia sư xin hủy';" @"
IF NOT EXISTS(SELECT 1 FROM dbo.BUOI_HOC WHERE MaBuoiHoc='RT_CC_BH' AND TrangThaiBuoiHoc=N'DaHuyGS')
 THROW 51999,'Sai ket qua huy dong thoi',1;
IF NOT EXISTS(SELECT 1 FROM dbo.GOI_DA_MUA WHERE MaGoiDaMua='RT_CC_GDM'
 AND ThoiDiemHetHanHienHanh=DATEADD(DAY,7,CONVERT(datetime2(0),'$oldExpiry')) AND SoBuoiDaTieuHao=0)
 THROW 51999,'Cong han lap khi huy dong thoi',1;
"@ -ExpectedError 51032

# Fixture riêng để SQL smoke kiểm bằng principal ứng dụng, không dùng dữ liệu giả từ API.
Invoke-Sql @'
INSERT dbo.KHUNG_GIO_RANH VALUES('RT_APP_SLOT',DATEADD(HOUR,5,SYSUTCDATETIME()),'ND005');
INSERT dbo.BUOI_HOC(URLPhongHoc,MaBuoiHoc,LoaiBuoiHoc,TrangThaiBuoiHoc,MaHocVien,MaKhungGio)
 VALUES(N'https://example.org/room/test','RT_APP_CANCEL',N'HocThu',N'DaDat','ND006','RT_APP_SLOT');
'@
