-- ============================================================================
-- BTL2 - HỆ CƠ SỞ DỮ LIỆU (CO2013) - LỚP A01 - NHÓM 8
-- TRIGGER NGHIỆP VỤ & KÍCH HOẠT THANH TOÁN CHO B09 - B11
-- Phụ trách: Thái Phụng Tuấn
-- Dải mã lỗi: 51101 - 51119
-- Khắc phục toàn bộ các ca review chéo:
--   * F01 (51101): Cấm học viên tự mua gói của chính mình (RB01).
--   * F02 (51102): Cấm tài khoản BiKhoa / NgungSuDung tạo lượt mua mới (RB17).
--   * F04 (51104): Khóa 7 cột snapshot đã chốt sau khi tạo GOI_DA_MUA (RB05).
--   * F05-A/B (51105): Cấm đổi MaGiaSu/MaNgonNgu ở GOI_CHAO_BAN khi đã có lượt mua.
--   * F05-C (51104): Cấm đổi MaGoi nguồn trên GOI_DA_MUA sau khi đã tạo.
--   * K01, K05 (51111, 51112): Cấm xóa hoặc sửa đổi giao dịch đã ThanhCong.
--   * K08 (51108): Chuyển ChoThanhToan -> DaThanhToan phải có GD ThanhCong khớp tiền & hạn.
--   * K10 (51113): Giao dịch không được có ThoiDiemTao < GOI_DA_MUA.ThoiDiemMua.
--   * K11 (51109): Cấm sửa ThoiDiemHetHanHienHanh trực tiếp ngoài luồng kích hoạt / RB07.
-- Thứ tự chạy: Cài sau 01_create_tables.sql và trước 02_insert_sample_data.sql.
-- ============================================================================
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

-- ----------------------------------------------------------------------------
-- 1. Trigger trên GOI_CHAO_BAN: Bảo vệ MaGiaSu & MaNgonNgu khi gói đã có lượt mua
--    Vẫn cho phép sửa TenGoi, MoTa, SoBuoi, TongHocPhi, SoNgaySuDung, TrangThaiMoBan (RB05).
-- ----------------------------------------------------------------------------
CREATE OR ALTER TRIGGER dbo.trg_GoiChaoBan_KiemTraCapNhat
ON dbo.GOI_CHAO_BAN
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    IF NOT EXISTS (SELECT 1 FROM inserted) OR NOT EXISTS (SELECT 1 FROM deleted)
        RETURN;

    IF EXISTS (
        SELECT 1
        FROM inserted AS i
        JOIN deleted AS d ON d.MaGoi = i.MaGoi
        WHERE (i.MaGiaSu <> d.MaGiaSu OR i.MaNgonNgu <> d.MaNgonNgu)
          AND EXISTS (SELECT 1 FROM dbo.GOI_DA_MUA AS m WHERE m.MaGoi = i.MaGoi)
    )
        THROW 51105, N'RB04/RB05: Không thể đổi gia sư hoặc ngôn ngữ của gói chào bán đã có học viên mua.', 1;
END;
GO

-- ----------------------------------------------------------------------------
-- 2. Trigger trên GOI_DA_MUA: Kiểm tra RB01, RB17, khóa snapshot RB05, kiểm K08 & K11
--    Tương thích 100% với:
--      - Seed 02_insert_sample_data.sql (INSERT trực tiếp B10 trước B11)
--      - Trigger 05_trg_cap_nhat_so_buoi_tieu_hao.sql của Vinh (chỉ sửa SoBuoiDaTieuHao)
--      - Trigger RB07 trong trg_BuoiHoc_KiemTraNghiepVu của Khang (cộng +7 ngày)
-- ----------------------------------------------------------------------------
CREATE OR ALTER TRIGGER dbo.trg_GoiDaMua_KiemTraNghiepVu
ON dbo.GOI_DA_MUA
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    IF NOT EXISTS (SELECT 1 FROM inserted)
        RETURN;

    -- F01 (RB01): Học viên không được tự mua gói chào bán do chính mình giảng dạy.
    IF EXISTS (
        SELECT 1
        FROM inserted AS i
        JOIN dbo.GOI_CHAO_BAN AS g ON g.MaGoi = i.MaGoi
        WHERE i.MaHocVien = g.MaGiaSu
    )
        THROW 51101, N'RB01: Học viên không được mua gói học của chính mình.', 1;

    -- F02 (RB17): Khi tạo lượt mua mới, cả học viên mua gói và gia sư gói nguồn phải đang hoạt động.
    IF EXISTS (
        SELECT 1
        FROM inserted AS i
        LEFT JOIN deleted AS d ON d.MaGoiDaMua = i.MaGoiDaMua
        JOIN dbo.NGUOI_DUNG AS hv ON hv.MaNguoiDung = i.MaHocVien
        JOIN dbo.GOI_CHAO_BAN AS g ON g.MaGoi = i.MaGoi
        JOIN dbo.NGUOI_DUNG AS gs ON gs.MaNguoiDung = g.MaGiaSu
        WHERE d.MaGoiDaMua IS NULL
          AND (hv.TrangThaiTaiKhoan <> N'DangHoatDong' OR gs.TrangThaiTaiKhoan <> N'DangHoatDong')
    )
        THROW 51102, N'RB17: Tài khoản bị khóa hoặc ngừng sử dụng không được tạo lượt mua gói mới.', 1;

    -- Chỉ kiểm tra các quy tắc bất biến & luồng chuyển trạng thái khi UPDATE.
    IF NOT EXISTS (SELECT 1 FROM deleted)
        RETURN;

    -- F04 & F05-C (RB05): Khóa 7 cột bất biến (cả 7 cột đều NOT NULL) sau khi tạo lượt mua.
    IF EXISTS (
        SELECT 1
        FROM inserted AS i
        JOIN deleted AS d ON d.MaGoiDaMua = i.MaGoiDaMua
        WHERE i.TenGoiDaChot <> d.TenGoiDaChot
           OR i.GiaDaChot <> d.GiaDaChot
           OR i.SoBuoiDaMua <> d.SoBuoiDaMua
           OR i.SoNgaySuDungDaChot <> d.SoNgaySuDungDaChot
           OR i.ThoiDiemMua <> d.ThoiDiemMua
           OR i.MaHocVien <> d.MaHocVien
           OR i.MaGoi <> d.MaGoi
    )
        THROW 51104, N'RB05: Không được sửa thông tin đã chốt (tên, giá, số buổi, số ngày, thời điểm mua, học viên, gói nguồn) của gói đã mua.', 1;

    -- Không cho đảo ngược trạng thái gói đã thanh toán hoặc đã hủy.
    IF EXISTS (
        SELECT 1
        FROM inserted AS i
        JOIN deleted AS d ON d.MaGoiDaMua = i.MaGoiDaMua
        WHERE d.TrangThaiThanhToan IN (N'DaThanhToan', N'Huy')
          AND i.TrangThaiThanhToan <> d.TrangThaiThanhToan
    )
        THROW 51107, N'RB16: Không thể thay đổi trạng thái của gói đã thanh toán hoặc đã hủy.', 1;

    -- K08 (RB16): Chuyển ChoThanhToan -> DaThanhToan phải có giao dịch ThanhCong khớp tiền và hạn ban đầu.
    IF EXISTS (
        SELECT 1
        FROM inserted AS i
        JOIN deleted AS d ON d.MaGoiDaMua = i.MaGoiDaMua
        WHERE d.TrangThaiThanhToan = N'ChoThanhToan'
          AND i.TrangThaiThanhToan = N'DaThanhToan'
          AND NOT EXISTS (
              SELECT 1
              FROM dbo.GIAO_DICH AS gd
              WHERE gd.MaGoiDaMua = i.MaGoiDaMua
                AND gd.TrangThaiGiaoDich = N'ThanhCong'
                AND gd.SoTien = i.GiaDaChot
                AND gd.ThoiDiemTao >= i.ThoiDiemMua
                AND gd.ThoiDiemCoKetQua IS NOT NULL
                AND i.ThoiDiemHetHanHienHanh = DATEADD(DAY,
                    CASE WHEN i.SoNgaySuDungDaChot <= DATEDIFF(DAY, CONVERT(date, gd.ThoiDiemCoKetQua), CONVERT(date, '99991231', 112))
                         THEN i.SoNgaySuDungDaChot END, gd.ThoiDiemCoKetQua)
          )
    )
        THROW 51108, N'RB16: Chỉ được kích hoạt DaThanhToan khi có giao dịch ThanhCong khớp số tiền và tính hạn từ ThoiDiemCoKetQua.', 1;

    -- K11 (RB05/RB07): Chỉ cho sửa ThoiDiemHetHanHienHanh khi kích hoạt lần đầu hoặc từ trigger RB07 trên BUOI_HOC.
    -- Lưu ý: Không gọi TRIGGER_NESTLEVEL(NULL) vì trả về nest level của chính trigger hiện tại (>= 1).
    DECLARE @TriggerBuoiHocId INT = OBJECT_ID(N'dbo.trg_BuoiHoc_KiemTraNghiepVu');
    DECLARE @TuTriggerRB07 BIT = CASE
        WHEN @TriggerBuoiHocId IS NOT NULL AND TRIGGER_NESTLEVEL(@TriggerBuoiHocId) > 0 THEN 1
        ELSE 0
    END;

    IF @TuTriggerRB07 = 0
       AND EXISTS (
           SELECT 1
           FROM inserted AS i
           JOIN deleted AS d ON d.MaGoiDaMua = i.MaGoiDaMua
           WHERE EXISTS (SELECT i.ThoiDiemHetHanHienHanh EXCEPT SELECT d.ThoiDiemHetHanHienHanh)
             AND NOT (d.TrangThaiThanhToan = N'ChoThanhToan' AND i.TrangThaiThanhToan = N'DaThanhToan')
       )
        THROW 51109, N'RB05/RB07: Không được chỉnh sửa trực tiếp ThoiDiemHetHanHienHanh ngoài luồng kích hoạt thanh toán hoặc gia hạn RB07.', 1;
END;
GO

-- ----------------------------------------------------------------------------
-- 3. Trigger trên GIAO_DICH: Kiểm K01, K05, K10 & khớp tiền RB16
-- ----------------------------------------------------------------------------
CREATE OR ALTER TRIGGER dbo.trg_GiaoDich_KiemTraNghiepVu
ON dbo.GIAO_DICH
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;

    -- K01 & K05: Bảo vệ giao dịch đã ThanhCong khỏi DELETE hoặc UPDATE làm sai lệch chứng từ.
    IF EXISTS (SELECT 1 FROM deleted WHERE TrangThaiGiaoDich = N'ThanhCong')
    BEGIN
        IF NOT EXISTS (SELECT 1 FROM inserted)
            THROW 51111, N'RB16: Không được xóa giao dịch đã thanh toán thành công.', 1;

        THROW 51112, N'RB16: Không được sửa đổi thông tin của giao dịch đã thanh toán thành công.', 1;
    END;

    IF NOT EXISTS (SELECT 1 FROM inserted)
        RETURN;

    -- K10: Giao dịch không thể tạo trước thời điểm tạo đơn mua gói.
    IF EXISTS (
        SELECT 1
        FROM inserted AS i
        JOIN dbo.GOI_DA_MUA AS m ON m.MaGoiDaMua = i.MaGoiDaMua
        WHERE i.ThoiDiemTao < m.ThoiDiemMua
    )
        THROW 51113, N'RB16: Thời điểm tạo giao dịch không được sớm hơn thời điểm mua gói.', 1;

    -- RB16: Không ghi giao dịch mới vào gói đã hủy; giao dịch ThanhCong phải đúng GiaDaChot.
    IF EXISTS (
        SELECT 1
        FROM inserted AS i
        JOIN dbo.GOI_DA_MUA AS m ON m.MaGoiDaMua = i.MaGoiDaMua
        WHERE m.TrangThaiThanhToan = N'Huy'
    )
        THROW 51115, N'RB16: Không thể ghi nhận giao dịch cho gói đã hủy.', 1;

    IF EXISTS (
        SELECT 1
        FROM inserted AS i
        JOIN dbo.GOI_DA_MUA AS m ON m.MaGoiDaMua = i.MaGoiDaMua
        WHERE i.TrangThaiGiaoDich = N'ThanhCong'
          AND i.SoTien <> m.GiaDaChot
    )
        THROW 51114, N'RB16: Số tiền giao dịch thành công phải bằng đúng giá đã chốt của gói.', 1;
END;
GO

-- ----------------------------------------------------------------------------
-- 4. Stored Procedure kích hoạt thanh toán gói nguyên tử (Atomic Activation - RB16)
--    Ghi nhận giao dịch ThanhCong + kích hoạt DaThanhToan + tính hạn ban đầu trong 1 transaction.
-- ----------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE dbo.sp_XacNhanThanhToanGoi
    @MaGiaoDich               NVARCHAR(MAX),
    @MaGoiDaMua               NVARCHAR(MAX),
    @PhuongThucThanhToan      NVARCHAR(MAX),
    @SoTien                   NVARCHAR(MAX),
    @MaThamChieuBenThanhToan  NVARCHAR(MAX) = NULL,
    @ThoiDiemTao              DATETIME2(0)  = NULL,
    @ThoiDiemCoKetQua         DATETIME2(0)  = NULL
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @MaGiaoDichDaChuanHoa  NVARCHAR(MAX) = NULLIF(LTRIM(RTRIM(@MaGiaoDich)), N'');
    DECLARE @MaGoiDaMuaDaChuanHoa  NVARCHAR(MAX) = NULLIF(LTRIM(RTRIM(@MaGoiDaMua)), N'');
    DECLARE @PhuongThucDaChuanHoa  NVARCHAR(MAX) = NULLIF(LTRIM(RTRIM(@PhuongThucThanhToan)), N'');
    DECLARE @SoTienStr      NVARCHAR(MAX) = NULLIF(LTRIM(RTRIM(@SoTien)), N'');
    DECLARE @MaThamChieuDaChuanHoa NVARCHAR(MAX) = NULLIF(LTRIM(RTRIM(@MaThamChieuBenThanhToan)), N'');

    IF @MaGiaoDichDaChuanHoa IS NULL OR LEN(@MaGiaoDichDaChuanHoa) > 20 OR PATINDEX(N'%[^!-~]%' COLLATE Latin1_General_BIN2, @MaGiaoDichDaChuanHoa) > 0
        THROW 51116, N'Mã giao dịch không hợp lệ (chỉ gồm ký tự ASCII, không khoảng trắng và tối đa 20 ký tự).', 1;
    IF @MaGoiDaMuaDaChuanHoa IS NULL OR LEN(@MaGoiDaMuaDaChuanHoa) > 20 OR PATINDEX(N'%[^!-~]%' COLLATE Latin1_General_BIN2, @MaGoiDaMuaDaChuanHoa) > 0
        THROW 51117, N'Mã gói đã mua không hợp lệ (chỉ gồm ký tự ASCII, không khoảng trắng và tối đa 20 ký tự).', 1;
    IF @PhuongThucDaChuanHoa IS NULL OR LEN(@PhuongThucDaChuanHoa) > 30
        THROW 51118, N'Phương thức thanh toán không hợp lệ.', 1;
    IF @MaThamChieuDaChuanHoa IS NOT NULL AND (LEN(@MaThamChieuDaChuanHoa) > 50 OR PATINDEX(N'%[^!-~]%' COLLATE Latin1_General_BIN2, @MaThamChieuDaChuanHoa) > 0)
        THROW 51118, N'Mã tham chiếu bên thanh toán không hợp lệ (chỉ gồm ký tự ASCII, không khoảng trắng và tối đa 50 ký tự).', 1;
    IF @SoTienStr IS NULL OR @SoTienStr LIKE N'%[^0-9]%' COLLATE Latin1_General_BIN2
        THROW 51114, N'RB16: Số tiền thanh toán phải là số nguyên không âm.', 1;

    DECLARE @ChuoiSoTienDaBoSoKhongDau NVARCHAR(MAX) = SUBSTRING(@SoTienStr, PATINDEX(N'%[^0]%' COLLATE Latin1_General_BIN2, @SoTienStr + N'a'), LEN(@SoTienStr));
    IF LEN(@ChuoiSoTienDaBoSoKhongDau) > 12
        THROW 51114, N'RB16: Số tiền thanh toán vượt quá giới hạn 12 chữ số.', 1;
    DECLARE @SoTienVal DECIMAL(12,0) = CASE WHEN @ChuoiSoTienDaBoSoKhongDau = N'' THEN 0 ELSE TRY_CONVERT(DECIMAL(12,0), @ChuoiSoTienDaBoSoKhongDau) END;
    IF @SoTienVal IS NULL
        THROW 51114, N'RB16: Số tiền thanh toán vượt quá giới hạn 12 chữ số.', 1;

    DECLARE @MaGiaoDichVal VARCHAR(20)  = CAST(@MaGiaoDichDaChuanHoa AS VARCHAR(20));
    DECLARE @MaGoiDaMuaVal VARCHAR(20)  = CAST(@MaGoiDaMuaDaChuanHoa AS VARCHAR(20));
    DECLARE @PhuongThucVal NVARCHAR(30) = CAST(@PhuongThucDaChuanHoa AS NVARCHAR(30));
    DECLARE @MaThamChieuVal VARCHAR(50) = CAST(@MaThamChieuDaChuanHoa AS VARCHAR(50));

    DECLARE @TranStarted BIT = 0;
    BEGIN TRY
        IF @@TRANCOUNT = 0
        BEGIN
            BEGIN TRANSACTION;
            SET @TranStarted = 1;
        END
        ELSE
            SAVE TRANSACTION SpThanhToanSave;

        DECLARE @GiaDaChot DECIMAL(12,0),
                @SoNgay INT,
                @ThoiDiemMua DATETIME2(0),
                @TrangThaiGoi NVARCHAR(20),
                @TrangThaiHV NVARCHAR(20);

        SELECT @GiaDaChot = m.GiaDaChot,
               @SoNgay = m.SoNgaySuDungDaChot,
               @ThoiDiemMua = m.ThoiDiemMua,
               @TrangThaiGoi = m.TrangThaiThanhToan,
               @TrangThaiHV = u.TrangThaiTaiKhoan
        FROM dbo.GOI_DA_MUA AS m WITH (UPDLOCK, HOLDLOCK)
        JOIN dbo.NGUOI_DUNG AS u ON u.MaNguoiDung = m.MaHocVien
        WHERE m.MaGoiDaMua = @MaGoiDaMuaVal;

        IF @TrangThaiGoi IS NULL
            THROW 51117, N'Không tìm thấy gói đã mua cần thanh toán.', 1;
        IF @TrangThaiHV <> N'DangHoatDong'
            THROW 51102, N'RB17: Tài khoản học viên không ở trạng thái DangHoatDong.', 1;
        IF @TrangThaiGoi <> N'ChoThanhToan'
            THROW 51107, N'RB16: Chỉ thanh toán cho gói đang ở trạng thái ChoThanhToan.', 1;
        IF @SoTienVal <> @GiaDaChot
            THROW 51114, N'RB16: Số tiền thanh toán không khớp giá đã chốt của gói.', 1;

        DECLARE @NowUtc DATETIME2(0) = SYSUTCDATETIME();
        SET @ThoiDiemTao = COALESCE(@ThoiDiemTao, @NowUtc);
        SET @ThoiDiemCoKetQua = COALESCE(@ThoiDiemCoKetQua, @ThoiDiemTao);

        IF @ThoiDiemTao < @ThoiDiemMua
            THROW 51113, N'RB16: Thời điểm tạo giao dịch không được sớm hơn thời điểm mua gói.', 1;
        IF @ThoiDiemCoKetQua < @ThoiDiemTao
            THROW 51118, N'RB16: Thời điểm có kết quả không được sớm hơn thời điểm tạo giao dịch.', 1;
        IF @SoNgay > DATEDIFF(DAY, CONVERT(date, @ThoiDiemCoKetQua), CONVERT(date, '99991231', 112))
            THROW 51119, N'Ngày hết hạn của gói đã mua vượt giới hạn của hệ thống.', 1;

        INSERT INTO dbo.GIAO_DICH
            (MaGiaoDich, MaThamChieuBenThanhToan, PhuongThucThanhToan, SoTien, ThoiDiemTao, ThoiDiemCoKetQua, TrangThaiGiaoDich, MaGoiDaMua)
        VALUES
            (@MaGiaoDichVal, @MaThamChieuVal, @PhuongThucVal, @SoTienVal, @ThoiDiemTao, @ThoiDiemCoKetQua, N'ThanhCong', @MaGoiDaMuaVal);

        UPDATE dbo.GOI_DA_MUA
        SET TrangThaiThanhToan = N'DaThanhToan',
            ThoiDiemHetHanHienHanh = DATEADD(DAY, @SoNgay, @ThoiDiemCoKetQua)
        WHERE MaGoiDaMua = @MaGoiDaMuaVal;

        IF @TranStarted = 1
            COMMIT TRANSACTION;

        SELECT m.MaGoiDaMua, m.TrangThaiThanhToan, m.ThoiDiemHetHanHienHanh, gd.MaGiaoDich, gd.ThoiDiemCoKetQua
        FROM dbo.GOI_DA_MUA AS m
        JOIN dbo.GIAO_DICH AS gd ON gd.MaGoiDaMua = m.MaGoiDaMua AND gd.TrangThaiGiaoDich = N'ThanhCong'
        WHERE m.MaGoiDaMua = @MaGoiDaMuaVal;
    END TRY
    BEGIN CATCH
        IF @TranStarted = 1 AND XACT_STATE() <> 0
            ROLLBACK TRANSACTION;
        ELSE IF @TranStarted = 0 AND XACT_STATE() = 1
            ROLLBACK TRANSACTION SpThanhToanSave;
        THROW;
    END CATCH
END;
GO
