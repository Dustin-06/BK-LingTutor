-- Chạy sau seed B14/B19–B22 trên DB test. Các ca dương không để lại thay đổi.
IF NOT EXISTS (SELECT 1 FROM dbo.CHIA_SE_TAI_LIEU WHERE MaTaiLieu='TL-V01' AND MaLoTrinh='LT001')
    OR NOT EXISTS (SELECT 1 FROM dbo.LAN_NOP WHERE MaBaiTap='BT-V01' AND SoThuTuLanNop=2)
    THROW 51940, N'VR02/VR03 cần dữ liệu mẫu chia sẻ và bài nộp của Vinh.', 1;
GO

BEGIN TRY
    BEGIN TRANSACTION;
    UPDATE dbo.TAI_LIEU SET MaGiaSu='ND003' WHERE MaTaiLieu IN ('TL-V01','TL-V02');
    ROLLBACK;
    THROW 51941, N'VR02: đổi chủ nhiều tài liệu vẫn được ghi.', 1;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK;
    IF ERROR_NUMBER() <> 51013 THROW;
END CATCH;
GO

BEGIN TRY
    BEGIN TRANSACTION;
    UPDATE dbo.LO_TRINH SET MaGiaSu='ND003' WHERE MaLoTrinh='LT001';
    ROLLBACK;
    THROW 51941, N'VR02: đổi gia sư của lộ trình đã nhận tài liệu vẫn được ghi.', 1;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK;
    IF ERROR_NUMBER() <> 51013 THROW;
END CATCH;
GO

BEGIN TRY
    BEGIN TRANSACTION;
    INSERT dbo.LAN_NOP (MaBaiTap, SoThuTuLanNop, ThoiDiemNop, NoiDungTraLoi)
    SELECT MaBaiTap, 2, DATEADD(SECOND,-1,NgayGiao), N'Bài thử'
    FROM dbo.BAI_TAP_DUOC_GIAO WHERE MaBaiTap='BT-V02';
    ROLLBACK;
    THROW 51941, N'VR03: nộp trước ngày giao vẫn được ghi.', 1;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK;
    IF ERROR_NUMBER() <> 51014 THROW;
END CATCH;
GO

BEGIN TRY
    BEGIN TRANSACTION;
    UPDATE dbo.BAI_TAP_DUOC_GIAO SET SoLanNopToiDa=1 WHERE MaBaiTap IN ('BT-V01','BT-V02');
    ROLLBACK;
    THROW 51941, N'VR03: hạ số lần nộp dưới số thứ tự đã có vẫn được ghi.', 1;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK;
    IF ERROR_NUMBER() <> 51014 THROW;
END CATCH;
GO

BEGIN TRY
    BEGIN TRANSACTION;
    UPDATE dbo.BAI_TAP_DUOC_GIAO SET NgayGiao=DATEADD(DAY,3,NgayGiao) WHERE MaBaiTap='BT-V01';
    ROLLBACK;
    THROW 51941, N'VR03: dời ngày giao qua lần nộp đầu vẫn được ghi.', 1;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK;
    IF ERROR_NUMBER() <> 51014 THROW;
END CATCH;
GO

BEGIN TRY
    BEGIN TRANSACTION;
    UPDATE dbo.BAI_TAP_DUOC_GIAO SET HanNop=DATEADD(DAY,3,NgayGiao) WHERE MaBaiTap='BT-V01';
    ROLLBACK;
    THROW 51941, N'VR03: rút hạn xuống trước lần nộp cuối vẫn được ghi.', 1;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK;
    IF ERROR_NUMBER() <> 51014 THROW;
END CATCH;
GO

BEGIN TRANSACTION;
DELETE dbo.CHIA_SE_TAI_LIEU WHERE MaTaiLieu='TL-V01';
UPDATE dbo.TAI_LIEU SET MaGiaSu='ND003' WHERE MaTaiLieu='TL-V01';
IF @@ROWCOUNT <> 1 THROW 51942, N'Không đổi được chủ tài liệu chưa chia sẻ.', 1;
DELETE dbo.CHIA_SE_TAI_LIEU WHERE MaLoTrinh='LT001';
UPDATE dbo.LO_TRINH SET MaGiaSu='ND003' WHERE MaLoTrinh='LT001';
IF @@ROWCOUNT <> 1 THROW 51942, N'Không đổi được gia sư lộ trình chưa nhận tài liệu.', 1;

INSERT dbo.LAN_NOP (MaBaiTap, SoThuTuLanNop, ThoiDiemNop, NoiDungTraLoi)
SELECT MaBaiTap, 2, NgayGiao, N'Nộp đúng lúc giao' FROM dbo.BAI_TAP_DUOC_GIAO WHERE MaBaiTap='BT-V02';
UPDATE n SET ThoiDiemNop=b.HanNop
FROM dbo.LAN_NOP n JOIN dbo.BAI_TAP_DUOC_GIAO b ON b.MaBaiTap=n.MaBaiTap
WHERE n.MaBaiTap='BT-V02' AND n.SoThuTuLanNop=2;
IF @@ROWCOUNT <> 1 THROW 51942, N'Không nhận bài đúng hạn cuối.', 1;
UPDATE dbo.BAI_TAP_DUOC_GIAO SET TrangThaiBaiTap=N'DaDong' WHERE MaBaiTap='BT-V02';
UPDATE dbo.LAN_NOP SET DiemSo=0, ThoiDiemPhanHoi=ThoiDiemNop
WHERE MaBaiTap='BT-V02' AND SoThuTuLanNop=2;
IF @@ROWCOUNT <> 1 THROW 51942, N'Không chấm được bài sau khi đóng.', 1;
ROLLBACK;
PRINT N'VR02/VR03 đạt cả ca chặn, hai biên thời gian và chấm bài đã đóng.';
GO
