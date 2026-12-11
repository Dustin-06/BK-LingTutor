-- Muc 2.4 - focused verification for the functions owned by Tri.
-- Run after the complete schema, demo seed, and scripts 08/09.
SET NOCOUNT ON;
GO

-- Every roadmap tutor must teach the roadmap's selected language.
IF EXISTS (
    SELECT 1
    FROM dbo.LO_TRINH AS l
    LEFT JOIN dbo.GIA_SU_DAY_NGON_NGU AS gsnn
      ON gsnn.MaGiaSu = l.MaGiaSu
     AND gsnn.MaNgonNgu = l.MaNgonNgu
    WHERE gsnn.MaGiaSu IS NULL
)
    THROW 51115, N'Seed B15: có lộ trình ghép gia sư với ngôn ngữ không được dạy.', 1;

-- A tutor who does not teach the roadmap language must be rejected by the
-- composite FK. LT001 is English; ND005 only teaches French in the demo seed.
BEGIN TRY
    BEGIN TRANSACTION;
    UPDATE dbo.LO_TRINH
    SET MaGiaSu = 'ND005'
    WHERE MaLoTrinh = 'LT001';

    THROW 51116, N'B15 phải từ chối gia sư không dạy ngôn ngữ lộ trình.', 1;
END TRY
BEGIN CATCH
    DECLARE @InvalidTutorLanguageError INT = ERROR_NUMBER();
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;
    IF @InvalidTutorLanguageError <> 547
        THROW;
END CATCH;
GO

-- Invalid tutor and reversed range must return -1.
IF dbo.fn_TinhThuNhapThucNhanGiaSu('TEST_NO_SUCH_TUTOR', '2026-01-01', '2027-01-01') <> -1
    THROW 51101, N'Function 1: mã gia sư không tồn tại phải trả -1.', 1;

IF dbo.fn_TinhThuNhapThucNhanGiaSu('ND002', '2027-01-01', '2026-01-01') <> -1
    THROW 51102, N'Function 1: khoảng ngày đảo phải trả -1.', 1;

-- The current B09_B11 sample for tutor ND002 includes packages of 8, 10 and 12
-- lessons. Expected net amounts are respectively 85%, 85% and 90% of the
-- package snapshots; successful transactions are counted once per purchase.
DECLARE @NetIncomeND002 DECIMAL(18, 2);
DECLARE @NetIncomeND002Nov10 DECIMAL(18, 2);
DECLARE @GrossRevenueND002Nov10 DECIMAL(18, 2);
SET @NetIncomeND002 = dbo.fn_TinhThuNhapThucNhanGiaSu(
    'ND002', '2026-01-01', '2027-01-01');
SELECT N'Income from current ND002 sample' AS TestCase, @NetIncomeND002 AS Actual;
IF @NetIncomeND002 <> 12535000.00
    THROW 51105, N'Function 1: thu nhập ND002 không khớp dữ liệu mẫu hiện tại.', 1;

-- 10 Nov in Vietnam is [9 Nov 17:00, 10 Nov 17:00) UTC. GDM001, sold by
-- tutor ND002 to ND001, settled inside this window for 3,200,000 VND.
SELECT @GrossRevenueND002Nov10 = COALESCE(SUM(gd.SoTien), 0)
FROM dbo.GIAO_DICH AS gd
JOIN dbo.GOI_DA_MUA AS gdm ON gdm.MaGoiDaMua = gd.MaGoiDaMua
JOIN dbo.GOI_CHAO_BAN AS gcb ON gcb.MaGoi = gdm.MaGoi
WHERE gcb.MaGiaSu = 'ND002'
  AND gd.TrangThaiGiaoDich = N'ThanhCong'
  AND gd.ThoiDiemCoKetQua >= '2026-11-09T17:00:00'
  AND gd.ThoiDiemCoKetQua < '2026-11-10T17:00:00';
IF @GrossRevenueND002Nov10 <> 3200000.00
    THROW 51114, N'Test doanh thu ND002 ngày 10/11/2026 phải là 3.200.000 đồng.', 1;

SET @NetIncomeND002Nov10 = dbo.fn_TinhThuNhapThucNhanGiaSu(
    'ND002', '2026-11-09T17:00:00', '2026-11-10T17:00:00');
IF @NetIncomeND002Nov10 <> 2720000.00
    THROW 51111, N'Function 1: thu nhập ND002 ngày 10/11/2026 phải là 2.720.000 đồng.', 1;

-- Exercise all three commission tiers in an isolated transaction. GOI008 has
-- 4 lessons, GOI001 has 10, and GOI003 has 12 in the current package sample.
-- The temporary 4-lesson offer is assigned to ND002 so all tiers use one tutor.
BEGIN TRY
    BEGIN TRANSACTION;

    INSERT dbo.GOI_CHAO_BAN
        (MaGoi, TenGoi, MoTa, SoBuoi, TongHocPhi, SoNgaySuDung,
         TrangThaiMoBan, MaGiaSu, MaNgonNgu)
    VALUES
        ('TEST_GOI_LT4', N'Test tier below five', N'Transient function test package', 4, 1400000, 21, N'DangMo', 'ND002', 'NN01');

    INSERT dbo.GOI_DA_MUA
        (MaGoiDaMua, TenGoiDaChot, GiaDaChot, SoBuoiDaMua, SoNgaySuDungDaChot,
         ThoiDiemMua, TrangThaiThanhToan, ThoiDiemHetHanHienHanh,
         SoBuoiDaTieuHao, MaHocVien, MaGoi)
    VALUES
        ('TEST_GDM_LT4', N'Test tier below five', 1400000, 4, 21, '2026-12-01T10:00:00', N'DaThanhToan', '2026-12-22T10:00:00', 0, 'ND008', 'TEST_GOI_LT4'),
        ('TEST_GDM_10', N'Test tier five to ten', 3200000, 10, 45, '2026-12-01T10:00:00', N'DaThanhToan', '2027-01-15T10:00:00', 0, 'ND008', 'GOI001'),
        ('TEST_GDM_12', N'Test tier above ten', 4200000, 12, 60, '2026-12-01T10:00:00', N'DaThanhToan', '2027-01-30T10:00:00', 0, 'ND008', 'GOI003');

    INSERT dbo.GIAO_DICH
        (MaGiaoDich, MaThamChieuBenThanhToan, PhuongThucThanhToan, SoTien,
         ThoiDiemTao, ThoiDiemCoKetQua, TrangThaiGiaoDich, MaGoiDaMua)
    VALUES
        ('TEST_GD_LT4', 'TEST-HOC-PHI-LT4', N'VNPay', 1400000, '2026-12-01T10:01:00', '2026-12-01T10:02:00', N'ThanhCong', 'TEST_GDM_LT4'),
        ('TEST_GD_10', 'TEST-HOC-PHI-10', N'VNPay', 3200000, '2026-12-01T10:01:00', '2026-12-01T10:02:00', N'ThanhCong', 'TEST_GDM_10'),
        ('TEST_GD_12', 'TEST-HOC-PHI-12', N'VNPay', 4200000, '2026-12-01T10:01:00', '2026-12-01T10:02:00', N'ThanhCong', 'TEST_GDM_12');

    DECLARE @AllTiersIncome DECIMAL(18, 2);
    SET @AllTiersIncome = dbo.fn_TinhThuNhapThucNhanGiaSu(
        'ND002', '2026-12-01', '2026-12-02');
    IF @AllTiersIncome <> 7620000.00
        THROW 51103, N'Function 1: một trong ba mức phí nền tảng tính sai.', 1;

    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;
    THROW;
END CATCH;
GO

-- A nearly complete roadmap can round to 100.00%; it must remain in progress
-- while any item is unfinished, and its displayed percentage must stay <100%.
BEGIN TRY
    BEGIN TRANSACTION;

    INSERT dbo.LO_TRINH
        (MaLoTrinh, TenLoTrinh, MucTieu, NgayBatDauDuKien,
         NgayHoanThanhDuKien, TrangThaiLoTrinh, MaHocVien, MaGiaSu, MaNgonNgu)
    VALUES
        ('TEST_LT_ROUND', N'Test progress rounding', N'Rounding boundary regression.',
         '2026-12-01', '2027-01-01', N'DangThucHien', 'ND001', 'ND002', 'NN01');

    INSERT dbo.CHU_DE_HOC_TAP (MaChuDe, TenChuDe, MucDo, MaNgonNgu)
    VALUES
        ('TEST_CD_ROUND_ADV', N'Rounding advanced topic', N'NangCao', 'NN01'),
        ('TEST_CD_ROUND_BASIC', N'Rounding basic topic', N'CoBan', 'NN01');

    ;WITH Numbers AS (
        SELECT 1 AS ItemNumber
        UNION ALL
        SELECT ItemNumber + 1
        FROM Numbers
        WHERE ItemNumber < 5000
    )
    INSERT dbo.MUC_HOC
        (MaLoTrinh, SoThuTuDinhDanh, TenMucHoc, YeuCauCanDat,
         TrangThaiTienDo, MaChuDe)
    SELECT
        'TEST_LT_ROUND',
        ItemNumber,
        N'Completed advanced item',
        N'Rounding regression fixture.',
        N'HoanThanh',
        'TEST_CD_ROUND_ADV'
    FROM Numbers
    UNION ALL
    SELECT
        'TEST_LT_ROUND',
        5001,
        N'In-progress basic item',
        N'Rounding regression fixture.',
        N'DangHoc',
        'TEST_CD_ROUND_BASIC'
    OPTION (MAXRECURSION 0);

    DECLARE @NearCompleteProgress NVARCHAR(100);
    SET @NearCompleteProgress = dbo.fn_DanhGiaTienDoLoTrinh('TEST_LT_ROUND');
    IF @NearCompleteProgress <> N'Đang tiến triển - 99.99%'
        THROW 51117, N'Function 2: lộ trình chưa hoàn tất không được làm tròn thành 100%.', 1;

    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;
    THROW;
END CATCH;
GO

-- Invalid roadmap must return the documented error prefix.
DECLARE @MissingRoadmap NVARCHAR(100);
SET @MissingRoadmap = dbo.fn_DanhGiaTienDoLoTrinh('TEST_NO_SUCH_ROADMAP');
IF @MissingRoadmap NOT LIKE N'LOI:%'
    THROW 51104, N'Function 2: lộ trình không tồn tại phải trả chuỗi LOI:.', 1;

-- Manual verification: the roadmap's MUC_HOC/CHU_DE_HOC_TAP seed should cover
-- all three levels and different progress states; compare the returned label
-- and percentage with the weighted formula in the function specification.
SELECT dbo.fn_DanhGiaTienDoLoTrinh('LT001') AS RoadmapProgress;

-- Inspect each seeded item of an active roadmap against its topic level/state.
SELECT
    mh.MaLoTrinh,
    mh.SoThuTuDinhDanh,
    c.TenChuDe,
    c.MucDo,
    mh.TrangThaiTienDo,
    CASE c.MucDo
        WHEN N'CoBan' THEN CAST(1.0 AS DECIMAL(5, 2))
        WHEN N'TrungCap' THEN CAST(1.5 AS DECIMAL(5, 2))
        WHEN N'NangCao' THEN CAST(2.0 AS DECIMAL(5, 2))
    END AS TrongSo,
    CASE mh.TrangThaiTienDo
        WHEN N'HoanThanh' THEN CAST(1.0 AS DECIMAL(3, 2))
        WHEN N'DangHoc' THEN CAST(0.5 AS DECIMAL(3, 2))
        WHEN N'ChuaBatDau' THEN CAST(0.0 AS DECIMAL(3, 2))
    END AS HeSoTienDo,
    CASE c.MucDo
        WHEN N'CoBan' THEN 1.0
        WHEN N'TrungCap' THEN 1.5
        WHEN N'NangCao' THEN 2.0
    END *
    CASE mh.TrangThaiTienDo
        WHEN N'HoanThanh' THEN 1.0
        WHEN N'DangHoc' THEN 0.5
        WHEN N'ChuaBatDau' THEN 0.0
    END AS TrongSoTienDo
FROM dbo.MUC_HOC AS mh
JOIN dbo.CHU_DE_HOC_TAP AS c ON c.MaChuDe = mh.MaChuDe
WHERE mh.MaLoTrinh = 'LT001'
ORDER BY mh.SoThuTuDinhDanh;

DECLARE @SeedLT001 NVARCHAR(100);
DECLARE @SeedLT002 NVARCHAR(100);
DECLARE @SeedLT009 NVARCHAR(100);

SET @SeedLT001 = dbo.fn_DanhGiaTienDoLoTrinh('LT001');
IF @SeedLT001 <> N'Đang tiến triển - 33.33%'
    THROW 51107, N'Seed cuối: LT001 phải có tiến độ 33.33%.', 1;

-- LT002 is an English roadmap. Its seeded learning topics must also be English;
-- this catches accidental reuse of the Japanese LT003 topic IDs.
IF EXISTS (
    SELECT 1
    FROM dbo.MUC_HOC AS mh
    JOIN dbo.CHU_DE_HOC_TAP AS c ON c.MaChuDe = mh.MaChuDe
    JOIN dbo.LO_TRINH AS l ON l.MaLoTrinh = mh.MaLoTrinh
    WHERE mh.MaLoTrinh = 'LT002'
      AND c.MaNgonNgu <> l.MaNgonNgu
)
    THROW 51108, N'Seed cuối: chủ đề của LT002 không cùng ngôn ngữ với lộ trình.', 1;

SET @SeedLT002 = dbo.fn_DanhGiaTienDoLoTrinh('LT002');
IF @SeedLT002 <> N'Đang tiến triển - 66.67%'
    THROW 51109, N'Seed cuối: LT002 phải có tiến độ 66.67% theo hai chủ đề tiếng Anh.', 1;

SET @SeedLT009 = dbo.fn_DanhGiaTienDoLoTrinh('LT009');
IF @SeedLT009 <> N'Hoàn thành - 100.00%'
    THROW 51110, N'Seed cuối: LT009 có trạng thái hoàn thành và phải đạt 100%.', 1;
IF NOT EXISTS (
    SELECT 1
    FROM dbo.LO_TRINH
    WHERE MaLoTrinh = 'LT009'
      AND TrangThaiLoTrinh = N'DaHoanThanh'
)
    THROW 51112, N'Seed cuối: LT009 phải có trạng thái lộ trình DaHoanThanh.', 1;
IF EXISTS (
    SELECT 1
    FROM dbo.MUC_HOC
    WHERE MaLoTrinh = 'LT009'
      AND TrangThaiTienDo <> N'HoanThanh'
)
    THROW 51113, N'Seed cuối: mọi mục học trong LT009 phải HoanThanh.', 1;

-- Assert a known weighted result using temporary roadmap rows.
BEGIN TRY
    BEGIN TRANSACTION;

    INSERT dbo.LO_TRINH
        (MaLoTrinh, TenLoTrinh, MucTieu, NgayBatDauDuKien,
         NgayHoanThanhDuKien, TrangThaiLoTrinh, MaHocVien, MaGiaSu, MaNgonNgu)
    VALUES
        ('TEST_LT_TEST', N'Test weighted roadmap', N'Temporary function test.',
         '2026-12-01', '2027-01-01', N'DangThucHien', 'ND001', 'ND002', 'NN01');

    INSERT dbo.CHU_DE_HOC_TAP (MaChuDe, TenChuDe, MucDo, MaNgonNgu)
    VALUES
        ('TEST_CD_BASIC', N'Test basic topic', N'CoBan', 'NN01'),
        ('TEST_CD_MID', N'Test intermediate topic', N'TrungCap', 'NN01'),
        ('TEST_CD_ADV', N'Test advanced topic', N'NangCao', 'NN01');

    INSERT dbo.MUC_HOC
        (MaLoTrinh, SoThuTuDinhDanh, TenMucHoc, YeuCauCanDat,
         TrangThaiTienDo, MaChuDe)
    VALUES
        ('TEST_LT_TEST', 1, N'Basic completed', N'Test requirement.', N'HoanThanh', 'TEST_CD_BASIC'),
        ('TEST_LT_TEST', 2, N'Intermediate in progress', N'Test requirement.', N'DangHoc', 'TEST_CD_MID'),
        ('TEST_LT_TEST', 3, N'Advanced not started', N'Test requirement.', N'ChuaBatDau', 'TEST_CD_ADV');

    DECLARE @WeightedProgress NVARCHAR(100);
    SET @WeightedProgress = dbo.fn_DanhGiaTienDoLoTrinh('TEST_LT_TEST');
    IF @WeightedProgress <> N'Đang tiến triển - 38.89%'
        THROW 51106, N'Function 2: phần trăm tiến độ có trọng số tính sai.', 1;

    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;
    THROW;
END CATCH;
GO
