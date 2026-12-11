-- Ca của Duy để Trí ghép vào 10_demo_test_cases.sql.
-- Chạy trên DB test sau seed B01–B07, seed B09–B11 của Tuấn và SP 06.
SET NOCOUNT ON;
SET XACT_ABORT OFF;

IF (SELECT COUNT(*) FROM dbo.NGUOI_DUNG) < 12
    OR (SELECT COUNT(*) FROM dbo.NGUOI_DUNG_SDT) < 6
    OR (SELECT COUNT(*) FROM dbo.HOC_VIEN) < 8
    OR (SELECT COUNT(*) FROM dbo.GIA_SU) < 8
    OR (SELECT COUNT(*) FROM dbo.CHUNG_CHI) < 5
    OR (SELECT COUNT(*) FROM dbo.NGON_NGU) < 5
    OR (SELECT COUNT(*) FROM dbo.GIA_SU_DAY_NGON_NGU) < 10
    THROW 51240, N'TAI_KHOAN-01: Thiếu dữ liệu mẫu B01–B07.', 1;

IF NOT EXISTS (
    SELECT 1 FROM dbo.NGUOI_DUNG AS nd
    JOIN dbo.GIA_SU AS gs ON gs.MaNguoiDung = nd.MaNguoiDung
    JOIN dbo.HOC_VIEN AS hv ON hv.MaNguoiDung = nd.MaNguoiDung
    WHERE nd.MaNguoiDung = 'ND002' AND nd.TrangThaiTaiKhoan = N'DangHoatDong'
) OR EXISTS (
    SELECT 1 FROM dbo.NGUOI_DUNG AS nd
    WHERE NOT EXISTS (SELECT 1 FROM dbo.GIA_SU AS gs WHERE gs.MaNguoiDung = nd.MaNguoiDung)
      AND NOT EXISTS (SELECT 1 FROM dbo.HOC_VIEN AS hv WHERE hv.MaNguoiDung = nd.MaNguoiDung)
) OR (SELECT COUNT(DISTINCT nd.TrangThaiTaiKhoan) FROM dbo.NGUOI_DUNG AS nd
      JOIN dbo.GIA_SU AS gs ON gs.MaNguoiDung = nd.MaNguoiDung
      WHERE nd.MaNguoiDung IN ('ND002', 'ND009', 'ND010')) <> 3
    THROW 51241, N'TAI_KHOAN-02: Thiếu tài khoản hai vai trò hoặc trạng thái gia sư cho ca RB17.', 1;

IF EXISTS (
    SELECT 1 FROM dbo.GOI_CHAO_BAN AS g
    WHERE NOT EXISTS (
        SELECT 1 FROM dbo.GIA_SU_DAY_NGON_NGU AS d
        WHERE d.MaGiaSu = g.MaGiaSu AND d.MaNgonNgu = g.MaNgonNgu
    )
) THROW 51242, N'TAI_KHOAN-03: Có gói mẫu dùng cặp gia sư–ngôn ngữ chưa đăng ký.', 1;
PRINT N'PASS TAI_KHOAN-01–03: số dòng, vai trò, trạng thái, cặp gia sư–ngôn ngữ.';

-- Mỗi phép ghi đều rollback, kể cả khi ràng buộc đáng lẽ chặn lại cho phép ghi.
DECLARE @Invalid TABLE (CaseName NVARCHAR(80), SqlText NVARCHAR(1000), ErrorNumber INT);
INSERT @Invalid VALUES
    (N'email trùng', N'UPDATE dbo.NGUOI_DUNG SET EmailDangNhap = (SELECT EmailDangNhap FROM dbo.NGUOI_DUNG WHERE MaNguoiDung = ''ND001'') WHERE MaNguoiDung = ''ND002'';', 2627),
    (N'email sai định dạng', N'UPDATE dbo.NGUOI_DUNG SET EmailDangNhap = N''sai'' WHERE MaNguoiDung = ''ND001'';', 547),
    (N'trạng thái tài khoản sai', N'UPDATE dbo.NGUOI_DUNG SET TrangThaiTaiKhoan = N''Sai'' WHERE MaNguoiDung = ''ND001'';', 547),
    (N'kinh nghiệm âm', N'UPDATE dbo.GIA_SU SET SoNamKinhNghiem = -1 WHERE MaNguoiDung = ''ND002'';', 547),
    (N'chứng chỉ hết hạn ngày cấp', N'UPDATE dbo.CHUNG_CHI SET NgayHetHan = NgayCap WHERE MaChungChi = ''CC001'';', 547),
    (N'tên ngôn ngữ trùng', N'UPDATE dbo.NGON_NGU SET TenNgonNgu = (SELECT TenNgonNgu FROM dbo.NGON_NGU WHERE MaNgonNgu = ''NN01'') WHERE MaNgonNgu = ''NN02'';', 2627),
    (N'khóa vai trò mồ côi', N'INSERT dbo.HOC_VIEN (MaNguoiDung, NhuCauHocTap, HinhThucHocUaThich, TrinhDoHienTai) VALUES (''TEST_GOI_KHONG_CO'', N''Giao tiếp'', N''Trực tuyến'', N''A1'');', 547),
    (N'khoảng giá đảo', N'EXEC dbo.sp_TimKiemGoiChaoBan @GiaMin = 2, @GiaMax = 1;', 51230),
    (N'giá âm', N'EXEC dbo.sp_TimKiemGoiChaoBan @GiaMin = -1;', 51230),
    (N'trạng thái mở bán sai', N'EXEC dbo.sp_TimKiemGoiChaoBan @TrangThaiMoBan = N''Sai'';', 51231),
    (N'tiêu chí sắp xếp sai', N'EXEC dbo.sp_TimKiemGoiChaoBan @TieuChiSapXep = ''Sai'';', 51232);

DECLARE @CaseName NVARCHAR(80), @SqlText NVARCHAR(1000), @Expected INT, @Actual INT, @Failure NVARCHAR(2048);
DECLARE invalid_cases CURSOR LOCAL FAST_FORWARD FOR SELECT CaseName, SqlText, ErrorNumber FROM @Invalid;
OPEN invalid_cases;
FETCH NEXT FROM invalid_cases INTO @CaseName, @SqlText, @Expected;
WHILE @@FETCH_STATUS = 0
BEGIN
    SET @Actual = NULL;
    BEGIN TRANSACTION;
    BEGIN TRY
        EXEC sys.sp_executesql @SqlText;
    END TRY
    BEGIN CATCH
        SET @Actual = ERROR_NUMBER();
    END CATCH;
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;

    IF @Actual IS NULL OR @Actual <> @Expected
    BEGIN
        CLOSE invalid_cases;
        DEALLOCATE invalid_cases;
        SET @Failure = CONCAT(N'TAI_KHOAN-04: ', @CaseName, N'. Cần lỗi ', @Expected, N', nhận ', COALESCE(CONVERT(VARCHAR(12), @Actual), '0'));
        THROW 51243, @Failure, 1;
    END;
    FETCH NEXT FROM invalid_cases INTO @CaseName, @SqlText, @Expected;
END;
CLOSE invalid_cases;
DEALLOCATE invalid_cases;
PRINT N'PASS TAI_KHOAN-04: 11 ca bị từ chối với mã lỗi dự kiến.';

CREATE TABLE #KetQuaTimKiemGoi (
    RowNo INT IDENTITY(1,1), MaGoi VARCHAR(20), TenGoi NVARCHAR(150), MoTa NVARCHAR(500), SoBuoi INT,
    TongHocPhi DECIMAL(12,0), SoNgaySuDung INT, TrangThaiMoBan NVARCHAR(20), MaGiaSu VARCHAR(20),
    TenGiaSu NVARCHAR(202), MaNgonNgu VARCHAR(20), TenNgonNgu NVARCHAR(100)
);

INSERT #KetQuaTimKiemGoi EXEC dbo.sp_TimKiemGoiChaoBan @TieuChiSapXep = NULL;
IF (SELECT COUNT(*) FROM #KetQuaTimKiemGoi) <> (SELECT COUNT(*) FROM dbo.GOI_CHAO_BAN)
    OR NOT EXISTS (SELECT 1 FROM #KetQuaTimKiemGoi WHERE MaGoi = 'GOI001' AND TenGiaSu = N'Trần Thị Bình' AND TenNgonNgu = N'Tiếng Anh')
    THROW 51244, N'TAI_KHOAN-05: Kết quả mặc định hoặc tên ghép sai.', 1;

TRUNCATE TABLE #KetQuaTimKiemGoi;
INSERT #KetQuaTimKiemGoi EXEC dbo.sp_TimKiemGoiChaoBan @TuKhoa = N' IELTS ', @MaNgonNgu = 'NN01',
    @GiaMin = 3500000, @GiaMax = 3600000, @TrangThaiMoBan = N'DangMo', @TieuChiSapXep = 'GiaGiam';
IF (SELECT STRING_AGG(MaGoi, ',') WITHIN GROUP (ORDER BY RowNo) FROM #KetQuaTimKiemGoi) <> 'GOI002,GOI001'
    OR (SELECT COUNT(*) FROM #KetQuaTimKiemGoi) <> 2
    THROW 51245, N'TAI_KHOAN-06: Tổ hợp từ khóa, ngôn ngữ, trạng thái, biên giá và sắp xếp sai.', 1;

TRUNCATE TABLE #KetQuaTimKiemGoi;
INSERT #KetQuaTimKiemGoi EXEC dbo.sp_TimKiemGoiChaoBan @TuKhoa = N'Chấm sửa';
IF NOT EXISTS (SELECT 1 FROM #KetQuaTimKiemGoi WHERE MaGoi = 'GOI002')
    THROW 51246, N'TAI_KHOAN-07: Không tìm được cụm từ trong mô tả.', 1;

TRUNCATE TABLE #KetQuaTimKiemGoi;
INSERT #KetQuaTimKiemGoi EXEC dbo.sp_TimKiemGoiChaoBan @TuKhoa = N'goi-khong-ton-tai';
IF EXISTS (SELECT 1 FROM #KetQuaTimKiemGoi)
    THROW 51247, N'TAI_KHOAN-08: Từ khóa không khớp phải trả 0 dòng.', 1;

DECLARE @Sort VARCHAR(20);
DECLARE sort_cases CURSOR LOCAL FAST_FORWARD FOR
    SELECT SortKey FROM (VALUES ('TenGoi'), ('GiaTang'), ('GiaGiam'), ('SoBuoiTang'), ('SoBuoiGiam')) AS keys(SortKey);
OPEN sort_cases;
FETCH NEXT FROM sort_cases INTO @Sort;
WHILE @@FETCH_STATUS = 0
BEGIN
    TRUNCATE TABLE #KetQuaTimKiemGoi;
    INSERT #KetQuaTimKiemGoi EXEC dbo.sp_TimKiemGoiChaoBan @TieuChiSapXep = @Sort;
    IF EXISTS (
        SELECT 1 FROM (
            SELECT MaGoi, ROW_NUMBER() OVER (ORDER BY RowNo) AS Ordinal FROM #KetQuaTimKiemGoi
        ) AS actual
        JOIN (
            SELECT MaGoi, ROW_NUMBER() OVER (ORDER BY
                CASE WHEN @Sort = 'TenGoi' THEN TenGoi END,
                CASE WHEN @Sort = 'GiaTang' THEN TongHocPhi END ASC,
                CASE WHEN @Sort = 'GiaGiam' THEN TongHocPhi END DESC,
                CASE WHEN @Sort = 'SoBuoiTang' THEN SoBuoi END ASC,
                CASE WHEN @Sort = 'SoBuoiGiam' THEN SoBuoi END DESC, MaGoi) AS Ordinal
            FROM dbo.GOI_CHAO_BAN
        ) AS expected ON expected.Ordinal = actual.Ordinal
        WHERE expected.MaGoi <> actual.MaGoi
    ) OR (SELECT COUNT(*) FROM #KetQuaTimKiemGoi) <> (SELECT COUNT(*) FROM dbo.GOI_CHAO_BAN)
    BEGIN
        CLOSE sort_cases;
        DEALLOCATE sort_cases;
        SET @Failure = CONCAT(N'TAI_KHOAN-09: Sai thứ tự hoặc số dòng với ', @Sort);
        THROW 51248, @Failure, 1;
    END;
    FETCH NEXT FROM sort_cases INTO @Sort;
END;
CLOSE sort_cases;
DEALLOCATE sort_cases;
DROP TABLE #KetQuaTimKiemGoi;
PRINT N'PASS TAI_KHOAN-05–09: JOIN, lọc, kết quả rỗng và cả 5 kiểu sắp xếp.';
GO

-- T01 (F01/F02): Tìm nguyên văn ký tự đặc biệt của LIKE và ghép tên đệm NULL/rỗng/toàn dấu cách.
SET NOCOUNT ON;
CREATE TABLE #KetQuaTimKiemGoi (
    RowNo INT IDENTITY(1,1), MaGoi VARCHAR(20), TenGoi NVARCHAR(150), MoTa NVARCHAR(500), SoBuoi INT,
    TongHocPhi DECIMAL(12,0), SoNgaySuDung INT, TrangThaiMoBan NVARCHAR(20), MaGiaSu VARCHAR(20),
    TenGiaSu NVARCHAR(202), MaNgonNgu VARCHAR(20), TenNgonNgu NVARCHAR(100)
);

BEGIN TRY
    BEGIN TRANSACTION;

    INSERT INTO dbo.GOI_CHAO_BAN
        (MaGoi, TenGoi, MoTa, SoBuoi, TongHocPhi, SoNgaySuDung, TrangThaiMoBan, MaGiaSu, MaNgonNgu)
    VALUES
        ('TEST_GOI_PCT',    N'Gói 100% thực hành',     N'Giảm 100% học phí thử',  4, 1500000, 30, N'DangMo',   'ND002', 'NN01'),
        ('TEST_GOI_PERCENT_X',      N'Gói 100X thực hành',     N'Mẫu đối chứng không %',  4, 1500000, 30, N'DangMo',   'ND002', 'NN01'),
        ('TEST_GOI_UND',    N'Gói under_score A',      N'Từ khóa có under_score', 5, 2200000, 30, N'DangMo',   'ND003', 'NN01'),
        ('TEST_GOI_UND_X',     N'Gói underXscore A',      N'Từ khóa có underXscore', 5, 2200000, 30, N'DangMo',   'ND003', 'NN01'),
        ('TEST_GOI_BRK',    N'Gói [abc] mở rộng',      N'Chứa cặp [abc] gốc',     6, 2600000, 30, N'DangMo',   'ND002', 'NN01'),
        ('TEST_GOI_EMPTY_BRK',  N'Gói [] rỗng',            N'Chứa cặp [] nguyên văn', 7, 2900000, 30, N'TamNgung', 'ND002', 'NN01'),
        ('TEST_GOI_COMBO',  N'Gói %_[] kết hợp',       N'Tổng hợp %_[] trong mô tả', 8, 3400000, 30, N'DangMo', 'ND003', 'NN01'),
        ('TEST_GOI_OPEN_BRK',  N'Gói chỉ có [ mở',        N'Dấu ngoặc [ đơn lẻ',     3, 1200000, 20, N'DangMo',   'ND002', 'NN01'),
        ('TEST_GOI_CLOSE_BRK', N'Gói chỉ có ] đóng',      N'Dấu ngoặc ] đơn lẻ',     3, 1200000, 20, N'NgungBan', 'ND002', 'NN01'),
        ('TEST_GOI_DESC',   N'Gói chữ thường',         N'Mô tả chứa [ và % và _', 9, 3600000, 45, N'DangMo',   'ND003', 'NN01');

    DECLARE @Keywords TABLE (Id INT IDENTITY(1,1), Kw NVARCHAR(150) NULL);
    INSERT INTO @Keywords (Kw) VALUES
        (NULL), (N''), (N'   '), (N'IELTS'), (N'%'), (N'_'), (N'['), (N']'),
        (N'[abc]'), (N'[^a]'), (N'[a-z]'), (N'[]'), (N'%_[]'), (N'100%'), (N'under_score');

    DECLARE @Sorts TABLE (SortKey VARCHAR(20));
    INSERT INTO @Sorts (SortKey) VALUES ('TenGoi'), ('GiaTang'), ('GiaGiam'), ('SoBuoiTang'), ('SoBuoiGiam');

    DECLARE @Filters TABLE (FilterId INT, Lang VARCHAR(20) NULL, MinP DECIMAL(12,0) NULL, MaxP DECIMAL(12,0) NULL, Status NVARCHAR(20) NULL);
    INSERT INTO @Filters VALUES
        (1, NULL, NULL, NULL, NULL),
        (2, 'NN01', 1000000, 3600000, NULL),
        (3, NULL, NULL, NULL, N'DangMo');

    DECLARE @TuKhoa NVARCHAR(150), @TuKhoaDaChuanHoa NVARCHAR(150), @SortKey VARCHAR(20),
            @Lang VARCHAR(20), @MinP DECIMAL(12,0), @MaxP DECIMAL(12,0), @Status NVARCHAR(20),
            @FilterId INT, @LiteralMsg NVARCHAR(500);

    DECLARE lit_cursor CURSOR LOCAL FAST_FORWARD FOR
        SELECT k.Kw, s.SortKey, f.FilterId, f.Lang, f.MinP, f.MaxP, f.Status
        FROM @Keywords AS k CROSS JOIN @Sorts AS s CROSS JOIN @Filters AS f;
    OPEN lit_cursor;
    FETCH NEXT FROM lit_cursor INTO @TuKhoa, @SortKey, @FilterId, @Lang, @MinP, @MaxP, @Status;

    WHILE @@FETCH_STATUS = 0
    BEGIN
        TRUNCATE TABLE #KetQuaTimKiemGoi;
        INSERT INTO #KetQuaTimKiemGoi
        EXEC dbo.sp_TimKiemGoiChaoBan
            @TuKhoa = @TuKhoa, @MaNgonNgu = @Lang, @GiaMin = @MinP,
            @GiaMax = @MaxP, @TrangThaiMoBan = @Status, @TieuChiSapXep = @SortKey;

        SET @TuKhoaDaChuanHoa = NULLIF(LTRIM(RTRIM(@TuKhoa)), N'');

        IF EXISTS (
            SELECT 1
            FROM (
                SELECT RowNo AS Ordinal, MaGoi, TenGoi, MoTa, SoBuoi, TongHocPhi, TenGiaSu
                FROM #KetQuaTimKiemGoi
            ) AS actual
            FULL OUTER JOIN (
                SELECT ROW_NUMBER() OVER (ORDER BY
                    CASE WHEN @SortKey = 'GiaTang' THEN g.TongHocPhi END ASC,
                    CASE WHEN @SortKey = 'GiaGiam' THEN g.TongHocPhi END DESC,
                    CASE WHEN @SortKey = 'SoBuoiTang' THEN g.SoBuoi END ASC,
                    CASE WHEN @SortKey = 'SoBuoiGiam' THEN g.SoBuoi END DESC,
                    CASE WHEN @SortKey = 'TenGoi' THEN g.TenGoi END ASC,
                    g.MaGoi ASC) AS Ordinal,
                    g.MaGoi, g.TenGoi, g.MoTa, g.SoBuoi, g.TongHocPhi,
                    CONCAT_WS(N' ', nd.Ho, NULLIF(nd.TenDem, N''), nd.Ten) AS TenGiaSu
                FROM dbo.GOI_CHAO_BAN AS g
                JOIN dbo.NGUOI_DUNG AS nd ON nd.MaNguoiDung = g.MaGiaSu
                WHERE (@TuKhoaDaChuanHoa IS NULL OR CHARINDEX(@TuKhoaDaChuanHoa, g.TenGoi) > 0 OR CHARINDEX(@TuKhoaDaChuanHoa, g.MoTa) > 0)
                  AND (@Lang IS NULL OR g.MaNgonNgu = @Lang)
                  AND (@MinP IS NULL OR g.TongHocPhi >= @MinP)
                  AND (@MaxP IS NULL OR g.TongHocPhi <= @MaxP)
                  AND (@Status IS NULL OR g.TrangThaiMoBan = @Status)
            ) AS expected ON expected.Ordinal = actual.Ordinal
            WHERE actual.MaGoi IS NULL OR expected.MaGoi IS NULL
               OR actual.MaGoi <> expected.MaGoi
               OR actual.TenGoi <> expected.TenGoi
               OR actual.MoTa <> expected.MoTa
               OR actual.SoBuoi <> expected.SoBuoi
               OR actual.TongHocPhi <> expected.TongHocPhi
               OR actual.TenGiaSu <> expected.TenGiaSu
        )
        BEGIN
            CLOSE lit_cursor;
            DEALLOCATE lit_cursor;
            SET @LiteralMsg = CONCAT(N'TAI_KHOAN-10: Sai tìm nguyên văn với từ khóa=[', COALESCE(@TuKhoa, N'<NULL>'), N'], sort=', @SortKey, N', filter=', @FilterId);
            THROW 51249, @LiteralMsg, 1;
        END;

        FETCH NEXT FROM lit_cursor INTO @TuKhoa, @SortKey, @FilterId, @Lang, @MinP, @MaxP, @Status;
    END;
    CLOSE lit_cursor;
    DEALLOCATE lit_cursor;

    ROLLBACK TRANSACTION;
    PRINT N'PASS TAI_KHOAN-10: 225 tổ hợp tìm kiếm nguyên văn (%, _, [, ], [], [^a], [a-z]) khớp CHARINDEX trên đủ 5 sort và 3 filter.';

    -- TAI_KHOAN-11 (F02): Ghép tên gia sư với TenDem = NULL, rỗng, chỉ dấu cách và có chữ trên đủ 5 nhánh sort.
    BEGIN TRANSACTION;

    DECLARE @NameCases TABLE (CaseId INT, MidName NVARCHAR(100) NULL, ExpectedName NVARCHAR(202));
    INSERT INTO @NameCases VALUES
        (1, NULL,    N'Trần Bình'),
        (2, N'',     N'Trần Bình'),
        (3, N'   ',  N'Trần Bình'),
        (4, N'Văn',  N'Trần Văn Bình');

    DECLARE @MidName NVARCHAR(100), @ExpectedName NVARCHAR(202), @CaseId INT, @NameMsg NVARCHAR(500);
    DECLARE name_cursor CURSOR LOCAL FAST_FORWARD FOR
        SELECT n.CaseId, n.MidName, n.ExpectedName, s.SortKey
        FROM @NameCases AS n CROSS JOIN @Sorts AS s;
    OPEN name_cursor;
    FETCH NEXT FROM name_cursor INTO @CaseId, @MidName, @ExpectedName, @SortKey;

    WHILE @@FETCH_STATUS = 0
    BEGIN
        UPDATE dbo.NGUOI_DUNG SET TenDem = @MidName WHERE MaNguoiDung = 'ND002';

        TRUNCATE TABLE #KetQuaTimKiemGoi;
        INSERT INTO #KetQuaTimKiemGoi
        EXEC dbo.sp_TimKiemGoiChaoBan @MaNgonNgu = 'NN01', @TieuChiSapXep = @SortKey;

        IF NOT EXISTS (SELECT 1 FROM #KetQuaTimKiemGoi WHERE MaGiaSu = 'ND002')
           OR EXISTS (
               SELECT 1 FROM #KetQuaTimKiemGoi
               WHERE MaGiaSu = 'ND002'
                 AND (TenGiaSu <> @ExpectedName OR DATALENGTH(TenGiaSu) <> DATALENGTH(@ExpectedName))
           )
        BEGIN
            CLOSE name_cursor;
            DEALLOCATE name_cursor;
            SET @NameMsg = CONCAT(N'TAI_KHOAN-11: Sai ghép TenGiaSu ở case=', @CaseId, N', sort=', @SortKey);
            THROW 51250, @NameMsg, 1;
        END;

        FETCH NEXT FROM name_cursor INTO @CaseId, @MidName, @ExpectedName, @SortKey;
    END;
    CLOSE name_cursor;
    DEALLOCATE name_cursor;

    ROLLBACK TRANSACTION;
    PRINT N'PASS TAI_KHOAN-11: 20 tổ hợp ghép TenGiaSu (TenDem NULL/rỗng/dấu cách/có chữ x 5 sort) không dư khoảng trắng.';
END TRY
BEGIN CATCH
    IF CURSOR_STATUS('local', 'lit_cursor') >= 0 BEGIN CLOSE lit_cursor; DEALLOCATE lit_cursor; END;
    IF CURSOR_STATUS('local', 'name_cursor') >= 0 BEGIN CLOSE name_cursor; DEALLOCATE name_cursor; END;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    IF OBJECT_ID('tempdb..#KetQuaTimKiemGoi') IS NOT NULL DROP TABLE #KetQuaTimKiemGoi;
    THROW;
END CATCH;

DROP TABLE #KetQuaTimKiemGoi;
GO
