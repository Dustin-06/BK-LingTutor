. (Join-Path $PSScriptRoot 'sql-concurrency-runner.ps1')

Invoke-Sql @'
DECLARE @t datetime2(0)=DATEADD(DAY,18,SYSUTCDATETIME());
INSERT dbo.KHUNG_GIO_RANH VALUES
 ('C_A',@t,'ND002'),('C_B',DATEADD(MINUTE,30,@t),'ND001'),
 ('C_C',DATEADD(DAY,1,@t),'ND003'),('C_D',DATEADD(HOUR,2,DATEADD(DAY,1,@t)),'ND003'),
 ('C_E',DATEADD(DAY,2,@t),'ND002'),('C_F',DATEADD(MINUTE,30,DATEADD(DAY,2,@t)),'ND001');
UPDATE dbo.GOI_DA_MUA SET TrangThaiThanhToan=N'DaThanhToan',SoBuoiDaMua=1,
 ThoiDiemHetHanHienHanh=DATEADD(DAY,90,SYSUTCDATETIME()) WHERE MaGoiDaMua='GDM008';
INSERT dbo.GIAO_DICH(MaGiaoDich,PhuongThucThanhToan,SoTien,ThoiDiemTao,ThoiDiemCoKetQua,TrangThaiGiaoDich,MaGoiDaMua)
SELECT 'C_PAYMENT',N'VNPay',GiaDaChot,SYSUTCDATETIME(),SYSUTCDATETIME(),N'ThanhCong',MaGoiDaMua
FROM dbo.GOI_DA_MUA WHERE MaGoiDaMua='GDM008';
'@
$insert="INSERT dbo.BUOI_HOC(URLPhongHoc,MaBuoiHoc,LoaiBuoiHoc,TrangThaiBuoiHoc,MaHocVien,MaKhungGio,MaGoiDaMua) VALUES"
Test-Concurrent 'F15a tranh cùng khung' "$insert (N'https://example.org/room/test','C_A1',N'HocThu',N'DaDat','ND006','C_A',NULL);" "$insert (N'https://example.org/room/test','C_A2',N'HocThu',N'DaDat','ND008','C_A',NULL);" @'
IF (SELECT COUNT(*) FROM dbo.BUOI_HOC WHERE MaKhungGio='C_A')<>1 THROW 51999,'F15a sai',1;
'@
Test-Concurrent 'F15b cùng người vừa học vừa dạy trên hai khung' "$insert (N'https://example.org/room/test','C_B1',N'HocThu',N'DaDat','ND001','C_E',NULL);" "$insert (N'https://example.org/room/test','C_B2',N'HocThu',N'DaDat','ND006','C_F',NULL);" @'
IF (SELECT COUNT(*) FROM dbo.BUOI_HOC WHERE MaBuoiHoc IN ('C_B1','C_B2'))<>1 THROW 51999,'F15b sai',1;
'@
Test-Concurrent 'F15c tranh lượt cuối, hai khung không giao giờ' "$insert (N'https://example.org/room/test','C_C1',N'HocChinhThuc',N'DaDat','ND001','C_C','GDM008');" "$insert (N'https://example.org/room/test','C_C2',N'HocChinhThuc',N'DaDat','ND001','C_D','GDM008');" @'
IF (SELECT COUNT(*) FROM dbo.BUOI_HOC WHERE MaGoiDaMua='GDM008')<>1 THROW 51999,'F15c vuot luot',1;
IF (SELECT SoBuoiDaTieuHao FROM dbo.GOI_DA_MUA WHERE MaGoiDaMua='GDM008')<>0 THROW 51999,'F15c tinh nham tieu hao',1;
'@ -ExpectedError 51006

# Hai buổi hợp lệ vẫn phải được nhận sau khi chờ khóa, không chỉ thử ca bị cấm.
Invoke-Sql @'
DECLARE @t datetime2(0)=DATEADD(DAY,65,SYSUTCDATETIME());
INSERT dbo.KHUNG_GIO_RANH VALUES ('C_VALID1',@t,'ND003'),
 ('C_VALID2',DATEADD(HOUR,2,@t),'ND003');
UPDATE dbo.GOI_DA_MUA SET SoBuoiDaMua=3 WHERE MaGoiDaMua='GDM008';
'@
Test-Concurrent 'F15d hai buổi không giao giờ, gói còn đủ lượt đều thành công' "$insert (N'https://example.org/room/test','C_OK1',N'HocChinhThuc',N'DaDat','ND001','C_VALID1','GDM008');" "$insert (N'https://example.org/room/test','C_OK2',N'HocChinhThuc',N'DaDat','ND001','C_VALID2','GDM008');" @'
IF (SELECT COUNT(*) FROM dbo.BUOI_HOC WHERE MaBuoiHoc IN ('C_OK1','C_OK2'))<>2 THROW 51999,'Mat buoi hop le',1;
IF (SELECT COUNT(*) FROM dbo.BUOI_HOC WHERE MaGoiDaMua='GDM008')<>3 THROW 51999,'Sai so buoi cua goi',1;
IF (SELECT SoBuoiDaTieuHao FROM dbo.GOI_DA_MUA WHERE MaGoiDaMua='GDM008')<>0 THROW 51999,'Khong duoc tru buoi dang giu cho',1;
'@ 2 0
