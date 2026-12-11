-- ============================================================================
-- BTL2 - HỆ CƠ SỞ DỮ LIỆU (CO2013) - LỚP A01 - NHÓM 8
-- PHẦN 2.1: STORED PROCEDURES QUẢN LÝ GOI_CHAO_BAN (THÊM - SỬA - XÓA)
-- Phụ trách: Thái Phụng Tuấn
-- Dải mã lỗi: 51120 - 51139
-- Ghi chú thiết kế:
--   - F07: Nhận mọi tham số chuỗi (@MaGoi, @MaGiaSu, @MaNgonNgu, @TrangThaiMoBan,
--     @TenGoi, @MoTa) kiểu NVARCHAR(MAX) để trim, kiểm độ dài gốc <= 20/150/500 và
--     kiểm chỉ gồm ký tự ASCII in được (0x21..0x7E qua Latin1_General_BIN2) trước khi
--     ép sang kiểu cột, chặn triệt để cắt chuỗi và ký tự ngoài ASCII (như 'QA_é').
--   - F08: Nhận @TongHocPhi kiểu NVARCHAR(MAX) để không bị cắt hay làm tròn với chuỗi
--     dài (> 100 ký tự) hoặc số lẻ (vd REPLICATE('0',99) + '1.001'); kiểm toàn bộ ký tự
--     thuần số 0-9 trước khi bỏ số 0 đầu và chuyển về DECIMAL(12,0).
--   - Mục 8.6: Kiểm tra trùng tên gói đang mở ở bên trong transaction với UPDLOCK, HOLDLOCK
--     kết hợp với Filtered Unique Index UQ_GoiChaoBan_GiaSu_TenGoi_DangMo.
--   - Hỗ trợ gọi an toàn cả khi @@TRANCOUNT = 0 lẫn trong nested transaction (SAVE TRANSACTION).
--   - sp_XoaGoiChaoBan: CẤM xóa nếu gói đã có lượt mua trong GOI_DA_MUA;
--     CHO PHÉP xóa khi gói chưa phát sinh lượt mua nào.
-- ============================================================================
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

-- ----------------------------------------------------------------------------
-- 1. sp_ThemGoiChaoBan
-- ----------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE dbo.sp_ThemGoiChaoBan
    @MaGoi          NVARCHAR(MAX) = NULL,
    @TenGoi         NVARCHAR(MAX),
    @MoTa           NVARCHAR(MAX),
    @SoBuoi         INT,
    @TongHocPhi     NVARCHAR(MAX),
    @SoNgaySuDung   INT,
    @TrangThaiMoBan NVARCHAR(MAX) = N'DangMo',
    @MaGiaSu        NVARCHAR(MAX),
    @MaNgonNgu      NVARCHAR(MAX)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @MaGoiDaChuanHoa     NVARCHAR(MAX) = NULLIF(LTRIM(RTRIM(@MaGoi)), N'');
    DECLARE @TenGoiClean  NVARCHAR(MAX) = LTRIM(RTRIM(@TenGoi));
    DECLARE @MoTaClean    NVARCHAR(MAX) = LTRIM(RTRIM(@MoTa));
    DECLARE @HocPhiStr    NVARCHAR(MAX) = NULLIF(LTRIM(RTRIM(@TongHocPhi)), N'');
    DECLARE @TrangThaiDaChuanHoa NVARCHAR(MAX) = COALESCE(NULLIF(LTRIM(RTRIM(@TrangThaiMoBan)), N''), N'DangMo');
    DECLARE @MaGiaSuDaChuanHoa   NVARCHAR(MAX) = NULLIF(LTRIM(RTRIM(@MaGiaSu)), N'');
    DECLARE @MaNgonNguDaChuanHoa NVARCHAR(MAX) = NULLIF(LTRIM(RTRIM(@MaNgonNgu)), N'');

    IF @MaGiaSuDaChuanHoa IS NULL
        THROW 51120, N'Vui lòng chọn gia sư phụ trách gói chào bán.', 1;
    IF LEN(@MaGiaSuDaChuanHoa) > 20 OR PATINDEX(N'%[^!-~]%' COLLATE Latin1_General_BIN2, @MaGiaSuDaChuanHoa) > 0
        THROW 51121, N'Mã gia sư không hợp lệ (chỉ gồm ký tự ASCII, không khoảng trắng và tối đa 20 ký tự).', 1;
    DECLARE @MaGiaSuClean VARCHAR(20) = CAST(@MaGiaSuDaChuanHoa AS VARCHAR(20));

    DECLARE @TrangThaiGS NVARCHAR(20);
    SELECT @TrangThaiGS = u.TrangThaiTaiKhoan
    FROM dbo.GIA_SU AS gs
    JOIN dbo.NGUOI_DUNG AS u ON u.MaNguoiDung = gs.MaNguoiDung
    WHERE gs.MaNguoiDung = @MaGiaSuClean;

    IF @TrangThaiGS IS NULL
        THROW 51121, N'Mã gia sư không tồn tại trong hệ thống.', 1;
    IF @TrangThaiGS <> N'DangHoatDong'
        THROW 51122, N'RB17: Tài khoản gia sư đang bị khóa hoặc ngừng sử dụng, không thể mở gói mới.', 1;

    IF @MaNgonNguDaChuanHoa IS NULL
       OR LEN(@MaNgonNguDaChuanHoa) > 20
       OR PATINDEX(N'%[^!-~]%' COLLATE Latin1_General_BIN2, @MaNgonNguDaChuanHoa) > 0
       OR NOT EXISTS (SELECT 1 FROM dbo.NGON_NGU WHERE MaNgonNgu = CAST(@MaNgonNguDaChuanHoa AS VARCHAR(20)))
        THROW 51123, N'Ngôn ngữ được chọn không tồn tại hoặc mã không hợp lệ.', 1;
    DECLARE @MaNgonNguClean VARCHAR(20) = CAST(@MaNgonNguDaChuanHoa AS VARCHAR(20));

    IF NOT EXISTS (
        SELECT 1 FROM dbo.GIA_SU_DAY_NGON_NGU
        WHERE MaGiaSu = @MaGiaSuClean AND MaNgonNgu = @MaNgonNguClean
    )
        THROW 51124, N'Gia sư chưa đăng ký giảng dạy ngôn ngữ này trong hồ sơ chuyên môn.', 1;

    IF @TenGoiClean IS NULL OR LEN(@TenGoiClean) = 0
        THROW 51125, N'Tên gói chào bán không được để trống.', 1;
    IF LEN(@TenGoiClean) > 150
        THROW 51126, N'Tên gói chào bán không được vượt quá 150 ký tự.', 1;
    DECLARE @TenGoiVal NVARCHAR(150) = CAST(@TenGoiClean AS NVARCHAR(150));

    IF @MoTaClean IS NULL OR LEN(@MoTaClean) = 0
        THROW 51127, N'Mô tả gói chào bán là bắt buộc, không được để trống.', 1;
    IF LEN(@MoTaClean) > 500
        THROW 51128, N'Mô tả gói chào bán không được vượt quá 500 ký tự.', 1;

    IF @SoBuoi IS NULL OR @SoBuoi < 1 OR @SoBuoi > 100
        THROW 51129, N'Số buổi học phải là số nguyên từ 1 đến 100.', 1;

    IF @HocPhiStr IS NULL OR @HocPhiStr LIKE N'%[^0-9]%' COLLATE Latin1_General_BIN2
        THROW 51130, N'Tổng học phí phải là số nguyên dương lớn hơn 0 và tối đa 12 chữ số.', 1;
    DECLARE @ChuoiHocPhiDaBoSoKhongDau NVARCHAR(MAX) = SUBSTRING(@HocPhiStr, PATINDEX(N'%[^0]%' COLLATE Latin1_General_BIN2, @HocPhiStr + N'a'), LEN(@HocPhiStr));
    IF @ChuoiHocPhiDaBoSoKhongDau = N'' OR LEN(@ChuoiHocPhiDaBoSoKhongDau) > 12
        THROW 51130, N'Tổng học phí phải là số nguyên dương lớn hơn 0 và tối đa 12 chữ số.', 1;
    DECLARE @HocPhiVal DECIMAL(12,0) = TRY_CONVERT(DECIMAL(12,0), @ChuoiHocPhiDaBoSoKhongDau);
    IF @HocPhiVal IS NULL OR @HocPhiVal <= 0
        THROW 51130, N'Tổng học phí phải là số nguyên dương lớn hơn 0 và tối đa 12 chữ số.', 1;

    IF @SoNgaySuDung IS NULL OR @SoNgaySuDung < @SoBuoi
        THROW 51131, N'Số ngày sử dụng gói phải lớn hơn hoặc bằng số buổi học.', 1;
    IF @SoNgaySuDung > DATEDIFF(DAY, CONVERT(date, SYSUTCDATETIME()), CONVERT(date, '99991231', 112))
        THROW 51131, N'Số ngày sử dụng gói vượt giới hạn ngày hết hạn của hệ thống.', 1;

    IF LEN(@TrangThaiDaChuanHoa) > 20 OR @TrangThaiDaChuanHoa NOT IN (N'DangMo', N'TamNgung', N'NgungBan')
        THROW 51132, N'Trạng thái mở bán chỉ nhận DangMo, TamNgung hoặc NgungBan.', 1;
    DECLARE @TrangThaiVal NVARCHAR(20) = CAST(@TrangThaiDaChuanHoa AS NVARCHAR(20));

    IF @MaGoiDaChuanHoa IS NOT NULL
    BEGIN
        IF LEN(@MaGoiDaChuanHoa) > 20 OR PATINDEX(N'%[^!-~]%' COLLATE Latin1_General_BIN2, @MaGoiDaChuanHoa) > 0
            THROW 51134, N'Mã gói không hợp lệ (chỉ gồm ký tự ASCII, không khoảng trắng và tối đa 20 ký tự).', 1;
    END

    DECLARE @TranStarted BIT = 0;
    BEGIN TRY
        IF @@TRANCOUNT = 0
        BEGIN
            BEGIN TRANSACTION;
            SET @TranStarted = 1;
        END
        ELSE
            SAVE TRANSACTION SpThemGoiSave;

        IF @TrangThaiVal = N'DangMo' AND EXISTS (
            SELECT 1 FROM dbo.GOI_CHAO_BAN WITH (UPDLOCK, HOLDLOCK)
            WHERE MaGiaSu = @MaGiaSuClean
              AND TrangThaiMoBan = N'DangMo'
              AND TenGoi = @TenGoiVal
        )
            THROW 51133, N'Gia sư đã có một gói đang mở bán trùng tên này.', 1;

        DECLARE @MaGoiVal VARCHAR(20);
        IF @MaGoiDaChuanHoa IS NOT NULL
        BEGIN
            SET @MaGoiVal = CAST(@MaGoiDaChuanHoa AS VARCHAR(20));
            IF EXISTS (SELECT 1 FROM dbo.GOI_CHAO_BAN WITH (UPDLOCK, HOLDLOCK) WHERE MaGoi = @MaGoiVal)
                THROW 51135, N'Mã gói chào bán đã tồn tại, vui lòng chọn mã khác.', 1;
        END
        ELSE
        BEGIN
            DECLARE @NextNum INT;
            SELECT @NextNum = ISNULL(MAX(TRY_CONVERT(INT, SUBSTRING(MaGoi, 4, 17))), 0) + 1
            FROM dbo.GOI_CHAO_BAN WITH (UPDLOCK, HOLDLOCK)
            WHERE MaGoi LIKE 'GOI[0-9]%'
              AND TRY_CONVERT(INT, SUBSTRING(MaGoi, 4, 17)) IS NOT NULL;

            SET @MaGoiVal = CONCAT('GOI', RIGHT('000' + CAST(@NextNum AS VARCHAR(10)),
                CASE WHEN @NextNum >= 1000 THEN LEN(CAST(@NextNum AS VARCHAR(10))) ELSE 3 END));

            WHILE EXISTS (SELECT 1 FROM dbo.GOI_CHAO_BAN WHERE MaGoi = @MaGoiVal)
            BEGIN
                SET @NextNum += 1;
                SET @MaGoiVal = CONCAT('GOI', RIGHT('000' + CAST(@NextNum AS VARCHAR(10)),
                    CASE WHEN @NextNum >= 1000 THEN LEN(CAST(@NextNum AS VARCHAR(10))) ELSE 3 END));
            END
        END

        INSERT INTO dbo.GOI_CHAO_BAN
            (MaGoi, TenGoi, MoTa, SoBuoi, TongHocPhi, SoNgaySuDung, TrangThaiMoBan, MaGiaSu, MaNgonNgu)
        VALUES
            (@MaGoiVal, @TenGoiVal, CAST(@MoTaClean AS NVARCHAR(500)),
             @SoBuoi, @HocPhiVal, @SoNgaySuDung,
             @TrangThaiVal, @MaGiaSuClean, @MaNgonNguClean);

        IF @TranStarted = 1
            COMMIT TRANSACTION;

        SELECT g.MaGoi, g.TenGoi, g.MoTa, g.SoBuoi, g.TongHocPhi,
               g.SoNgaySuDung, g.TrangThaiMoBan, g.MaGiaSu,
               CONCAT_WS(N' ', nd.Ho, NULLIF(nd.TenDem, N''), nd.Ten) AS TenGiaSu,
               g.MaNgonNgu, nn.TenNgonNgu
        FROM dbo.GOI_CHAO_BAN AS g
        JOIN dbo.NGUOI_DUNG AS nd ON nd.MaNguoiDung = g.MaGiaSu
        JOIN dbo.NGON_NGU AS nn ON nn.MaNgonNgu = g.MaNgonNgu
        WHERE g.MaGoi = @MaGoiVal;
    END TRY
    BEGIN CATCH
        IF @TranStarted = 1 AND XACT_STATE() <> 0
            ROLLBACK TRANSACTION;
        ELSE IF @TranStarted = 0 AND XACT_STATE() = 1
            ROLLBACK TRANSACTION SpThemGoiSave;
        THROW;
    END CATCH
END;
GO

-- ----------------------------------------------------------------------------
-- 2. sp_CapNhatGoiChaoBan
-- ----------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE dbo.sp_CapNhatGoiChaoBan
    @MaGoi          NVARCHAR(MAX),
    @TenGoi         NVARCHAR(MAX),
    @MoTa           NVARCHAR(MAX),
    @SoBuoi         INT,
    @TongHocPhi     NVARCHAR(MAX),
    @SoNgaySuDung   INT,
    @TrangThaiMoBan NVARCHAR(MAX),
    @MaGiaSu        NVARCHAR(MAX),
    @MaNgonNgu      NVARCHAR(MAX)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @MaGoiDaChuanHoa     NVARCHAR(MAX) = NULLIF(LTRIM(RTRIM(@MaGoi)), N'');
    DECLARE @TenGoiClean  NVARCHAR(MAX) = LTRIM(RTRIM(@TenGoi));
    DECLARE @MoTaClean    NVARCHAR(MAX) = LTRIM(RTRIM(@MoTa));
    DECLARE @HocPhiStr    NVARCHAR(MAX) = NULLIF(LTRIM(RTRIM(@TongHocPhi)), N'');
    DECLARE @TrangThaiDaChuanHoa NVARCHAR(MAX) = NULLIF(LTRIM(RTRIM(@TrangThaiMoBan)), N'');
    DECLARE @MaGiaSuDaChuanHoa   NVARCHAR(MAX) = NULLIF(LTRIM(RTRIM(@MaGiaSu)), N'');
    DECLARE @MaNgonNguDaChuanHoa NVARCHAR(MAX) = NULLIF(LTRIM(RTRIM(@MaNgonNgu)), N'');

    IF @MaGoiDaChuanHoa IS NULL
        THROW 51136, N'Vui lòng cung cấp mã gói chào bán cần cập nhật.', 1;
    IF LEN(@MaGoiDaChuanHoa) > 20 OR PATINDEX(N'%[^!-~]%' COLLATE Latin1_General_BIN2, @MaGoiDaChuanHoa) > 0
        THROW 51134, N'Mã gói không hợp lệ (chỉ gồm ký tự ASCII, không khoảng trắng và tối đa 20 ký tự).', 1;
    DECLARE @MaGoiVal VARCHAR(20) = CAST(@MaGoiDaChuanHoa AS VARCHAR(20));

    IF @MaGiaSuDaChuanHoa IS NULL
        THROW 51120, N'Vui lòng chọn gia sư phụ trách gói chào bán.', 1;
    IF LEN(@MaGiaSuDaChuanHoa) > 20 OR PATINDEX(N'%[^!-~]%' COLLATE Latin1_General_BIN2, @MaGiaSuDaChuanHoa) > 0
        THROW 51121, N'Mã gia sư không hợp lệ (chỉ gồm ký tự ASCII, không khoảng trắng và tối đa 20 ký tự).', 1;
    DECLARE @MaGiaSuClean VARCHAR(20) = CAST(@MaGiaSuDaChuanHoa AS VARCHAR(20));

    IF @MaNgonNguDaChuanHoa IS NULL
       OR LEN(@MaNgonNguDaChuanHoa) > 20
       OR PATINDEX(N'%[^!-~]%' COLLATE Latin1_General_BIN2, @MaNgonNguDaChuanHoa) > 0
       OR NOT EXISTS (SELECT 1 FROM dbo.NGON_NGU WHERE MaNgonNgu = CAST(@MaNgonNguDaChuanHoa AS VARCHAR(20)))
        THROW 51123, N'Ngôn ngữ được chọn không tồn tại hoặc mã không hợp lệ.', 1;
    DECLARE @MaNgonNguClean VARCHAR(20) = CAST(@MaNgonNguDaChuanHoa AS VARCHAR(20));

    DECLARE @TrangThaiGS NVARCHAR(20);
    SELECT @TrangThaiGS = u.TrangThaiTaiKhoan
    FROM dbo.GIA_SU AS gs
    JOIN dbo.NGUOI_DUNG AS u ON u.MaNguoiDung = gs.MaNguoiDung
    WHERE gs.MaNguoiDung = @MaGiaSuClean;

    IF @TrangThaiGS IS NULL
        THROW 51121, N'Mã gia sư không tồn tại trong hệ thống.', 1;
    IF @TrangThaiGS <> N'DangHoatDong'
        THROW 51122, N'RB17: Tài khoản gia sư đang bị khóa hoặc ngừng sử dụng, không thể cập nhật gói.', 1;

    IF NOT EXISTS (
        SELECT 1 FROM dbo.GIA_SU_DAY_NGON_NGU
        WHERE MaGiaSu = @MaGiaSuClean AND MaNgonNgu = @MaNgonNguClean
    )
        THROW 51124, N'Gia sư chưa đăng ký giảng dạy ngôn ngữ này trong hồ sơ chuyên môn.', 1;

    IF @TenGoiClean IS NULL OR LEN(@TenGoiClean) = 0
        THROW 51125, N'Tên gói chào bán không được để trống.', 1;
    IF LEN(@TenGoiClean) > 150
        THROW 51126, N'Tên gói chào bán không được vượt quá 150 ký tự.', 1;
    DECLARE @TenGoiVal NVARCHAR(150) = CAST(@TenGoiClean AS NVARCHAR(150));

    IF @MoTaClean IS NULL OR LEN(@MoTaClean) = 0
        THROW 51127, N'Mô tả gói chào bán là bắt buộc, không được để trống.', 1;
    IF LEN(@MoTaClean) > 500
        THROW 51128, N'Mô tả gói chào bán không được vượt quá 500 ký tự.', 1;

    IF @SoBuoi IS NULL OR @SoBuoi < 1 OR @SoBuoi > 100
        THROW 51129, N'Số buổi học phải là số nguyên từ 1 đến 100.', 1;

    IF @HocPhiStr IS NULL OR @HocPhiStr LIKE N'%[^0-9]%' COLLATE Latin1_General_BIN2
        THROW 51130, N'Tổng học phí phải là số nguyên dương lớn hơn 0 và tối đa 12 chữ số.', 1;
    DECLARE @ChuoiHocPhiDaBoSoKhongDau NVARCHAR(MAX) = SUBSTRING(@HocPhiStr, PATINDEX(N'%[^0]%' COLLATE Latin1_General_BIN2, @HocPhiStr + N'a'), LEN(@HocPhiStr));
    IF @ChuoiHocPhiDaBoSoKhongDau = N'' OR LEN(@ChuoiHocPhiDaBoSoKhongDau) > 12
        THROW 51130, N'Tổng học phí phải là số nguyên dương lớn hơn 0 và tối đa 12 chữ số.', 1;
    DECLARE @HocPhiVal DECIMAL(12,0) = TRY_CONVERT(DECIMAL(12,0), @ChuoiHocPhiDaBoSoKhongDau);
    IF @HocPhiVal IS NULL OR @HocPhiVal <= 0
        THROW 51130, N'Tổng học phí phải là số nguyên dương lớn hơn 0 và tối đa 12 chữ số.', 1;

    IF @SoNgaySuDung IS NULL OR @SoNgaySuDung < @SoBuoi
        THROW 51131, N'Số ngày sử dụng gói phải lớn hơn hoặc bằng số buổi học.', 1;
    IF @SoNgaySuDung > DATEDIFF(DAY, CONVERT(date, SYSUTCDATETIME()), CONVERT(date, '99991231', 112))
        THROW 51131, N'Số ngày sử dụng gói vượt giới hạn ngày hết hạn của hệ thống.', 1;

    IF @TrangThaiDaChuanHoa IS NULL OR LEN(@TrangThaiDaChuanHoa) > 20 OR @TrangThaiDaChuanHoa NOT IN (N'DangMo', N'TamNgung', N'NgungBan')
        THROW 51132, N'Trạng thái mở bán chỉ nhận DangMo, TamNgung hoặc NgungBan.', 1;
    DECLARE @TrangThaiVal NVARCHAR(20) = CAST(@TrangThaiDaChuanHoa AS NVARCHAR(20));

    DECLARE @TranStarted BIT = 0;
    BEGIN TRY
        IF @@TRANCOUNT = 0
        BEGIN
            BEGIN TRANSACTION;
            SET @TranStarted = 1;
        END
        ELSE
            SAVE TRANSACTION SpCapNhatGoiSave;

        DECLARE @GiaSuCu VARCHAR(20), @NgonNguCu VARCHAR(20);
        SELECT @GiaSuCu = MaGiaSu, @NgonNguCu = MaNgonNgu
        FROM dbo.GOI_CHAO_BAN WITH (UPDLOCK, HOLDLOCK)
        WHERE MaGoi = @MaGoiVal;

        IF @GiaSuCu IS NULL
            THROW 51136, N'Không tìm thấy gói chào bán cần cập nhật.', 1;

        IF (@MaGiaSuClean <> @GiaSuCu OR @MaNgonNguClean <> @NgonNguCu)
           AND EXISTS (SELECT 1 FROM dbo.GOI_DA_MUA WITH (HOLDLOCK) WHERE MaGoi = @MaGoiVal)
            THROW 51105, N'RB04/RB05: Không thể đổi gia sư hoặc ngôn ngữ của gói chào bán đã có học viên mua.', 1;

        IF @TrangThaiVal = N'DangMo' AND EXISTS (
            SELECT 1 FROM dbo.GOI_CHAO_BAN WITH (UPDLOCK, HOLDLOCK)
            WHERE MaGiaSu = @MaGiaSuClean
              AND TrangThaiMoBan = N'DangMo'
              AND TenGoi = @TenGoiVal
              AND MaGoi <> @MaGoiVal
        )
            THROW 51133, N'Gia sư đã có một gói đang mở bán khác trùng tên này.', 1;

        UPDATE dbo.GOI_CHAO_BAN
        SET TenGoi         = @TenGoiVal,
            MoTa           = CAST(@MoTaClean AS NVARCHAR(500)),
            SoBuoi         = @SoBuoi,
            TongHocPhi     = @HocPhiVal,
            SoNgaySuDung   = @SoNgaySuDung,
            TrangThaiMoBan = @TrangThaiVal,
            MaGiaSu        = @MaGiaSuClean,
            MaNgonNgu      = @MaNgonNguClean
        WHERE MaGoi = @MaGoiVal;

        IF @TranStarted = 1
            COMMIT TRANSACTION;

        SELECT g.MaGoi, g.TenGoi, g.MoTa, g.SoBuoi, g.TongHocPhi,
               g.SoNgaySuDung, g.TrangThaiMoBan, g.MaGiaSu,
               CONCAT_WS(N' ', nd.Ho, NULLIF(nd.TenDem, N''), nd.Ten) AS TenGiaSu,
               g.MaNgonNgu, nn.TenNgonNgu
        FROM dbo.GOI_CHAO_BAN AS g
        JOIN dbo.NGUOI_DUNG AS nd ON nd.MaNguoiDung = g.MaGiaSu
        JOIN dbo.NGON_NGU AS nn ON nn.MaNgonNgu = g.MaNgonNgu
        WHERE g.MaGoi = @MaGoiVal;
    END TRY
    BEGIN CATCH
        IF @TranStarted = 1 AND XACT_STATE() <> 0
            ROLLBACK TRANSACTION;
        ELSE IF @TranStarted = 0 AND XACT_STATE() = 1
            ROLLBACK TRANSACTION SpCapNhatGoiSave;
        THROW;
    END CATCH
END;
GO

-- ----------------------------------------------------------------------------
-- 3. sp_XoaGoiChaoBan
--    Cấm xóa khi gói đã có lượt mua (bảo toàn RB05 & lịch sử giao dịch);
--    Cho phép xóa khi gói chưa có lượt mua nào (dọn bản nháp / tạo nhầm).
-- ----------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE dbo.sp_XoaGoiChaoBan
    @MaGoi NVARCHAR(MAX)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @MaGoiDaChuanHoa NVARCHAR(MAX) = NULLIF(LTRIM(RTRIM(@MaGoi)), N'');
    IF @MaGoiDaChuanHoa IS NULL
        THROW 51136, N'Vui lòng cung cấp mã gói chào bán cần xóa.', 1;
    IF LEN(@MaGoiDaChuanHoa) > 20 OR PATINDEX(N'%[^!-~]%' COLLATE Latin1_General_BIN2, @MaGoiDaChuanHoa) > 0
        THROW 51134, N'Mã gói không hợp lệ (chỉ gồm ký tự ASCII, không khoảng trắng và tối đa 20 ký tự).', 1;
    DECLARE @MaGoiVal VARCHAR(20) = CAST(@MaGoiDaChuanHoa AS VARCHAR(20));

    DECLARE @TranStarted BIT = 0;
    BEGIN TRY
        IF @@TRANCOUNT = 0
        BEGIN
            BEGIN TRANSACTION;
            SET @TranStarted = 1;
        END
        ELSE
            SAVE TRANSACTION SpXoaGoiSave;

        IF NOT EXISTS (SELECT 1 FROM dbo.GOI_CHAO_BAN WITH (UPDLOCK, HOLDLOCK) WHERE MaGoi = @MaGoiVal)
            THROW 51136, N'Không tìm thấy gói chào bán cần xóa.', 1;

        DECLARE @SoLuotMua INT = 0;
        SELECT @SoLuotMua = COUNT(*)
        FROM dbo.GOI_DA_MUA WITH (HOLDLOCK)
        WHERE MaGoi = @MaGoiVal;

        IF @SoLuotMua > 0
        BEGIN
            DECLARE @Msg NVARCHAR(300) = CONCAT(
                N'Không thể xóa gói ', @MaGoiVal, N' vì đã có ', @SoLuotMua,
                N' lượt học viên mua. Vui lòng chuyển trạng thái sang NgungBan để bảo toàn lịch sử giao dịch.'
            );
            THROW 51137, @Msg, 1;
        END

        DELETE FROM dbo.GOI_CHAO_BAN
        WHERE MaGoi = @MaGoiVal;

        IF @TranStarted = 1
            COMMIT TRANSACTION;

        SELECT @MaGoiVal AS MaGoiDaXoa;
    END TRY
    BEGIN CATCH
        IF @TranStarted = 1 AND XACT_STATE() <> 0
            ROLLBACK TRANSACTION;
        ELSE IF @TranStarted = 0 AND XACT_STATE() = 1
            ROLLBACK TRANSACTION SpXoaGoiSave;
        THROW;
    END CATCH
END;
GO
