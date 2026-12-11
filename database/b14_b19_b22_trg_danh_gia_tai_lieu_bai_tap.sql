-- Ràng buộc liên bảng của Vinh, gộp vào 04_triggers_business.sql trước khi nạp seed.

CREATE OR ALTER TRIGGER dbo.trg_DanhGia_KiemTraNguoiViet
ON dbo.DANH_GIA
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    IF EXISTS (
        SELECT 1
        FROM inserted AS i
        JOIN dbo.BUOI_HOC AS bh ON bh.MaBuoiHoc = i.MaBuoiHoc
        JOIN dbo.KHUNG_GIO_RANH AS kh ON kh.MaKhungGio = bh.MaKhungGio
        WHERE bh.TrangThaiBuoiHoc <> N'HoanThanh'
           OR i.MaNguoiViet NOT IN (bh.MaHocVien, kh.MaGiaSu)
    )
        THROW 51010, N'RB10: Chỉ người tham gia buổi đã hoàn thành mới được đánh giá.', 1;

    IF EXISTS (
        SELECT 1
        FROM inserted AS i
        JOIN dbo.NGUOI_DUNG AS nd ON nd.MaNguoiDung = i.MaNguoiViet
        WHERE nd.TrangThaiTaiKhoan <> N'DangHoatDong'
          AND NOT EXISTS (
              SELECT 1
              FROM deleted AS d
              WHERE d.MaDanhGia = i.MaDanhGia
                AND d.MaBuoiHoc = i.MaBuoiHoc
                AND d.MaNguoiViet = i.MaNguoiViet
          )
    )
        THROW 51017, N'RB17: Tài khoản không hoạt động không được viết đánh giá mới.', 1;
END;
GO

CREATE OR ALTER TRIGGER dbo.trg_ChiaSeTaiLieu_KiemTraGiaSu
ON dbo.CHIA_SE_TAI_LIEU
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    IF EXISTS (
        SELECT 1
        FROM inserted AS i
        -- Giữ hai chủ sở hữu ổn định đến khi giao dịch chia sẻ kết thúc, kể cả dưới RCSI.
        JOIN dbo.TAI_LIEU AS tl WITH (HOLDLOCK) ON tl.MaTaiLieu = i.MaTaiLieu
        JOIN dbo.LO_TRINH AS lt WITH (HOLDLOCK) ON lt.MaLoTrinh = i.MaLoTrinh
        WHERE tl.MaGiaSu <> lt.MaGiaSu
    )
        THROW 51013, N'RB13: Gia sư sở hữu tài liệu phải là gia sư phụ trách lộ trình.', 1;
END;
GO

CREATE OR ALTER TRIGGER dbo.trg_TaiLieu_KiemTraGiaSuChiaSe
ON dbo.TAI_LIEU AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (
        SELECT 1
        FROM inserted AS i
        JOIN deleted AS d ON d.MaTaiLieu = i.MaTaiLieu
        WHERE i.MaGiaSu <> d.MaGiaSu
    )
        RETURN;
    IF EXISTS (
        SELECT 1 FROM inserted AS tl
        JOIN dbo.CHIA_SE_TAI_LIEU AS cs WITH (HOLDLOCK) ON cs.MaTaiLieu = tl.MaTaiLieu
        JOIN dbo.LO_TRINH AS lt WITH (HOLDLOCK) ON lt.MaLoTrinh = cs.MaLoTrinh
        WHERE tl.MaGiaSu <> lt.MaGiaSu
    )
        THROW 51013, N'RB13: Gia sư mới của tài liệu khác gia sư phụ trách lộ trình đang nhận tài liệu.', 1;
END;
GO

CREATE OR ALTER TRIGGER dbo.trg_LoTrinh_KiemTraGiaSuChiaSe
ON dbo.LO_TRINH AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (
        SELECT 1
        FROM inserted AS i
        JOIN deleted AS d ON d.MaLoTrinh = i.MaLoTrinh
        WHERE i.MaGiaSu <> d.MaGiaSu
    )
        RETURN;
    IF EXISTS (
        SELECT 1 FROM inserted AS lt
        JOIN dbo.CHIA_SE_TAI_LIEU AS cs WITH (HOLDLOCK) ON cs.MaLoTrinh = lt.MaLoTrinh
        JOIN dbo.TAI_LIEU AS tl WITH (HOLDLOCK) ON tl.MaTaiLieu = cs.MaTaiLieu
        WHERE tl.MaGiaSu <> lt.MaGiaSu
    )
        THROW 51013, N'RB13: Gia sư mới của lộ trình khác chủ sở hữu tài liệu đang chia sẻ.', 1;
END;
GO

-- B22 không lưu mã người nộp. Luồng ghi bài cần xác thực học viên của lộ trình
-- từ phiên đăng nhập. Trigger kiểm tra các điều kiện đọc được từ dữ liệu B21/B22.
CREATE OR ALTER TRIGGER dbo.trg_LanNop_KiemTraDieuKien
ON dbo.LAN_NOP
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    IF EXISTS (
        SELECT 1
        FROM inserted AS i
        JOIN dbo.BAI_TAP_DUOC_GIAO AS bt WITH (HOLDLOCK) ON bt.MaBaiTap = i.MaBaiTap
        WHERE (bt.TrangThaiBaiTap <> N'DangMo'
               OR i.ThoiDiemNop < bt.NgayGiao
               OR i.ThoiDiemNop > bt.HanNop
               OR i.SoThuTuLanNop > bt.SoLanNopToiDa)
          AND NOT EXISTS (
              SELECT 1
              FROM deleted AS d
              WHERE d.MaBaiTap = i.MaBaiTap
                AND d.SoThuTuLanNop = i.SoThuTuLanNop
                AND NOT EXISTS (
                    SELECT i.ThoiDiemNop, i.NoiDungTraLoi, i.URLTep
                    EXCEPT
                    SELECT d.ThoiDiemNop, d.NoiDungTraLoi, d.URLTep
                )
          )
    )
        THROW 51014, N'RB14: Bài tập phải đang mở, nộp từ ngày giao đến hạn nộp và còn lần nộp.', 1;
END;
GO

CREATE OR ALTER TRIGGER dbo.trg_BaiTap_KiemTraLanDaNop
ON dbo.BAI_TAP_DUOC_GIAO AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (
        SELECT 1
        FROM inserted AS i
        JOIN deleted AS d ON d.MaBaiTap = i.MaBaiTap
        WHERE i.NgayGiao <> d.NgayGiao
           OR i.HanNop <> d.HanNop
           OR i.SoLanNopToiDa <> d.SoLanNopToiDa
    )
        RETURN;
    IF EXISTS (
        SELECT 1 FROM inserted AS bt
        JOIN dbo.LAN_NOP AS n WITH (HOLDLOCK) ON n.MaBaiTap = bt.MaBaiTap
        WHERE n.ThoiDiemNop NOT BETWEEN bt.NgayGiao AND bt.HanNop
           OR n.SoThuTuLanNop > bt.SoLanNopToiDa
    )
        THROW 51014, N'RB14: Thay đổi ngày giao, hạn hoặc số lần nộp làm một lần nộp đã lưu mất hợp lệ.', 1;
END;
GO
