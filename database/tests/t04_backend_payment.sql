-- T04. Chạy bằng user backend trên DB test đã nạp seed. Script tự rollback.
SET NOCOUNT ON;
SET XACT_ABORT OFF;
IF USER_NAME() <> N'lingtutor_app' OR COALESCE(IS_ROLEMEMBER(N'lingtutor_app_role'),0) <> 1
    THROW 51962, N'Hãy kết nối DB test bằng user lingtutor_app đã cấp quyền V04.', 1;
IF @@TRANCOUNT <> 0 THROW 51963, N'Mở kết nối test mới, ngoài transaction.', 1;
SELECT DB_NAME() AS TenDB, ORIGINAL_LOGIN() AS LoginKetNoi, USER_NAME() AS UserHieuLuc;

-- Ca INSERT B10 có đủ dữ liệu để tạo gói đã trả tiền nhưng chưa có chứng từ.
-- Tám câu còn lại chỉ kiểm quyền ghi, không cần đụng dữ liệu mẫu.
DECLARE @probes TABLE (id int IDENTITY PRIMARY KEY, actionName nvarchar(32), stmt nvarchar(max));
INSERT @probes (actionName,stmt) VALUES
 (N'INSERT B10',N'INSERT dbo.GOI_DA_MUA (MaGoiDaMua,TenGoiDaChot,GiaDaChot,SoBuoiDaMua,SoNgaySuDungDaChot,ThoiDiemMua,TrangThaiThanhToan,ThoiDiemHetHanHienHanh,MaHocVien,MaGoi)
     SELECT ''T04_NO_RECEIPT'',TenGoiDaChot,GiaDaChot,SoBuoiDaMua,SoNgaySuDungDaChot,ThoiDiemMua,N''DaThanhToan'',DATEADD(day,SoNgaySuDungDaChot,ThoiDiemMua),MaHocVien,MaGoi FROM dbo.GOI_DA_MUA WHERE MaGoiDaMua=''GDM008'';'),
 (N'UPDATE B10',N'UPDATE dbo.GOI_DA_MUA SET SoBuoiDaTieuHao=0 WHERE 1=0;'),
 (N'DELETE B10',N'DELETE dbo.GOI_DA_MUA WHERE 1=0;'),
 (N'INSERT B11',N'INSERT dbo.GIAO_DICH (MaGiaoDich) SELECT ''T04_UNUSED'' WHERE 1=0;'),
 (N'UPDATE B11',N'UPDATE dbo.GIAO_DICH SET SoTien=0 WHERE 1=0;'),
 (N'DELETE B11',N'DELETE dbo.GIAO_DICH WHERE 1=0;'),
 (N'INSERT B12',N'INSERT dbo.BUOI_HOC (MaBuoiHoc) SELECT ''T04_UNUSED'' WHERE 1=0;'),
 (N'UPDATE B12',N'UPDATE dbo.BUOI_HOC SET LyDoDoiHuy=NULL WHERE 1=0;'),
 (N'DELETE B12',N'DELETE dbo.BUOI_HOC WHERE 1=0;');

DECLARE @i int=1, @action nvarchar(32), @stmt nvarchar(max);
WHILE @i <= (SELECT COUNT(*) FROM @probes)
BEGIN
    SELECT @action=actionName, @stmt=stmt FROM @probes WHERE id=@i;
    BEGIN TRY
        BEGIN TRAN;
        EXEC sys.sp_executesql @stmt;
        ROLLBACK;
        THROW 51964, N'Backend thực hiện được DML trực tiếp.', 1;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK;
        IF ERROR_NUMBER() <> 229 THROW;
        PRINT CONCAT(N'PASS ',@action,N' bị chặn (229)');
    END CATCH;
    SET @i += 1;
END;

BEGIN TRY
    BEGIN TRAN;
    DECLARE @GiaDaChot decimal(12,0), @SoNgaySuDungDaChot int, @ThoiDiemMua datetime2(0);
    SELECT @GiaDaChot=GiaDaChot,@SoNgaySuDungDaChot=SoNgaySuDungDaChot,@ThoiDiemMua=ThoiDiemMua
    FROM dbo.GOI_DA_MUA
    WHERE MaGoiDaMua='GDM008' AND TrangThaiThanhToan=N'ChoThanhToan' AND ThoiDiemHetHanHienHanh IS NULL;
    IF @GiaDaChot IS NULL OR EXISTS (SELECT 1 FROM dbo.GIAO_DICH
        WHERE MaGiaoDich IN ('T04_BAD','T04_OK','T04_AGAIN')
           OR (MaGoiDaMua='GDM008' AND TrangThaiGiaoDich=N'ThanhCong'))
        THROW 51965, N'Cần GDM008 đang chờ, chưa có chứng từ thành công và chưa dùng các mã T04.', 1;

    DECLARE @SoTienDung nvarchar(32)=CONVERT(nvarchar(32),@GiaDaChot),
            @SoTienSai nvarchar(32)=CONVERT(nvarchar(32),@GiaDaChot+1),
            @ThoiDiemThanhToan datetime2(0)=DATEADD(hour,1,@ThoiDiemMua);
    BEGIN TRY
        EXEC dbo.sp_XacNhanThanhToanGoi 'T04_BAD','GDM008',N'VNPay',@SoTienSai;
        THROW 51966, N'SP nhận sai số tiền.', 1;
    END TRY
    BEGIN CATCH
        IF ERROR_NUMBER() <> 51114 THROW;
    END CATCH;
    IF EXISTS (SELECT 1 FROM dbo.GIAO_DICH WHERE MaGiaoDich='T04_BAD')
       OR NOT EXISTS (SELECT 1 FROM dbo.GOI_DA_MUA WHERE MaGoiDaMua='GDM008'
                      AND TrangThaiThanhToan=N'ChoThanhToan' AND ThoiDiemHetHanHienHanh IS NULL)
        THROW 51967, N'Thanh toán sai tiền làm đổi dữ liệu.', 1;
    PRINT N'PASS sai số tiền (51114), B10/B11 giữ nguyên.';

    EXEC dbo.sp_XacNhanThanhToanGoi 'T04_OK','GDM008',N'VNPay',@SoTienDung,NULL,@ThoiDiemThanhToan,@ThoiDiemThanhToan;
    IF NOT EXISTS (SELECT 1 FROM dbo.GOI_DA_MUA m JOIN dbo.GIAO_DICH g ON g.MaGoiDaMua=m.MaGoiDaMua
        WHERE m.MaGoiDaMua='GDM008' AND m.TrangThaiThanhToan=N'DaThanhToan'
          AND g.MaGiaoDich='T04_OK' AND g.TrangThaiGiaoDich=N'ThanhCong'
          AND g.SoTien=@GiaDaChot AND g.ThoiDiemCoKetQua=@ThoiDiemThanhToan
          AND m.ThoiDiemHetHanHienHanh=DATEADD(day,@SoNgaySuDungDaChot,@ThoiDiemThanhToan))
        THROW 51968, N'Chứng từ, số tiền, trạng thái hoặc hạn của gói chưa khớp.', 1;
    BEGIN TRY
        EXEC dbo.sp_XacNhanThanhToanGoi 'T04_AGAIN','GDM008',N'VNPay',@SoTienDung;
        THROW 51969, N'SP nhận lần thanh toán thứ hai.', 1;
    END TRY
    BEGIN CATCH
        IF ERROR_NUMBER() <> 51107 THROW;
    END CATCH;
    IF (SELECT COUNT(*) FROM dbo.GIAO_DICH WHERE MaGoiDaMua='GDM008' AND TrangThaiGiaoDich=N'ThanhCong') <> 1
        OR EXISTS (SELECT 1 FROM dbo.GIAO_DICH WHERE MaGiaoDich='T04_AGAIN')
        THROW 51970, N'Lần gọi lặp đã làm thay đổi chứng từ.', 1;
    ROLLBACK;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK;
    THROW;
END CATCH;
IF EXISTS (SELECT 1 FROM dbo.GIAO_DICH WHERE MaGiaoDich IN ('T04_BAD','T04_OK','T04_AGAIN'))
    OR NOT EXISTS (SELECT 1 FROM dbo.GOI_DA_MUA WHERE MaGoiDaMua='GDM008'
                   AND TrangThaiThanhToan=N'ChoThanhToan' AND ThoiDiemHetHanHienHanh IS NULL)
    THROW 51971, N'Sau rollback, dữ liệu mẫu chưa trở lại trạng thái ban đầu.', 1;
PRINT N'PASS kích hoạt, đối soát chứng từ, chặn thanh toán lặp (51107) và rollback.';
GO
