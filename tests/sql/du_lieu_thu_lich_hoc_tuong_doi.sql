-- Dữ liệu CHỈ cho test, nạp sau khi đã kiểm đúng seed nguyên bản của các thành viên.
-- Không sửa các khung lịch sử đã được tham chiếu và không tắt trigger/CHECK/FK.
DECLARE @now datetime2(0)=SYSUTCDATETIME();
UPDATE dbo.GOI_DA_MUA SET ThoiDiemHetHanHienHanh=DATEADD(DAY,90,@now)
 WHERE MaGoiDaMua IN ('GDM001','GDM002','GDM003','GDM004','GDM005','GDM006','GDM008');
UPDATE dbo.GOI_DA_MUA SET ThoiDiemHetHanHienHanh=DATEADD(DAY,-1,@now)
 WHERE MaGoiDaMua='GDM007';
INSERT dbo.KHUNG_GIO_RANH(MaKhungGio,ThoiDiemBatDau,MaGiaSu) VALUES
 ('TC_FREE1',DATEADD(DAY,10,@now),'ND002'),
 ('TC_FREE2',DATEADD(MINUTE,50,DATEADD(DAY,10,@now)),'ND002');
GO
