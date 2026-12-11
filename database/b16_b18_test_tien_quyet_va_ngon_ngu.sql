-- Bộ kiểm thử phân hệ Minh (B16–B18, RB11, RB12 & SP 2.3b)
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET NOCOUNT ON;
GO

/* =========================================
   KIỂM TRA DỮ LIỆU BAN ĐẦU (>= 5 DÒNG/BẢNG)
========================================= */
IF (SELECT COUNT(*) FROM dbo.CHU_DE_HOC_TAP) < 5
   OR (SELECT COUNT(*) FROM dbo.MUC_HOC) < 5
   OR (SELECT COUNT(*) FROM dbo.TIEN_QUYET) < 5
    THROW 51990, N'Seed B16–B18 phải có ít nhất 5 dòng mỗi bảng.', 1;
GO

/* =========================================
   TEST 1: DAG HỢP LỆ CÙNG NGÔN NGỮ (Sửa lỗi trùng CD09 cũ)
========================================= */
BEGIN TRY
    BEGIN TRAN;

    INSERT INTO dbo.CHU_DE_HOC_TAP (MaChuDe, TenChuDe, MoTa, MucDo, MaNgonNgu)
    VALUES ('CD_TEST_01', N'Test hai tiên quyết hợp lệ', N'Test', N'CoBan', 'NN01');

    INSERT INTO dbo.TIEN_QUYET (MaChuDeCanHoc, MaChuDeTienQuyet)
    VALUES ('CD_TEST_01', 'CD01'), ('CD_TEST_01', 'CD02');

    IF (SELECT COUNT(*) FROM dbo.TIEN_QUYET WHERE MaChuDeCanHoc = 'CD_TEST_01') <> 2
        THROW 51991, N'Test 1 thất bại: không chèn đủ 2 tiên quyết hợp lệ.', 1;

    ROLLBACK TRAN;
    PRINT N'PASS TEST 1: DAG hợp lệ cùng ngôn ngữ';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRAN;
    THROW;
END CATCH;
GO

/* =========================================
   TEST 2: TỰ THAM CHIẾU (CHECK CK_TIEN_QUYET_KHAC_CHU_DE -> 547)
========================================= */
BEGIN TRY
    BEGIN TRAN;
    INSERT INTO dbo.TIEN_QUYET VALUES ('CD01', 'CD01');
    ROLLBACK TRAN;
    THROW 51992, N'Test 2 thất bại: cho phép tự tham chiếu.', 1;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRAN;
    IF ERROR_NUMBER() <> 547 THROW;
    PRINT N'PASS TEST 2: Chặn tự tham chiếu (547)';
END CATCH;
GO

/* =========================================
   TEST 3: CHU TRÌNH 2 CHỦ ĐỀ (51240)
========================================= */
BEGIN TRY
    BEGIN TRAN;
    INSERT INTO dbo.TIEN_QUYET VALUES ('CD01', 'CD02');
    ROLLBACK TRAN;
    THROW 51993, N'Test 3 thất bại: không chặn chu trình 2 chủ đề.', 1;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRAN;
    IF ERROR_NUMBER() <> 51240 THROW;
    PRINT N'PASS TEST 3: Chặn chu trình 2 chủ đề (51240)';
END CATCH;
GO

/* =========================================
   TEST 4: CHU TRÌNH BẮC CẦU 3 CHỦ ĐỀ (51240)
========================================= */
BEGIN TRY
    BEGIN TRAN;
    INSERT INTO dbo.TIEN_QUYET VALUES ('CD01', 'CD04');
    ROLLBACK TRAN;
    THROW 51994, N'Test 4 thất bại: không chặn chu trình 3 chủ đề.', 1;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRAN;
    IF ERROR_NUMBER() <> 51240 THROW;
    PRINT N'PASS TEST 4: Chặn chu trình 3 chủ đề (51240)';
END CATCH;
GO

/* =========================================
   TEST 5: INSERT NHIỀU DÒNG CÙNG NGÔN NGỮ TẠO CHU TRÌNH (51240)
========================================= */
BEGIN TRY
    BEGIN TRAN;
    INSERT INTO dbo.CHU_DE_HOC_TAP (MaChuDe, TenChuDe, MoTa, MucDo, MaNgonNgu)
    VALUES
        ('CD_TEST_A', N'Chủ đề thử A', N'Test', N'CoBan', 'NN01'),
        ('CD_TEST_B', N'Chủ đề thử B', N'Test', N'CoBan', 'NN01');

    INSERT INTO dbo.TIEN_QUYET (MaChuDeCanHoc, MaChuDeTienQuyet)
    VALUES ('CD_TEST_A', 'CD_TEST_B'), ('CD_TEST_B', 'CD_TEST_A');
    ROLLBACK TRAN;
    THROW 51995, N'Test 5 thất bại: không chặn chu trình trong cùng 1 INSERT nhiều dòng.', 1;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRAN;
    IF ERROR_NUMBER() <> 51240 THROW;
    PRINT N'PASS TEST 5: Chặn INSERT nhiều dòng tạo chu trình (51240)';
END CATCH;
GO

/* =========================================
   TEST 6: UPDATE TẠO CHU TRÌNH (51240)
========================================= */
BEGIN TRY
    BEGIN TRAN;
    UPDATE dbo.TIEN_QUYET
    SET MaChuDeTienQuyet = 'CD04'
    WHERE MaChuDeCanHoc = 'CD02' AND MaChuDeTienQuyet = 'CD01';
    ROLLBACK TRAN;
    THROW 51996, N'Test 6 thất bại: không chặn UPDATE tạo chu trình.', 1;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRAN;
    IF ERROR_NUMBER() <> 51240 THROW;
    PRINT N'PASS TEST 6: Chặn UPDATE tạo chu trình (51240)';
END CATCH;
GO

/* =========================================
   TEST 7: RB12 CHẶN TIÊN QUYẾT KHÁC NGÔN NGỮ (51242)
========================================= */
BEGIN TRY
    BEGIN TRAN;
    INSERT INTO dbo.TIEN_QUYET VALUES ('CD01', 'CD06'); -- NN01 vs NN02
    ROLLBACK TRAN;
    THROW 51997, N'Test 7a thất bại: RB12 cho phép tiên quyết khác ngôn ngữ.', 1;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRAN;
    IF ERROR_NUMBER() <> 51242 THROW;
END CATCH;

BEGIN TRY
    BEGIN TRAN;
    UPDATE dbo.CHU_DE_HOC_TAP SET MaNgonNgu = 'NN02' WHERE MaChuDe = 'CD01';
    ROLLBACK TRAN;
    THROW 51998, N'Test 7b thất bại: cho phép đổi ngôn ngữ chủ đề đang dùng.', 1;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRAN;
    IF ERROR_NUMBER() NOT IN (51241, 51242) THROW;
END CATCH;
PRINT N'PASS TEST 7: RB12 chặn tiên quyết khác ngôn ngữ (51242)';
GO

/* =========================================
   TEST 8: RB11 CHẶN MỤC HỌC KHÁC NGÔN NGỮ VỚI LỘ TRÌNH (51241)
========================================= */
BEGIN TRY
    BEGIN TRAN;
    INSERT INTO dbo.MUC_HOC
        (MaLoTrinh, SoThuTuDinhDanh, TenMucHoc, YeuCauCanDat, TrangThaiTienDo, MaChuDe)
    VALUES ('LT001', 99, N'Mục sai ngôn ngữ', N'Test RB11', N'ChuaBatDau', 'CD06'); -- LT001 (NN01) vs CD06 (NN02)
    ROLLBACK TRAN;
    THROW 51999, N'Test 8a thất bại: RB11 cho phép mục học dùng chủ đề khác ngôn ngữ lộ trình.', 1;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRAN;
    IF ERROR_NUMBER() <> 51241 THROW;
END CATCH;

BEGIN TRY
    BEGIN TRAN;
    -- ND002 dạy cả NN01 và NN02 nên không vướng FK ghép GIA_SU_DAY_NGON_NGU; trigger RB11 phải chặn vì LT001 đang có mục học NN01.
    UPDATE dbo.LO_TRINH SET MaNgonNgu = 'NN02' WHERE MaLoTrinh = 'LT001';
    ROLLBACK TRAN;
    THROW 52000, N'Test 8b thất bại: RB11 cho phép đổi ngôn ngữ lộ trình trái với mục học hiện có.', 1;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRAN;
    IF ERROR_NUMBER() <> 51241 THROW;
END CATCH;
PRINT N'PASS TEST 8: RB11 chặn mục học khác ngôn ngữ lộ trình (51241)';
GO

/* =========================================
   TEST 9: SP 2.3b sp_ThongKeDoanhThuGiaSu (WHERE UTC + HAVING + LỖI NGÀY)
========================================= */
DECLARE @KqNgay TABLE (
    MaGiaSu VARCHAR(20),
    HoTenGiaSu NVARCHAR(200),
    SoGoiDaMua INT,
    TongDoanhThu DECIMAL(18, 2),
    DoanhThuTrungBinh DECIMAL(18, 2),
    TongSoBuoiDaMua INT
);
INSERT INTO @KqNgay
EXEC dbo.sp_ThongKeDoanhThuGiaSu
    @TuNgay = '2026-11-09 17:00:00',
    @DenNgay = '2026-11-10 17:00:00';

IF NOT EXISTS (SELECT 1 FROM @KqNgay WHERE MaGiaSu = 'ND002' AND TongDoanhThu = 3200000)
    THROW 52001, N'Test 9a thất bại: ND002 ngày 10/11 VN phải đạt 3.200.000.', 1;

DELETE FROM @KqNgay;
INSERT INTO @KqNgay
EXEC dbo.sp_ThongKeDoanhThuGiaSu
    @TuNgay = '2026-11-09 17:00:00',
    @DenNgay = '2026-11-10 17:00:00',
    @DoanhThuToiThieu = 4000000;
IF EXISTS (SELECT 1 FROM @KqNgay)
    THROW 52002, N'Test 9b thất bại: HAVING DoanhThuToiThieu = 4000000 phải loại hết.', 1;

BEGIN TRY
    EXEC dbo.sp_ThongKeDoanhThuGiaSu
        @TuNgay = '2026-11-11 17:00:00',
        @DenNgay = '2026-11-10 17:00:00';
    THROW 52003, N'Test 9c thất bại: phải chặn Từ ngày > Đến ngày.', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 50001 THROW;
END CATCH;
PRINT N'PASS TEST 9: SP 2.3b đúng doanh thu 3.200.000, HAVING và chặn ngày ngược (50001)';
GO

IF (SELECT COUNT(*) FROM dbo.TIEN_QUYET) <> 6
    THROW 52004, N'Dữ liệu TIEN_QUYET bị thay đổi sau test.', 1;

PRINT N'ALL RB11/RB12/2.3B TESTS PASSED';
GO
