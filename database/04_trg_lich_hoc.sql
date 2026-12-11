-- Huỳnh Duy Khang, mục 2.2.1.
-- Minh bổ sung trigger RB12 trong file này khi ghép, không thay trigger của Khang.
-- Quy tắc một dòng đã đặt ở CHECK/FK/UNIQUE trong DDL.
-- THROW trong AFTER trigger (XACT_ABORT mặc định ON) hủy thao tác vi phạm.
-- 4B_AdvancedSQL trang 27-30: AFTER trigger, inserted/deleted, EXISTS, DATEADD.
-- Dùng JOIN, truy vấn con, GROUP BY/HAVING như 4A_SQL, không dùng CROSS APPLY/CTE.
-- Các hint khóa, XACT_ABORT và giờ UTC là bổ sung SQL Server.
-- Nguồn và lý do giữ từng cơ chế: docs/doi_chieu_sql_va_giao_trinh.md.
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER TRIGGER dbo.trg_BuoiHoc_KiemTraNghiepVu
ON dbo.BUOI_HOC
AFTER INSERT, UPDATE
AS
BEGIN
    IF NOT EXISTS (SELECT 1 FROM inserted) RETURN;
    SET NOCOUNT ON;

    -- Hai phiên cùng chạm một người/gói phải kiểm tuần tự tới hết transaction.
    -- Khóa bảng cha giữ cả vai trò học và dạy dưới cùng mã NGUOI_DUNG.
    DECLARE @SoDongKhoa INT;
    SELECT @SoDongKhoa = COUNT(*)
    FROM dbo.NGUOI_DUNG u WITH (UPDLOCK, HOLDLOCK)
    WHERE u.MaNguoiDung IN (
        SELECT MaHocVien FROM inserted UNION SELECT MaHocVien FROM deleted
        UNION SELECT k.MaGiaSu FROM dbo.KHUNG_GIO_RANH k
          JOIN inserted i ON k.MaKhungGio IN (i.MaKhungGio, i.MaKhungGioDeNghi)
        UNION SELECT k.MaGiaSu FROM dbo.KHUNG_GIO_RANH k
          JOIN deleted d ON k.MaKhungGio IN (d.MaKhungGio, d.MaKhungGioDeNghi));
    SELECT @SoDongKhoa = COUNT(*) FROM dbo.GOI_DA_MUA g WITH (UPDLOCK, HOLDLOCK)
    WHERE g.MaGoiDaMua IN (SELECT MaGoiDaMua FROM inserted
                          UNION SELECT MaGoiDaMua FROM deleted);

    -- RB17: kiểm lúc phát sinh đặt/đổi mới, không chặn đối chiếu lịch sử cũ.
    -- Học viên và gia sư của lịch mới đều phải đang hoạt động.
    IF EXISTS (SELECT 1 FROM inserted i
        LEFT JOIN deleted d ON d.MaBuoiHoc = i.MaBuoiHoc
        JOIN dbo.KHUNG_GIO_RANH k ON k.MaKhungGio = i.MaKhungGio
        JOIN dbo.NGUOI_DUNG u ON u.MaNguoiDung IN (i.MaHocVien, k.MaGiaSu)
        WHERE u.TrangThaiTaiKhoan <> N'DangHoatDong'
          AND ((d.MaBuoiHoc IS NULL AND i.TrangThaiBuoiHoc IN
                 (N'DaDat',N'DangDienRa',N'ChoXacNhan',N'YeuCauDoiLich'))
            OR i.MaKhungGio <> d.MaKhungGio
            OR (i.TrangThaiBuoiHoc = N'YeuCauDoiLich'
                AND (d.TrangThaiBuoiHoc <> N'YeuCauDoiLich'
                  OR ISNULL(i.MaKhungGioDeNghi,'') <> ISNULL(d.MaKhungGioDeNghi,'')
                  OR ISNULL(i.MaNguoiYeuCauDoi,'') <> ISNULL(d.MaNguoiYeuCauDoi,'')
                  OR (i.ThoiDiemYeuCau <> d.ThoiDiemYeuCau
                    OR (i.ThoiDiemYeuCau IS NULL AND d.ThoiDiemYeuCau IS NOT NULL)
                    OR (i.ThoiDiemYeuCau IS NOT NULL AND d.ThoiDiemYeuCau IS NULL))))))
        THROW 51019, N'RB17: Học viên hoặc gia sư không hoạt động, không được đặt hoặc đổi lịch mới.', 1;

    -- Khóa định danh không được thay; không phát sinh lại sự kiện đã kết thúc.
    IF EXISTS (SELECT 1 FROM deleted d WHERE NOT EXISTS
        (SELECT 1 FROM inserted i WHERE i.MaBuoiHoc = d.MaBuoiHoc))
        THROW 51000, N'Không đổi mã buổi học đã tạo.', 1;

    IF EXISTS (SELECT 1 FROM inserted i JOIN deleted d ON d.MaBuoiHoc=i.MaBuoiHoc
        WHERE i.ThoiDiemDat<>d.ThoiDiemDat)
        THROW 51027, N'Thời điểm đặt được giữ nguyên sau khi tạo buổi học.', 1;

    IF EXISTS (SELECT 1 FROM inserted i JOIN dbo.KHUNG_GIO_RANH k
        ON k.MaKhungGio=i.MaKhungGio WHERE i.ThoiDiemDat>k.ThoiDiemBatDau)
        THROW 51035, N'Thời điểm đặt không được sau giờ bắt đầu của buổi học.', 1;

    IF EXISTS (SELECT 1 FROM inserted i JOIN deleted d ON d.MaBuoiHoc = i.MaBuoiHoc
        WHERE i.MaHocVien <> d.MaHocVien OR i.LoaiBuoiHoc <> d.LoaiBuoiHoc
           OR ISNULL(i.MaGoiDaMua, '') <> ISNULL(d.MaGoiDaMua, ''))
        THROW 51013, N'Không đổi học viên, loại hoặc gói đã dùng để đặt buổi.', 1;

    IF EXISTS (
        SELECT 1 FROM inserted i JOIN deleted d ON d.MaBuoiHoc = i.MaBuoiHoc
        WHERE d.TrangThaiBuoiHoc IN (N'HoanThanh', N'DaHuyHV', N'DaHuyHVMuon',
            N'DaHuyGS', N'HocVienVangMat', N'GiaSuVangMat')
        AND (i.TrangThaiBuoiHoc <> d.TrangThaiBuoiHoc OR i.MaHocVien <> d.MaHocVien
            OR i.MaKhungGio <> d.MaKhungGio OR i.LoaiBuoiHoc <> d.LoaiBuoiHoc
            OR ISNULL(i.MaGoiDaMua, '') <> ISNULL(d.MaGoiDaMua, '')
            OR (i.ThoiDiemYeuCau <> d.ThoiDiemYeuCau
                OR (i.ThoiDiemYeuCau IS NULL AND d.ThoiDiemYeuCau IS NOT NULL)
                OR (i.ThoiDiemYeuCau IS NOT NULL AND d.ThoiDiemYeuCau IS NULL))))
        THROW 51010, N'Buổi đã có kết quả không được đổi lịch, chủ thể hoặc kết quả để xử lý lại.', 1;

    -- RB01: hai vai trò dùng chung mã NGUOI_DUNG.
    IF EXISTS (SELECT 1 FROM inserted i JOIN dbo.KHUNG_GIO_RANH k
        ON k.MaKhungGio = i.MaKhungGio WHERE i.MaHocVien = k.MaGiaSu)
        THROW 51001, N'RB01: Không được đặt buổi học với chính mình.', 1;

    -- RB02: bảng thật đã chứa toàn bộ inserted, vì vậy phép so dưới đây cũng
    -- bắt được hai dòng mới trong cùng một INSERT/UPDATE. Loại chính MaBuoiHoc.
    IF EXISTS (
        SELECT 1 FROM inserted i
        JOIN dbo.KHUNG_GIO_RANH ki ON ki.MaKhungGio = i.MaKhungGio
        JOIN dbo.BUOI_HOC b WITH (READCOMMITTEDLOCK) ON b.MaBuoiHoc <> i.MaBuoiHoc
        JOIN dbo.KHUNG_GIO_RANH kb ON kb.MaKhungGio = b.MaKhungGio
        WHERE i.TrangThaiBuoiHoc IN (N'DaDat', N'DangDienRa', N'ChoXacNhan', N'YeuCauDoiLich')
          AND b.TrangThaiBuoiHoc IN (N'DaDat', N'DangDienRa', N'ChoXacNhan', N'YeuCauDoiLich')
          AND ki.ThoiDiemBatDau < DATEADD(MINUTE, 50, kb.ThoiDiemBatDau)
          AND kb.ThoiDiemBatDau < DATEADD(MINUTE, 50, ki.ThoiDiemBatDau)
          AND (i.MaHocVien = b.MaHocVien OR i.MaHocVien = kb.MaGiaSu
               OR ki.MaGiaSu = b.MaHocVien OR ki.MaGiaSu = kb.MaGiaSu))
        THROW 51002, N'RB02: Khung giờ hoặc người tham gia đã có buổi học giao giờ.', 1;

    -- RB04: chỉ kiểm gia sư. Chủ gói đã được FK ghép kiểm trước AFTER trigger,
    -- không kiểm lặp điều kiện đã khai báo trong CREATE TABLE.
    IF EXISTS (
        SELECT 1 FROM inserted i
        JOIN dbo.KHUNG_GIO_RANH k ON k.MaKhungGio = i.MaKhungGio
        JOIN dbo.GOI_DA_MUA m ON m.MaGoiDaMua = i.MaGoiDaMua
        JOIN dbo.GOI_CHAO_BAN g ON g.MaGoi = m.MaGoi
        WHERE i.LoaiBuoiHoc = N'HocChinhThuc'
          AND g.MaGiaSu <> k.MaGiaSu)
        THROW 51004, N'RB04: Gia sư của gói phải trùng gia sư của khung giờ.', 1;

    IF EXISTS (SELECT 1 FROM inserted i JOIN dbo.GOI_DA_MUA m ON m.MaGoiDaMua = i.MaGoiDaMua
        WHERE i.LoaiBuoiHoc = N'HocChinhThuc' AND m.TrangThaiThanhToan <> N'DaThanhToan')
        THROW 51005, N'RB04: Gói chưa được thanh toán thành công.', 1;

    -- Trạng thái thanh toán ở khối trên được kiểm cả khi đối chiếu bản ghi cũ.
    -- Chỉ kiểm giao dịch thực và hạn khi phát sinh giữ chỗ hoặc thay lịch.
    -- Xác nhận kết quả hay sửa ghi chú sau khi gói hết hạn vẫn được phép.
    IF EXISTS (
        SELECT 1 FROM inserted i
        LEFT JOIN deleted d ON d.MaBuoiHoc=i.MaBuoiHoc
        JOIN dbo.GOI_DA_MUA m ON m.MaGoiDaMua=i.MaGoiDaMua
        WHERE i.LoaiBuoiHoc=N'HocChinhThuc'
          AND i.TrangThaiBuoiHoc IN (N'DaDat',N'DangDienRa',N'ChoXacNhan',N'YeuCauDoiLich')
          AND (d.MaBuoiHoc IS NULL OR d.TrangThaiBuoiHoc NOT IN
               (N'DaDat',N'DangDienRa',N'ChoXacNhan',N'YeuCauDoiLich')
               OR i.MaKhungGio<>d.MaKhungGio OR i.MaHocVien<>d.MaHocVien
               OR ISNULL(i.MaGoiDaMua,'')<>ISNULL(d.MaGoiDaMua,'')
               OR (i.TrangThaiBuoiHoc=N'YeuCauDoiLich'
                   AND (d.TrangThaiBuoiHoc<>N'YeuCauDoiLich'
                     OR ISNULL(i.MaKhungGioDeNghi,'')<>ISNULL(d.MaKhungGioDeNghi,''))))
          AND NOT EXISTS (SELECT 1 FROM dbo.GIAO_DICH t WITH (READCOMMITTEDLOCK)
              WHERE t.MaGoiDaMua=m.MaGoiDaMua AND t.TrangThaiGiaoDich=N'ThanhCong'
                AND t.SoTien=m.GiaDaChot
                AND t.ThoiDiemTao>=m.ThoiDiemMua
                AND t.ThoiDiemCoKetQua<=i.ThoiDiemDat))
        THROW 51034, N'RB04/RB16: Gói phải có giao dịch đúng số tiền, được tạo từ lúc mua gói và thành công chậm nhất lúc đặt buổi.', 1;

    IF EXISTS (
        SELECT 1 FROM inserted i
        LEFT JOIN deleted d ON d.MaBuoiHoc = i.MaBuoiHoc
        JOIN dbo.GOI_DA_MUA m ON m.MaGoiDaMua = i.MaGoiDaMua
        WHERE i.LoaiBuoiHoc = N'HocChinhThuc'
          AND i.TrangThaiBuoiHoc IN (N'DaDat', N'DangDienRa', N'ChoXacNhan', N'YeuCauDoiLich')
          AND (d.MaBuoiHoc IS NULL OR d.TrangThaiBuoiHoc NOT IN
                   (N'DaDat', N'DangDienRa', N'ChoXacNhan', N'YeuCauDoiLich')
               OR i.MaKhungGio <> d.MaKhungGio OR i.MaHocVien <> d.MaHocVien
               OR ISNULL(i.MaGoiDaMua, '') <> ISNULL(d.MaGoiDaMua, ''))
          AND (m.ThoiDiemHetHanHienHanh IS NULL OR m.ThoiDiemHetHanHienHanh < SYSUTCDATETIME()))
        THROW 51005, N'RB04: Gói chưa thanh toán hoặc đã hết hạn sử dụng.', 1;

    -- Tính từ dữ liệu gốc, không phụ thuộc thứ tự chạy trigger dẫn xuất của Vinh.
    IF EXISTS (
        SELECT b.MaGoiDaMua
        FROM dbo.BUOI_HOC b WITH (READCOMMITTEDLOCK) JOIN dbo.GOI_DA_MUA m ON m.MaGoiDaMua = b.MaGoiDaMua
        WHERE b.MaGoiDaMua IN (
            SELECT MaGoiDaMua FROM inserted WHERE MaGoiDaMua IS NOT NULL
            UNION
            SELECT MaGoiDaMua FROM deleted WHERE MaGoiDaMua IS NOT NULL)
          AND b.LoaiBuoiHoc = N'HocChinhThuc'
          AND b.TrangThaiBuoiHoc IN (N'DaDat', N'DangDienRa', N'ChoXacNhan',
              N'YeuCauDoiLich', N'HoanThanh', N'DaHuyHVMuon', N'HocVienVangMat')
        GROUP BY b.MaGoiDaMua, m.SoBuoiDaMua
        HAVING COUNT(*) > m.SoBuoiDaMua)
        THROW 51006, N'RB04: Tổng buổi tiêu hao và đang giữ chỗ vượt số buổi đã mua.', 1;

    -- RB06: DATEDIFF(MINUTE) đếm ranh giới phút nên sai tại 23:59:59.
    -- So trực tiếp mốc bắt đầu trừ 24 giờ để không làm tròn.
    IF EXISTS (SELECT 1 FROM inserted i JOIN dbo.KHUNG_GIO_RANH k
        ON k.MaKhungGio = i.MaKhungGio
        WHERE i.TrangThaiBuoiHoc IN (N'DaHuyHV', N'DaHuyHVMuon')
          AND (i.ThoiDiemYeuCau IS NULL OR i.ThoiDiemYeuCau >= k.ThoiDiemBatDau
               OR (i.TrangThaiBuoiHoc = N'DaHuyHV'
                   AND i.ThoiDiemYeuCau > DATEADD(HOUR, -24, k.ThoiDiemBatDau))
               OR (i.TrangThaiBuoiHoc = N'DaHuyHVMuon'
                   AND i.ThoiDiemYeuCau <= DATEADD(HOUR, -24, k.ThoiDiemBatDau))))
        THROW 51007, N'RB06: Trạng thái hủy không phù hợp mốc 24 giờ hoặc buổi đã bắt đầu.', 1;

    IF EXISTS (SELECT 1 FROM inserted i JOIN dbo.KHUNG_GIO_RANH k ON k.MaKhungGio = i.MaKhungGio
        WHERE i.TrangThaiBuoiHoc = N'DaHuyGS'
          AND (i.ThoiDiemYeuCau IS NULL OR i.ThoiDiemYeuCau >= k.ThoiDiemBatDau))
        THROW 51015, N'Gia sư hủy phải lưu thời điểm trước giờ bắt đầu; sau đó ghi nhận kết quả tham gia.', 1;

    IF EXISTS (SELECT 1 FROM inserted i JOIN dbo.KHUNG_GIO_RANH k ON k.MaKhungGio = i.MaKhungGio
        WHERE i.TrangThaiBuoiHoc IN (N'HoanThanh', N'HocVienVangMat', N'GiaSuVangMat')
          AND DATEADD(MINUTE, 50, k.ThoiDiemBatDau) > SYSUTCDATETIME())
        THROW 51012, N'Chỉ ghi nhận hoàn thành hoặc vắng mặt khi buổi đã kết thúc.', 1;

    -- RB08: không giữ chỗ khung được đề nghị, nhưng khi tạo/sửa đề nghị
    -- phải kiểm tra cùng gia sư, người tạo thuộc buổi và khung hiện còn trống.
    IF EXISTS (
        SELECT 1 FROM inserted i JOIN deleted d ON d.MaBuoiHoc = i.MaBuoiHoc
        WHERE i.MaKhungGio <> d.MaKhungGio AND
          (d.TrangThaiBuoiHoc <> N'YeuCauDoiLich' OR d.MaKhungGioDeNghi IS NULL
           OR i.MaKhungGio <> d.MaKhungGioDeNghi OR i.TrangThaiBuoiHoc <> N'DaDat'
           OR i.MaKhungGioDeNghi IS NOT NULL OR i.MaNguoiYeuCauDoi IS NOT NULL
           OR i.ThoiDiemYeuCau IS NOT NULL))
        THROW 51008, N'RB08: Chỉ chuyển sang khung đã đề nghị khi duyệt và xóa đủ thông tin chờ.', 1;

    IF EXISTS (
        SELECT 1 FROM inserted i
        JOIN dbo.KHUNG_GIO_RANH k ON k.MaKhungGio = i.MaKhungGio
        JOIN dbo.KHUNG_GIO_RANH n ON n.MaKhungGio = i.MaKhungGioDeNghi
        WHERE i.TrangThaiBuoiHoc = N'YeuCauDoiLich'
          AND (n.MaGiaSu <> k.MaGiaSu OR i.MaNguoiYeuCauDoi NOT IN (i.MaHocVien, k.MaGiaSu)))
        THROW 51008, N'RB08: Đề nghị phải thuộc cùng gia sư và do người tham gia buổi tạo.', 1;

    IF EXISTS (
        SELECT 1 FROM inserted i
        JOIN dbo.KHUNG_GIO_RANH n ON n.MaKhungGio = i.MaKhungGioDeNghi
        JOIN dbo.BUOI_HOC b WITH (READCOMMITTEDLOCK) ON b.MaBuoiHoc <> i.MaBuoiHoc
        JOIN dbo.KHUNG_GIO_RANH k ON k.MaKhungGio = b.MaKhungGio
        WHERE i.TrangThaiBuoiHoc = N'YeuCauDoiLich'
          AND b.TrangThaiBuoiHoc IN (N'DaDat', N'DangDienRa', N'ChoXacNhan', N'YeuCauDoiLich')
          AND n.ThoiDiemBatDau < DATEADD(MINUTE, 50, k.ThoiDiemBatDau)
          AND k.ThoiDiemBatDau < DATEADD(MINUTE, 50, n.ThoiDiemBatDau)
          AND (i.MaHocVien = b.MaHocVien OR i.MaHocVien = k.MaGiaSu
               OR n.MaGiaSu = b.MaHocVien OR n.MaGiaSu = k.MaGiaSu))
        THROW 51009, N'RB08: Lịch được đề nghị đang giao với một buổi còn hiệu lực.', 1;

    -- RB07: INSERT lịch sử không tái cộng. Mỗi chuyển trạng thái trong deleted/
    -- inserted được cộng đúng 7 ngày, kể cả nhiều buổi cùng gói trong một UPDATE.
    UPDATE m SET ThoiDiemHetHanHienHanh = DATEADD(DAY, 7 * s.SoLan, m.ThoiDiemHetHanHienHanh)
    FROM dbo.GOI_DA_MUA m JOIN (
        SELECT i.MaGoiDaMua, COUNT(*) AS SoLan
        FROM inserted i JOIN deleted d ON d.MaBuoiHoc = i.MaBuoiHoc
        WHERE i.LoaiBuoiHoc = N'HocChinhThuc'
          AND i.TrangThaiBuoiHoc IN (N'DaHuyGS', N'GiaSuVangMat')
          AND d.TrangThaiBuoiHoc IN (N'DaDat', N'DangDienRa', N'ChoXacNhan', N'YeuCauDoiLich')
        GROUP BY i.MaGoiDaMua
    ) s ON s.MaGoiDaMua = m.MaGoiDaMua;
END;
GO

-- Bảo vệ thời gian/gia sư đã dùng để suy ra lịch của buổi và tính gói.
-- Không cho sửa khung đã được tham chiếu, phải tạo khung mới rồi duyệt đổi lịch.
CREATE OR ALTER TRIGGER dbo.trg_KhungGioRanh_BaoVeLichDaDung
ON dbo.KHUNG_GIO_RANH
AFTER UPDATE
AS
BEGIN
    IF NOT EXISTS (SELECT 1 FROM inserted) RETURN;
    SET NOCOUNT ON;
    IF EXISTS (SELECT 1 FROM deleted d
        LEFT JOIN inserted i ON i.MaKhungGio = d.MaKhungGio
        WHERE (i.MaKhungGio IS NULL OR i.MaGiaSu <> d.MaGiaSu OR i.ThoiDiemBatDau <> d.ThoiDiemBatDau)
          AND EXISTS (SELECT 1 FROM dbo.BUOI_HOC b
              WHERE b.MaKhungGio = d.MaKhungGio OR b.MaKhungGioDeNghi = d.MaKhungGio))
        THROW 51014, N'Không sửa thời gian hoặc gia sư của khung đã được sử dụng.', 1;
END;
GO

-- RB09 liên bảng: NOT NULL và UNIQUE đã được giữ bằng DDL, không kiểm lặp ở đây.
CREATE OR ALTER TRIGGER dbo.trg_BienBanBuoiHoc_KiemTraHoanThanh
ON dbo.BIEN_BAN_BUOI_HOC
AFTER INSERT, UPDATE
AS
BEGIN
    IF NOT EXISTS (SELECT 1 FROM inserted) RETURN;
    SET NOCOUNT ON;
    IF EXISTS (SELECT 1 FROM inserted i JOIN dbo.BUOI_HOC b ON b.MaBuoiHoc = i.MaBuoiHoc
        JOIN dbo.KHUNG_GIO_RANH k ON k.MaKhungGio = b.MaKhungGio
        WHERE b.TrangThaiBuoiHoc <> N'HoanThanh' OR i.ThoiDiemLap < DATEADD(MINUTE, 50, k.ThoiDiemBatDau))
        THROW 51011, N'RB09: Chỉ lập biên bản cho buổi hoàn thành, sau giờ kết thúc.', 1;
END;
GO

-- RB02 trên B08: kiểm cả khung chưa được học viên đặt, cho phép tiếp giáp.
CREATE OR ALTER TRIGGER dbo.trg_KhungGioRanh_KiemTraGiaoNhau
ON dbo.KHUNG_GIO_RANH
AFTER INSERT, UPDATE
AS
BEGIN
    IF NOT EXISTS (SELECT 1 FROM inserted) RETURN;
    SET NOCOUNT ON;
    DECLARE @SoDongKhoa INT;
    SELECT @SoDongKhoa = COUNT(*) FROM dbo.NGUOI_DUNG u WITH (UPDLOCK, HOLDLOCK)
    WHERE u.MaNguoiDung IN (SELECT MaGiaSu FROM inserted UNION SELECT MaGiaSu FROM deleted);
    IF EXISTS (SELECT 1 FROM inserted i
        JOIN dbo.KHUNG_GIO_RANH k WITH (READCOMMITTEDLOCK)
          ON k.MaGiaSu = i.MaGiaSu AND k.MaKhungGio <> i.MaKhungGio
        WHERE i.ThoiDiemBatDau < DATEADD(MINUTE, 50, k.ThoiDiemBatDau)
          AND k.ThoiDiemBatDau < DATEADD(MINUTE, 50, i.ThoiDiemBatDau))
        THROW 51016, N'RB02: Các khung đã công bố của cùng gia sư không được giao nhau.', 1;
END;
GO
