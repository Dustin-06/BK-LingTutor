# Kiểm nguồn seed gốc trước khi tạo dữ liệu vận hành tương đối.
Test-Sql 'KG007 cố định UTC, BH007 là trạng thái đang diễn ra tại mốc lịch sử 29/11' @'
IF NOT EXISTS(SELECT 1 FROM dbo.KHUNG_GIO_RANH k
 JOIN dbo.BUOI_HOC b ON b.MaKhungGio=k.MaKhungGio
 WHERE k.MaKhungGio='KG007' AND k.MaGiaSu='ND002'
 AND k.ThoiDiemBatDau='2026-11-29T02:40:00'
 AND b.MaBuoiHoc='BH007' AND b.TrangThaiBuoiHoc=N'DangDienRa'
 AND k.ThoiDiemBatDau<='2026-11-29T03:00:00'
 AND DATEADD(MINUTE,50,k.ThoiDiemBatDau)>'2026-11-29T03:00:00')
 THROW 51999,'KG007/BH007 khong khop du lieu lich su',1;
IF (SELECT COUNT(*) FROM dbo.DANH_GIA)<>10 THROW 51999,'Khong nap du 10 danh gia Vinh',1;
'@
$expectedTables=if($FullSchema){22}else{20}
Test-Sql "Nguồn tích hợp có $expectedTables bảng và đúng chế độ FullSchema=$FullSchema" (@"
IF (SELECT COUNT(*) FROM sys.tables WHERE is_ms_shipped=0)<>$expectedTables THROW 51999,'Sai pham vi bang',1;
"@ + @'
IF COL_LENGTH('dbo.NGUOI_DUNG','EmailDangNhap') IS NULL
 OR COL_LENGTH('dbo.HOC_VIEN','NhuCauHocTap') IS NULL
 OR COL_LENGTH('dbo.GIA_SU','SoNamKinhNghiem') IS NULL
 OR OBJECT_ID('dbo.NGUOI_DUNG_SDT','U') IS NULL
 OR OBJECT_ID('dbo.GIA_SU_DAY_NGON_NGU','U') IS NULL
 THROW 51999,'Khong phai DDL Duy day du',1;
IF EXISTS(SELECT 1 FROM sys.foreign_keys WHERE is_disabled=1 OR is_not_trusted=1)
 OR EXISTS(SELECT 1 FROM sys.check_constraints WHERE is_disabled=1 OR is_not_trusted=1)
 THROW 51999,'Rang buoc bi tat hoac bo qua du lieu',1;
'@)
Test-Sql 'Seed Tuấn giữ đúng UTC cả ba hạn gói năm 2027, kể cả gói được gia hạn' @'
IF NOT EXISTS(SELECT 1 FROM dbo.GOI_DA_MUA WHERE MaGoiDaMua='GDM003'
 AND ThoiDiemHetHanHienHanh='2027-01-04T12:03:00')
 OR NOT EXISTS(SELECT 1 FROM dbo.GOI_DA_MUA WHERE MaGoiDaMua='GDM005'
 -- BH013 gia sư vắng mặt làm GDM005 tăng đúng 7 ngày sau seed Tuấn.
 AND ThoiDiemHetHanHienHanh=DATEADD(DAY,7,CONVERT(datetime2(0),'2027-01-15T01:35:00')))
 OR NOT EXISTS(SELECT 1 FROM dbo.GOI_DA_MUA WHERE MaGoiDaMua='GDM006'
 AND ThoiDiemHetHanHienHanh='2027-01-04T09:02:00')
 THROW 51999,'Seed nam 2027 bi lech UTC',1;
'@
