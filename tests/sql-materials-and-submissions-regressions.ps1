# Chạy trong DB mới của runner. Không dùng giao dịch giả để thay thanh toán thật.
function New-PaymentReviewFixture([string]$Payment='None') {
    $paymentSql=switch($Payment){
        'Wrong' {"INSERT dbo.GIAO_DICH VALUES('QR_TX',NULL,N'VNPay',1,@now,@now,N'ThanhCong','QR_GDM');"}
        'Pending' {"INSERT dbo.GIAO_DICH VALUES('QR_TX',NULL,N'VNPay',@price,@now,NULL,N'DangXuLy','QR_GDM');"}
        'Failed' {"INSERT dbo.GIAO_DICH VALUES('QR_TX',NULL,N'VNPay',@price,@now,@now,N'ThatBai','QR_GDM');"}
        'Correct' {"INSERT dbo.GIAO_DICH VALUES('QR_TX',NULL,N'VNPay',@price,@now,@now,N'ThanhCong','QR_GDM');"}
        'BeforePurchase' {"INSERT dbo.GIAO_DICH VALUES('QR_TX',NULL,N'VNPay',@price,DATEADD(SECOND,-2,@now),DATEADD(SECOND,-1,@now),N'ThanhCong','QR_GDM');"}
        'StartedBeforePurchase' {"INSERT dbo.GIAO_DICH VALUES('QR_TX',NULL,N'VNPay',@price,DATEADD(SECOND,-1,@now),@now,N'ThanhCong','QR_GDM');"}
        default {''}
    }
    return @"
BEGIN TRAN;
DECLARE @now datetime2(0)=SYSUTCDATETIME(),@price decimal(12,0);
INSERT dbo.GOI_DA_MUA(MaGoiDaMua,TenGoiDaChot,GiaDaChot,SoBuoiDaMua,SoNgaySuDungDaChot,
 ThoiDiemMua,TrangThaiThanhToan,ThoiDiemHetHanHienHanh,MaHocVien,MaGoi)
SELECT 'QR_GDM',TenGoiDaChot,GiaDaChot,SoBuoiDaMua,SoNgaySuDungDaChot,@now,
 N'DaThanhToan',DATEADD(DAY,90,@now),MaHocVien,MaGoi FROM dbo.GOI_DA_MUA WHERE MaGoiDaMua='GDM001';
SELECT @price=GiaDaChot FROM dbo.GOI_DA_MUA WHERE MaGoiDaMua='QR_GDM';
$paymentSql
INSERT dbo.KHUNG_GIO_RANH VALUES('QR_PAY_SLOT',DATEADD(DAY,76,@now),'ND002');
INSERT dbo.BUOI_HOC(URLPhongHoc,MaBuoiHoc,LoaiBuoiHoc,TrangThaiBuoiHoc,MaHocVien,MaKhungGio,MaGoiDaMua)
 VALUES(N'https://example.org/room/test','QR_PAY_BH',N'HocChinhThuc',N'DaDat','ND001','QR_PAY_SLOT','QR_GDM');
ROLLBACK;
"@
}
foreach($payment in @('None','Wrong','Pending','Failed')){
    Test-Sql "QC01 thanh toán $payment không cho đặt buổi chính thức" (New-PaymentReviewFixture $payment) 51034
}
foreach($payment in @('BeforePurchase','StartedBeforePurchase')){
    Test-Sql "K10 giao dịch bắt đầu trước lượt mua ($payment) không dùng được để đặt buổi" (New-PaymentReviewFixture $payment) 51034
}
Test-Sql 'QC01 trả đúng giá chốt và bắt đầu giao dịch đúng thời điểm mua vẫn đặt được' (New-PaymentReviewFixture 'Correct')

function New-StateReviewFixture {
    return @'
BEGIN TRAN;
DECLARE @now datetime2(0)=SYSUTCDATETIME();
INSERT dbo.KHUNG_GIO_RANH VALUES('QR_STATE_SLOT',DATEADD(DAY,75,@now),'ND005');
INSERT dbo.BUOI_HOC(URLPhongHoc,MaBuoiHoc,LoaiBuoiHoc,TrangThaiBuoiHoc,MaHocVien,MaKhungGio)
 VALUES(N'https://example.org/room/test','QR_STATE_BH',N'HocThu',N'DaDat','ND006','QR_STATE_SLOT');
'@
}
Test-Sql 'QC02 không bắt đầu buổi trước giờ' ((New-StateReviewFixture)+"
UPDATE dbo.BUOI_HOC SET TrangThaiBuoiHoc=N'DangDienRa' WHERE MaBuoiHoc='QR_STATE_BH'; ROLLBACK;") 51028
Test-Sql 'QC02 không chờ xác nhận trước giờ kết thúc' ((New-StateReviewFixture)+"
UPDATE dbo.BUOI_HOC SET TrangThaiBuoiHoc=N'ChoXacNhan' WHERE MaBuoiHoc='QR_STATE_BH'; ROLLBACK;") 51029
Test-Sql 'QC03 thời điểm đặt không sau giờ bắt đầu' @'
BEGIN TRAN;
DECLARE @now datetime2(0)=SYSUTCDATETIME();
INSERT dbo.KHUNG_GIO_RANH VALUES('QR_DATE_SLOT',DATEADD(DAY,75,@now),'ND005');
INSERT dbo.BUOI_HOC(URLPhongHoc,MaBuoiHoc,ThoiDiemDat,LoaiBuoiHoc,TrangThaiBuoiHoc,MaHocVien,MaKhungGio)
 VALUES(N'https://example.org/room/test','QR_DATE_BH',DATEADD(HOUR,1,DATEADD(DAY,75,@now)),N'HocThu',N'DaDat','ND006','QR_DATE_SLOT');
ROLLBACK;
'@ 51035
Test-Sql 'QC05 thời điểm đặt tương lai trước giờ học cũng bị chặn' @'
BEGIN TRAN;
DECLARE @now datetime2(0)=SYSUTCDATETIME();
INSERT dbo.KHUNG_GIO_RANH VALUES('QR_FUT_DATE',DATEADD(DAY,75,@now),'ND005');
INSERT dbo.BUOI_HOC(URLPhongHoc,MaBuoiHoc,ThoiDiemDat,LoaiBuoiHoc,TrangThaiBuoiHoc,MaHocVien,MaKhungGio)
 VALUES(N'https://example.org/room/test','QR_FUT_DATE',DATEADD(DAY,1,@now),N'HocThu',N'DaDat','ND006','QR_FUT_DATE');
ROLLBACK;
'@ 51036

Test-Sql 'QC03 default UTC vẫn đặt được và giữ thứ tự thời gian' ((New-StateReviewFixture)+@'
IF NOT EXISTS(SELECT 1 FROM dbo.BUOI_HOC b JOIN dbo.KHUNG_GIO_RANH k ON k.MaKhungGio=b.MaKhungGio
 WHERE b.MaBuoiHoc='QR_STATE_BH' AND b.ThoiDiemDat<=k.ThoiDiemBatDau
 AND b.ThoiDiemDat<=CONVERT(datetime2(0),SYSUTCDATETIME()))
 THROW 51999,'Default UTC khong hop le',1;
ROLLBACK;
'@)
Test-Sql 'QC02 nhiều dòng có một trạng thái trước giờ bị rollback cả lệnh' @'
BEGIN TRAN;
DECLARE @now datetime2(0)=SYSUTCDATETIME();
INSERT dbo.KHUNG_GIO_RANH VALUES('QR_M1',DATEADD(DAY,77,@now),'ND005'),('QR_M2',DATEADD(HOUR,2,DATEADD(DAY,77,@now)),'ND005');
INSERT dbo.BUOI_HOC(URLPhongHoc,MaBuoiHoc,LoaiBuoiHoc,TrangThaiBuoiHoc,MaHocVien,MaKhungGio)
 VALUES(N'https://example.org/room/test','QR_M1',N'HocThu',N'DaDat','ND006','QR_M1'),(N'https://example.org/room/test','QR_M2',N'HocThu',N'DaDat','ND007','QR_M2');
UPDATE dbo.BUOI_HOC SET TrangThaiBuoiHoc=N'DangDienRa' WHERE MaBuoiHoc IN ('QR_M1','QR_M2');
ROLLBACK;
'@ 51028
Test-Sql 'QC02 không lưu dở các dòng của lệnh bị chặn' @'
IF EXISTS(SELECT 1 FROM dbo.BUOI_HOC WHERE MaBuoiHoc IN ('QR_M1','QR_M2'))
 THROW 51999,'Con ban ghi cua giao dich loi',1;
'@
Test-Sql 'QC04 sửa ghi chú vẫn kiểm trạng thái thanh toán theo khối hiện có' @'
BEGIN TRAN;
UPDATE dbo.GOI_DA_MUA SET TrangThaiThanhToan=N'ChoThanhToan' WHERE MaGoiDaMua='GDM001';
UPDATE dbo.BUOI_HOC SET LyDoDoiHuy=N'Bổ sung' WHERE MaBuoiHoc='BH001';
ROLLBACK;
'@ 51005
Test-Sql 'QC01 tạo đề nghị đổi mới phải kiểm lại giao dịch thực' ((New-CancelFixture)+@'
DELETE dbo.GIAO_DICH WHERE MaGoiDaMua='RT_GDM';
EXEC dbo.sp_TaoYeuCauDoiLich 'RT_TEST','ND006','RT_NEW',N'Xin đổi';
ROLLBACK;
'@) 51034
Test-Sql 'QC01 ghi chú lịch sử không biến thành lần kích hoạt thanh toán mới' @'
BEGIN TRAN;
DELETE dbo.GIAO_DICH WHERE MaGoiDaMua='GDM001';
UPDATE dbo.BUOI_HOC SET LyDoDoiHuy=N'Đối chiếu lịch sử' WHERE MaBuoiHoc='BH001';
ROLLBACK;
'@

foreach($reason in @('NULL',"N''","N'   '")){
    Test-Sql "QC06 gia sư hủy phải có lý do ($reason)" ((New-CancelFixture)+"
EXEC dbo.sp_HuyBuoiHoc 'RT_TEST','ND005',$reason; ROLLBACK;") 547 'CK_BuoiHoc_LyDoGiaSu'
    Test-Sql "QC06 UPDATE gia sư vắng mặt phải có lý do ($reason)" "
BEGIN TRAN;
UPDATE dbo.BUOI_HOC SET TrangThaiBuoiHoc=N'GiaSuVangMat',LyDoDoiHuy=$reason WHERE MaBuoiHoc='BH008';
ROLLBACK;" 547 'CK_BuoiHoc_LyDoGiaSu'
}
Test-Sql 'QC06 INSERT kết quả gia sư hủy thiếu lý do bị CHECK chặn' @'
BEGIN TRAN;
INSERT dbo.BUOI_HOC(MaBuoiHoc,ThoiDiemDat,LoaiBuoiHoc,URLPhongHoc,TrangThaiBuoiHoc,
                   ThoiDiemYeuCau,MaHocVien,MaKhungGio,MaGoiDaMua)
SELECT 'QR_HUY_GS',ThoiDiemDat,LoaiBuoiHoc,URLPhongHoc,TrangThaiBuoiHoc,
       ThoiDiemYeuCau,MaHocVien,MaKhungGio,MaGoiDaMua
FROM dbo.BUOI_HOC WHERE MaBuoiHoc='BH011';
ROLLBACK;
'@ 547 'CK_BuoiHoc_LyDoGiaSu'
Test-Sql 'QC06 không xóa lý do sau khi đã gia hạn vì gia sư hủy' @'
BEGIN TRAN;
UPDATE dbo.BUOI_HOC SET LyDoDoiHuy=N'' WHERE MaBuoiHoc='BH011';
ROLLBACK;
'@ 547 'CK_BuoiHoc_LyDoGiaSu'
Test-Sql 'QC06 ghi gia sư vắng có lý do hợp lệ chỉ cộng hạn một lần' @'
BEGIN TRAN;
DECLARE @HanCu datetime2(0) = (SELECT ThoiDiemHetHanHienHanh FROM dbo.GOI_DA_MUA WHERE MaGoiDaMua='GDM004');
UPDATE dbo.BUOI_HOC SET TrangThaiBuoiHoc=N'GiaSuVangMat',LyDoDoiHuy=N'  Gia sư không tham gia  ' WHERE MaBuoiHoc='BH008';
IF NOT EXISTS (SELECT 1 FROM dbo.GOI_DA_MUA WHERE MaGoiDaMua='GDM004' AND ThoiDiemHetHanHienHanh=DATEADD(DAY,7,@HanCu))
    THROW 51999,N'Ghi vắng hợp lệ phải cộng đúng 7 ngày.',1;
UPDATE dbo.BUOI_HOC SET LyDoDoiHuy=N'Gia sư đã xác nhận vắng' WHERE MaBuoiHoc='BH008';
IF NOT EXISTS (SELECT 1 FROM dbo.GOI_DA_MUA WHERE MaGoiDaMua='GDM004' AND ThoiDiemHetHanHienHanh=DATEADD(DAY,7,@HanCu))
    THROW 51999,N'Sửa lý do không được cộng hạn lần nữa.',1;
ROLLBACK;
'@
Test-Sql 'QC06 học viên hủy vẫn được bỏ trống lý do' ((New-CancelFixture)+@'
EXEC dbo.sp_HuyBuoiHoc 'RT_TEST','ND006',NULL;
ROLLBACK;
'@)

Test-Sql 'QC07 đường dẫn phòng học không rỗng theo SUB1' ((New-StateReviewFixture)+"
UPDATE dbo.BUOI_HOC SET URLPhongHoc=NULL WHERE MaBuoiHoc='QR_STATE_BH'; ROLLBACK;") 515
Test-Sql 'QC07 bài tập ôn luyện không rỗng theo SUB1' @'
BEGIN TRAN;
UPDATE dbo.BIEN_BAN_BUOI_HOC SET BaiTapCanOnLuyen=NULL WHERE MaBienBan='BB001';
ROLLBACK;
'@ 515

# Tạo bằng clock hiện hành rồi chỉ cố định clock trigger để kiểm mốc chuyển trạng thái.
Invoke-Sql @'
INSERT dbo.KHUNG_GIO_RANH VALUES('QR_BOUND',DATEADD(DAY,73,SYSUTCDATETIME()),'ND005');
INSERT dbo.BUOI_HOC(URLPhongHoc,MaBuoiHoc,LoaiBuoiHoc,TrangThaiBuoiHoc,MaHocVien,MaKhungGio)
 VALUES(N'https://example.org/room/test','QR_BOUND',N'HocThu',N'DaDat','ND006','QR_BOUND');
'@
$runtimeFile=Join-Path $repoRoot 'database/04b_trg_lich_hoc_khi_van_hanh.sql'
$runtimeSource=Get-Content -LiteralPath $runtimeFile -Raw -Encoding UTF8
$bounds=@(
 @{State='DangDienRa';Seconds=-1;Error=51028;Label='trước bắt đầu 1 giây'},
 @{State='DangDienRa';Seconds=0;Error=0;Label='đúng giờ bắt đầu'},
 @{State='DangDienRa';Seconds=2999;Error=0;Label='trước kết thúc 1 giây'},
 @{State='DangDienRa';Seconds=3000;Error=51028;Label='đúng giờ kết thúc'},
 @{State='ChoXacNhan';Seconds=2999;Error=51029;Label='trước kết thúc 1 giây'},
 @{State='ChoXacNhan';Seconds=3000;Error=0;Label='đúng giờ kết thúc'},
 @{State='ChoXacNhan';Seconds=3001;Error=0;Label='sau kết thúc 1 giây'})
try {
    foreach($boundary in $bounds) {
        $seconds=$boundary.Seconds
        $frozen=Invoke-Sql "SELECT CONVERT(varchar(30),DATEADD(SECOND,$seconds,ThoiDiemBatDau),126) FROM dbo.KHUNG_GIO_RANH WHERE MaKhungGio='QR_BOUND'" -Scalar
        $sql=$runtimeSource.Replace('SYSUTCDATETIME()', "CONVERT(datetime2(7),'$frozen')")
        foreach($batch in [regex]::Split($sql,'(?im)^\s*GO\s*$')){
            if(-not [string]::IsNullOrWhiteSpace($batch)){Invoke-Sql $batch}
        }
        $state=$boundary.State
        Test-Sql "QC02 biên $state $($boundary.Label)" "BEGIN TRAN; UPDATE dbo.BUOI_HOC SET TrangThaiBuoiHoc=N'$state' WHERE MaBuoiHoc='QR_BOUND'; ROLLBACK;" $boundary.Error
    }
} finally {
    Invoke-SqlFile 'database/04b_trg_lich_hoc_khi_van_hanh.sql'
    Invoke-Sql "DELETE dbo.BUOI_HOC WHERE MaBuoiHoc='QR_BOUND'; DELETE dbo.KHUNG_GIO_RANH WHERE MaKhungGio='QR_BOUND';"
}
