# Chạy từ PaymentIntegration. Mã ca KR tránh trùng F07/F08 của bộ freeze Vinh.
Invoke-Sql @'
EXEC dbo.sp_ThemGoiChaoBan N'ABCDEFGHIJKLMNOPQRST',N'KR giữ nguyên',N'Mô tả gốc',5,N'1234',10,N'DangMo','ND002','NN01';
'@
$preserveOffer=@'
IF NOT EXISTS(SELECT 1 FROM dbo.GOI_CHAO_BAN WHERE MaGoi='ABCDEFGHIJKLMNOPQRST'
 AND TenGoi=N'KR giữ nguyên' AND MoTa=N'Mô tả gốc' AND TongHocPhi=1234)
 THROW 51999,'Goi goc bi thay doi sau thao tac loi',1;
IF EXISTS(SELECT 1 FROM dbo.GOI_CHAO_BAN WHERE MaGoi=N'QA_'+NCHAR(233))
 THROW 51999,'Ma ngoai ASCII da duoc luu',1;
'@
foreach($code in @("N'ABCDEFGHIJKLMNOPQRSTX'","N'QA_'+NCHAR(233)")) {
    foreach($operation in @('Them','CapNhat','Xoa')) {
        $call=if($operation -eq 'Xoa'){
            'EXEC dbo.sp_XoaGoiChaoBan @code;'
        } else {
            "EXEC dbo.sp_${operation}GoiChaoBan @code,N'KR thay đổi',N'Mô tả mới',5,N'1000',10,N'DangMo','ND002','NN01';"
        }
        Test-Sql "KR-F07 $operation chặn mã $code" ("BEGIN TRAN; DECLARE @code nvarchar(max)=$code;"+$call+'ROLLBACK;') 51134
        Test-Sql "KR-F07 $operation bảo toàn gói gốc sau mã $code" $preserveOffer
    }
}
foreach($case in @(
    @{Name='gia sư dài';Tutor="N'ND002'+REPLICATE(N'x',16)";Language="N'NN01'";State="N'DangMo'";Error=51121},
    @{Name='gia sư ngoài ASCII';Tutor="N'ND'+NCHAR(233)";Language="N'NN01'";State="N'DangMo'";Error=51121},
    @{Name='ngôn ngữ dài';Tutor="N'ND002'";Language="N'NN01'+REPLICATE(N'x',17)";State="N'DangMo'";Error=51123},
    @{Name='trạng thái dài';Tutor="N'ND002'";Language="N'NN01'";State="REPLICATE(N'x',21)";Error=51132}
)) {
    foreach($operation in @('Them','CapNhat')) {
        $code=if($operation -eq 'Them'){'KR_INVALID'}else{'ABCDEFGHIJKLMNOPQRST'}
        Test-Sql "KR-F07 $operation kiểm $($case.Name) trước ép kiểu" @"
BEGIN TRAN;
DECLARE @gs nvarchar(max)=$($case.Tutor),@nn nvarchar(max)=$($case.Language),@state nvarchar(max)=$($case.State);
EXEC dbo.sp_${operation}GoiChaoBan N'$code',N'KR tham số',N'Mô tả',5,N'1234',10,@state,@gs,@nn;
ROLLBACK;
"@ $case.Error
    }
}
foreach($fee in @("N'1.001'","N'1.01'","N'0.999'","N'0'","N'-1'",'NULL',"N'1000000000000'","REPLICATE(N'0',99)+N'1.001'","N'1e3'","NCHAR(65297)")) {
    foreach($operation in @('Them','CapNhat')) {
        $code=if($operation -eq 'Them'){'KR_FEE'}else{'ABCDEFGHIJKLMNOPQRST'}
        Test-Sql "KR-F08 $operation chặn học phí $fee" @"
BEGIN TRAN;
DECLARE @fee nvarchar(max)=$fee;
EXEC dbo.sp_${operation}GoiChaoBan N'$code',N'KR học phí',N'Mô tả',5,@fee,10,N'DangMo','ND002','NN01';
ROLLBACK;
"@ 51130
        Test-Sql "KR-F08 $operation bảo toàn giá sau $fee" $preserveOffer
    }
}
foreach($case in @(
    @{Value="N'1'";Expected=1},
    @{Value="N'999999999999'";Expected=999999999999},
    @{Value="REPLICATE(N'0',99)+N'1'";Expected=1}
)) {
    foreach($operation in @('Them','CapNhat')) {
        $code=if($operation -eq 'Them'){'KR_FEE_OK'}else{'ABCDEFGHIJKLMNOPQRST'}
        Test-Sql "KR-F08 $operation nhận học phí hợp lệ $($case.Value)" @"
BEGIN TRAN;
DECLARE @fee nvarchar(max)=$($case.Value);
EXEC dbo.sp_${operation}GoiChaoBan N'$code',N'KR học phí hợp lệ',N'Mô tả',5,@fee,10,N'DangMo','ND002','NN01';
IF NOT EXISTS(SELECT 1 FROM dbo.GOI_CHAO_BAN WHERE MaGoi='$code' AND TongHocPhi=$($case.Expected))
 THROW 51999,'Hoc phi hop le bi thay doi',1;
ROLLBACK;
"@
    }
}
Test-Sql 'KR-UQ index đang bật, đúng cặp cột và có điều kiện' @'
DECLARE @id int=(SELECT index_id FROM sys.indexes WHERE object_id=OBJECT_ID('dbo.GOI_CHAO_BAN')
 AND name='UQ_GoiChaoBan_GiaSu_TenGoi_DangMo' AND is_unique=1 AND is_disabled=0 AND has_filter=1);
IF @id IS NULL OR (SELECT COUNT(*) FROM sys.index_columns WHERE object_id=OBJECT_ID('dbo.GOI_CHAO_BAN') AND index_id=@id AND key_ordinal>0)<>2
 OR NOT EXISTS(SELECT 1 FROM sys.index_columns i JOIN sys.columns c ON c.object_id=i.object_id AND c.column_id=i.column_id
 WHERE i.object_id=OBJECT_ID('dbo.GOI_CHAO_BAN') AND i.index_id=@id AND key_ordinal=1 AND c.name='MaGiaSu')
 OR NOT EXISTS(SELECT 1 FROM sys.index_columns i JOIN sys.columns c ON c.object_id=i.object_id AND c.column_id=i.column_id
 WHERE i.object_id=OBJECT_ID('dbo.GOI_CHAO_BAN') AND i.index_id=@id AND key_ordinal=2 AND c.name='TenGoi')
 THROW 51999,'Index khong dung cau truc',1;
'@
Test-Sql 'KR-UQ INSERT trùng tên đang mở bị đúng index chặn' @'
BEGIN TRAN;
INSERT dbo.GOI_CHAO_BAN VALUES('KR_DUP',N'KR giữ nguyên',N'Mô tả',5,1000,10,N'DangMo','ND002','NN01');
ROLLBACK;
'@ 2601 'UQ_GoiChaoBan_GiaSu_TenGoi_DangMo'
Test-Sql 'KR-UQ gói ngừng bán được trùng tên' @'
BEGIN TRAN;
INSERT dbo.GOI_CHAO_BAN VALUES('KR_DUP',N'KR giữ nguyên',N'Mô tả',5,1000,10,N'NgungBan','ND002','NN01');
ROLLBACK;
'@
Test-Sql 'KR-UQ mở lại gói trùng tên bị index chặn' @'
BEGIN TRAN;
INSERT dbo.GOI_CHAO_BAN VALUES('KR_DUP',N'KR giữ nguyên',N'Mô tả',5,1000,10,N'NgungBan','ND002','NN01');
UPDATE dbo.GOI_CHAO_BAN SET TrangThaiMoBan=N'DangMo' WHERE MaGoi='KR_DUP';
ROLLBACK;
'@ 2601 'UQ_GoiChaoBan_GiaSu_TenGoi_DangMo'
Test-Sql 'KR-TX savepoint CRUD giữ giao dịch ngoài khi lỗi' @'
BEGIN TRAN;
EXEC dbo.sp_ThemGoiChaoBan N'KR_PARENT',N'KR marker',N'Mô tả',5,N'1000',10,N'DangMo','ND002','NN01';
IF @@TRANCOUNT<>1 THROW 51999,'SP tu commit giao dich ngoai',1;
BEGIN TRY
 EXEC dbo.sp_ThemGoiChaoBan N'GOI001',N'KR tên khác',N'Mô tả',5,N'1000',10,N'DangMo','ND002','NN01';
 THROW 51999,'Trung ma van duoc nhan',1;
END TRY
BEGIN CATCH
 IF ERROR_NUMBER()<>51135 THROW;
END CATCH;
IF @@TRANCOUNT<>1 OR XACT_STATE()<>1 OR NOT EXISTS(SELECT 1 FROM dbo.GOI_CHAO_BAN WHERE MaGoi='KR_PARENT')
 THROW 51999,'SP lam mat giao dich ngoai',1;
ROLLBACK;
'@
Test-Sql 'KR-TX thanh toán sai tiền giữ lượt mua ngoài và không lưu chứng từ' @'
BEGIN TRAN;
DECLARE @now datetime2(0)=SYSUTCDATETIME();
INSERT dbo.GOI_DA_MUA(MaGoiDaMua,TenGoiDaChot,GiaDaChot,SoBuoiDaMua,SoNgaySuDungDaChot,ThoiDiemMua,TrangThaiThanhToan,MaHocVien,MaGoi)
SELECT 'KR_BUY',TenGoi,TongHocPhi,SoBuoi,SoNgaySuDung,@now,N'ChoThanhToan','ND001',MaGoi FROM dbo.GOI_CHAO_BAN WHERE MaGoi='GOI001';
BEGIN TRY
 EXEC dbo.sp_XacNhanThanhToanGoi N'KR_TX',N'KR_BUY',N'VNPay',N'1';
 THROW 51999,'Sai tien duoc nhan',1;
END TRY
BEGIN CATCH
 IF ERROR_NUMBER()<>51114 THROW;
END CATCH;
IF @@TRANCOUNT<>1 OR XACT_STATE()<>1 OR NOT EXISTS(SELECT 1 FROM dbo.GOI_DA_MUA WHERE MaGoiDaMua='KR_BUY' AND TrangThaiThanhToan=N'ChoThanhToan')
 OR EXISTS(SELECT 1 FROM dbo.GIAO_DICH WHERE MaGoiDaMua='KR_BUY')
 THROW 51999,'Thanh toan loi luu do hoac rollback giao dich ngoai',1;
ROLLBACK;
'@
Test-Sql 'KR-RB16 đối soát đúng nguồn Tuấn nhận dữ liệu hợp lệ' $reconcile
Test-Sql 'KR-RB16 đối soát phát hiện INSERT đã thanh toán thiếu chứng từ' (@'
BEGIN TRAN;
DECLARE @now datetime2(0)=SYSUTCDATETIME();
INSERT dbo.GOI_DA_MUA(MaGoiDaMua,TenGoiDaChot,GiaDaChot,SoBuoiDaMua,SoNgaySuDungDaChot,ThoiDiemMua,TrangThaiThanhToan,ThoiDiemHetHanHienHanh,MaHocVien,MaGoi)
SELECT 'KR_BAD',TenGoi,TongHocPhi,SoBuoi,SoNgaySuDung,@now,N'DaThanhToan',DATEADD(DAY,30,@now),'ND001',MaGoi FROM dbo.GOI_CHAO_BAN WHERE MaGoi='GOI001';
'@+$reconcile+'ROLLBACK;') 51190
Test-Sql 'KR-RB16 ca đối soát lỗi đã rollback dữ liệu thử' @'
IF EXISTS(SELECT 1 FROM dbo.GOI_DA_MUA WHERE MaGoiDaMua='KR_BAD') THROW 51999,'Du lieu sai con luu',1;
'@
$first="EXEC dbo.sp_ThemGoiChaoBan N'KR_CON1',N'KR tên đồng thời',N'Mô tả',5,N'1000',10,N'DangMo','ND002','NN01';"
$second="EXEC dbo.sp_ThemGoiChaoBan N'KR_CON2',N'KR tên đồng thời',N'Mô tả',5,N'1000',10,N'DangMo','ND002','NN01';"
Test-Concurrent 'KR-UQ hai phiên thêm cùng tên chỉ nhận một' $first $second @'
IF (SELECT COUNT(*) FROM dbo.GOI_CHAO_BAN WHERE MaGoi IN ('KR_CON1','KR_CON2'))<>1
 THROW 51999,'Trung ten sau hai phien',1;
'@ -ExpectedError 51133
Test-Sql 'KR-F07 mã đủ 20 ASCII vẫn sửa và xóa được' @'
BEGIN TRAN;
EXEC dbo.sp_CapNhatGoiChaoBan N'ABCDEFGHIJKLMNOPQRST',N'KR giữ nguyên',N'Mô tả gốc',5,N'1234',10,N'DangMo','ND002','NN01';
EXEC dbo.sp_XoaGoiChaoBan N'ABCDEFGHIJKLMNOPQRST';
IF EXISTS(SELECT 1 FROM dbo.GOI_CHAO_BAN WHERE MaGoi='ABCDEFGHIJKLMNOPQRST') THROW 51999,'Khong xoa duoc ma hop le',1;
ROLLBACK;
'@
Invoke-Sql @'
EXEC dbo.sp_XoaGoiChaoBan N'ABCDEFGHIJKLMNOPQRST';
DELETE dbo.GOI_CHAO_BAN WHERE MaGoi IN ('KR_CON1','KR_CON2');
'@
