# Lượt mua độc lập và kích hoạt thật, không UPDATE snapshot/hạn để dựng fixture.
function New-PaymentPackageSql([string]$Id='PI_GDM', [int]$Sessions=10, [int]$Days=90, [int]$AgeDays=0) {
    return @"
DECLARE @now datetime2(0)=SYSUTCDATETIME(),@buy datetime2(0)=DATEADD(DAY,-$AgeDays,SYSUTCDATETIME());
DECLARE @price decimal(12,0)=(SELECT TongHocPhi FROM dbo.GOI_CHAO_BAN WHERE MaGoi='GOI001');
EXEC dbo.sp_ThemGoiChaoBan 'OF_$Id',N'Fixture $Id',N'Gói kiểm thử độc lập',
 $Sessions,@price,$Days,N'DangMo','ND002','NN01';
INSERT dbo.GOI_DA_MUA(MaGoiDaMua,TenGoiDaChot,GiaDaChot,SoBuoiDaMua,SoNgaySuDungDaChot,
 ThoiDiemMua,TrangThaiThanhToan,MaHocVien,MaGoi)
SELECT '$Id',TenGoi,TongHocPhi,SoBuoi,SoNgaySuDung,@buy,N'ChoThanhToan','ND001',MaGoi
FROM dbo.GOI_CHAO_BAN WHERE MaGoi='OF_$Id';
EXEC dbo.sp_XacNhanThanhToanGoi 'TX_$Id','$Id',N'VNPay',@price,NULL,@buy,@buy;
"@
}
function New-PaymentBookingSql([int]$Hours=240, [int]$Sessions=10) {
    return 'BEGIN TRAN;' + (New-PaymentPackageSql -Sessions $Sessions) + @"
INSERT dbo.KHUNG_GIO_RANH VALUES('PI_SLOT',DATEADD(HOUR,$Hours,@now),'ND002'),
 ('PI_NEW',DATEADD(HOUR,2,DATEADD(HOUR,$Hours,@now)),'ND002');
INSERT dbo.BUOI_HOC(MaBuoiHoc,LoaiBuoiHoc,URLPhongHoc,TrangThaiBuoiHoc,MaHocVien,MaKhungGio,MaGoiDaMua)
VALUES('PI_BH',N'HocChinhThuc',N'https://example.invalid/payment',N'DaDat','ND001','PI_SLOT','PI_GDM');
"@
}
# Lấy đúng truy vấn đối soát của Tuấn, không chép một bản điều kiện riêng.
$authorTestPath = Resolve-RevisionSqlPath $packageSqlRef "database/tests/test_tich_hop_goi_va_thanh_toan.sql"
$authorTests=(git -C $repoRoot show "${packageSqlRef}:$authorTestPath") -join "`n"
if($LASTEXITCODE -ne 0){throw 'Thiếu bộ test Tuấn cùng commit'}
$reconcileStart=$authorTests.IndexOf('IF EXISTS (')
$reconcileEnd=$authorTests.IndexOf("PRINT N'PASS [SEED & RECON-RB16]",$reconcileStart)
if($reconcileStart -lt 0 -or $reconcileEnd -le $reconcileStart){throw 'Không tìm thấy khối đối soát RB16, cần đọc lại bản Tuấn mới'}
$reconcile=$authorTests.Substring($reconcileStart,$reconcileEnd-$reconcileStart)
Test-Sql 'KR-RB16 đối soát ngay sau seed trước fixture' $reconcile
Test-Sql 'PI01 module thanh toán và CHECK/trigger đều bật' @'
IF OBJECT_ID('dbo.trg_GiaoDich_KiemTraNghiepVu','TR') IS NULL
 OR OBJECT_ID('dbo.sp_XacNhanThanhToanGoi','P') IS NULL
 OR OBJECT_ID('dbo.sp_ThemGoiChaoBan','P') IS NULL
 OR EXISTS(SELECT 1 FROM sys.triggers WHERE is_disabled=1)
 OR EXISTS(SELECT 1 FROM sys.check_constraints WHERE is_disabled=1 OR is_not_trusted=1)
 THROW 51999,'Thieu module hoac rang buoc bi tat',1;
'@
Test-Sql 'PI02 kích hoạt gói và đặt buổi hợp lệ' ((New-PaymentBookingSql)+@'
IF NOT EXISTS(SELECT 1 FROM dbo.GOI_DA_MUA WHERE MaGoiDaMua='PI_GDM'
 AND TrangThaiThanhToan=N'DaThanhToan' AND ThoiDiemHetHanHienHanh=DATEADD(DAY,90,@buy))
 THROW 51999,'Kich hoat sai han',1;
ROLLBACK;
'@)
Test-Sql 'PI03 gói hết hạn đúng luồng mua không cho đặt' ('BEGIN TRAN;'+(New-PaymentPackageSql -Sessions 1 -Days 1 -AgeDays 3)+@'
INSERT dbo.KHUNG_GIO_RANH VALUES('PI_SLOT',DATEADD(DAY,10,@now),'ND002');
INSERT dbo.BUOI_HOC(MaBuoiHoc,LoaiBuoiHoc,URLPhongHoc,TrangThaiBuoiHoc,MaHocVien,MaKhungGio,MaGoiDaMua)
VALUES('PI_BH',N'HocChinhThuc',N'https://example.invalid',N'DaDat','ND001','PI_SLOT','PI_GDM');
ROLLBACK;
'@) 51005
Test-Sql 'PI04 sai chủ gói bị FK ghép chặn' ((New-PaymentBookingSql)+"UPDATE dbo.BUOI_HOC SET MaHocVien='ND006' WHERE MaBuoiHoc='PI_BH';ROLLBACK;") 547 'FK_BuoiHoc_Goi_HocVien'
Test-Sql 'PI05 giữ chỗ cuối kiểm từ dữ liệu buổi thật' ((New-PaymentBookingSql -Sessions 1)+@'
INSERT dbo.BUOI_HOC(MaBuoiHoc,LoaiBuoiHoc,URLPhongHoc,TrangThaiBuoiHoc,MaHocVien,MaKhungGio,MaGoiDaMua)
VALUES('PI_BH2',N'HocChinhThuc',N'https://example.invalid',N'DaDat','ND001','PI_NEW','PI_GDM');ROLLBACK;
'@) 51006
Test-Sql 'PI06 đổi lịch giữ mã buổi và không tăng tiêu hao' ((New-PaymentBookingSql)+@'
EXEC dbo.sp_TaoYeuCauDoiLich 'PI_BH','ND001','PI_NEW',N'Xin doi';
EXEC dbo.sp_DuyetYeuCauDoiLich 'PI_BH','ND002',1;
IF NOT EXISTS(SELECT 1 FROM dbo.BUOI_HOC WHERE MaBuoiHoc='PI_BH' AND MaKhungGio='PI_NEW')
 OR (SELECT COUNT(*) FROM dbo.BUOI_HOC WHERE MaGoiDaMua='PI_GDM')<>1
 OR (SELECT SoBuoiDaTieuHao FROM dbo.GOI_DA_MUA WHERE MaGoiDaMua='PI_GDM')<>0
 THROW 51999,'Doi lich sai quyen',1;
ROLLBACK;
'@)
Test-Sql 'PI07 không tự duyệt yêu cầu đổi của mình' ((New-PaymentBookingSql)+@'
EXEC dbo.sp_TaoYeuCauDoiLich 'PI_BH','ND001','PI_NEW',NULL;
EXEC dbo.sp_DuyetYeuCauDoiLich 'PI_BH','ND001',1;ROLLBACK;
'@) 51023
foreach($reason in @('NULL',"N''","N'   '")) {
    Test-Sql "PI08 gia sư hủy thiếu lý do ($reason)" ((New-PaymentBookingSql)+"EXEC dbo.sp_HuyBuoiHoc 'PI_BH','ND002',$reason;ROLLBACK;") 547 'CK_BuoiHoc_LyDoGiaSu'
}
Test-Sql 'PI09 học viên hủy sớm không tăng tiêu hao' ((New-PaymentBookingSql)+@'
EXEC dbo.sp_HuyBuoiHoc 'PI_BH','ND001',NULL;
IF NOT EXISTS(SELECT 1 FROM dbo.BUOI_HOC WHERE MaBuoiHoc='PI_BH' AND TrangThaiBuoiHoc=N'DaHuyHV')
 OR (SELECT SoBuoiDaTieuHao FROM dbo.GOI_DA_MUA WHERE MaGoiDaMua='PI_GDM')<>0
 THROW 51999,'Huy som sai',1;
ROLLBACK;
'@)
Test-Sql 'PI10 học viên hủy muộn tiêu hao một buổi' ((New-PaymentBookingSql -Hours 5)+@'
EXEC dbo.sp_HuyBuoiHoc 'PI_BH','ND001',NULL;
IF NOT EXISTS(SELECT 1 FROM dbo.BUOI_HOC WHERE MaBuoiHoc='PI_BH' AND TrangThaiBuoiHoc=N'DaHuyHVMuon')
 OR (SELECT SoBuoiDaTieuHao FROM dbo.GOI_DA_MUA WHERE MaGoiDaMua='PI_GDM')<>1
 THROW 51999,'Huy muon sai',1;
ROLLBACK;
'@)
Test-Sql 'PI11 gia sư hủy cộng 7 ngày, sửa lý do không cộng lại' ((New-PaymentBookingSql)+@'
EXEC dbo.sp_HuyBuoiHoc 'PI_BH','ND002',N'Ban dot xuat';
UPDATE dbo.BUOI_HOC SET LyDoDoiHuy=N'Xac nhan' WHERE MaBuoiHoc='PI_BH';
IF NOT EXISTS(SELECT 1 FROM dbo.GOI_DA_MUA WHERE MaGoiDaMua='PI_GDM'
 AND ThoiDiemHetHanHienHanh=DATEADD(DAY,97,@buy) AND SoBuoiDaTieuHao=0)
 THROW 51999,'Gia han sai',1;
ROLLBACK;
'@)
foreach($case in @(
    @{Name='snapshot';Sql="UPDATE dbo.GOI_DA_MUA SET SoBuoiDaMua=1 WHERE MaGoiDaMua='PI_GDM';";Error=51104},
    @{Name='hạn';Sql="UPDATE dbo.GOI_DA_MUA SET ThoiDiemHetHanHienHanh=DATEADD(DAY,1,ThoiDiemHetHanHienHanh) WHERE MaGoiDaMua='PI_GDM';";Error=51109},
    @{Name='xóa chứng từ';Sql="DELETE dbo.GIAO_DICH WHERE MaGoiDaMua='PI_GDM';";Error=51111},
    @{Name='sửa chứng từ';Sql="UPDATE dbo.GIAO_DICH SET SoTien=1 WHERE MaGoiDaMua='PI_GDM';";Error=51112}
)) {
    Test-Sql "PI12 chặn sửa $($case.Name) tại nguồn" ((New-PaymentBookingSql)+$case.Sql+'ROLLBACK;') $case.Error
}
foreach($case in @(
    @{Name='NULL';Value='NULL';Error=51127},
    @{Name='rỗng';Value="N''";Error=51127},
    @{Name='dấu cách';Value="N'   '";Error=51127},
    @{Name='500';Value="REPLICATE(N'x',500)";Error=0},
    @{Name='501';Value="REPLICATE(N'x',501)";Error=51128}
)) {
    Test-Sql "PI13 CRUD mô tả $($case.Name)" ("BEGIN TRAN;DECLARE @m nvarchar(max)=$($case.Value);EXEC dbo.sp_ThemGoiChaoBan 'PI_OFFER',N'Test moi',@m,5,1000,10,N'DangMo','ND002','NN01';ROLLBACK;") $case.Error
}
Test-Sql 'PI14 rollback không còn fixture, giữ đủ seed gói' @'
IF EXISTS(SELECT 1 FROM dbo.GOI_DA_MUA WHERE MaGoiDaMua='PI_GDM')
 OR EXISTS(SELECT 1 FROM dbo.BUOI_HOC WHERE MaBuoiHoc='PI_BH')
 OR (SELECT COUNT(*) FROM dbo.GOI_CHAO_BAN)<>8
 THROW 51999,'Con du lieu test sau rollback',1;
'@
. (Join-Path $PSScriptRoot 'sql-concurrency-runner.ps1')
Invoke-Sql ((New-PaymentPackageSql -Id 'PI_LAST' -Sessions 1)+@'
INSERT dbo.KHUNG_GIO_RANH VALUES('PI_C1',DATEADD(DAY,20,@now),'ND002'),('PI_C2',DATEADD(HOUR,2,DATEADD(DAY,20,@now)),'ND002');
'@)
$insert="INSERT dbo.BUOI_HOC(MaBuoiHoc,LoaiBuoiHoc,URLPhongHoc,TrangThaiBuoiHoc,MaHocVien,MaKhungGio,MaGoiDaMua) VALUES"
Test-Concurrent 'PI15 hai phiên tranh lượt cuối với 04d' "$insert('PI_CBH1',N'HocChinhThuc',N'https://example.invalid',N'DaDat','ND001','PI_C1','PI_LAST');" "$insert('PI_CBH2',N'HocChinhThuc',N'https://example.invalid',N'DaDat','ND001','PI_C2','PI_LAST');" @'
IF (SELECT COUNT(*) FROM dbo.BUOI_HOC WHERE MaGoiDaMua='PI_LAST')<>1 THROW 51999,'Vuot luot sau tranh chap',1;
'@ -ExpectedError 51006
. (Join-Path $PSScriptRoot 'sql-package-review-regressions.ps1')

# Fixture cho smoke bằng principal ứng dụng.
Invoke-Sql ((New-PaymentPackageSql -Id 'PI_APP')+@'
INSERT dbo.KHUNG_GIO_RANH VALUES('PI_APP_SLOT',DATEADD(HOUR,5,@now),'ND002');
INSERT dbo.BUOI_HOC(MaBuoiHoc,LoaiBuoiHoc,URLPhongHoc,TrangThaiBuoiHoc,MaHocVien,MaKhungGio,MaGoiDaMua)
VALUES('RT_APP_CANCEL',N'HocChinhThuc',N'https://example.invalid',N'DaDat','ND001','PI_APP_SLOT','PI_APP');
'@)
