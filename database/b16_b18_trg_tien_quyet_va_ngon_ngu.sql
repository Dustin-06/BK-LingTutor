-- =============================================
-- TRIGGER NGHIỆP VỤ PHÂN HỆ LỘ TRÌNH / MỤC HỌC / TIÊN QUYẾT (RB11 & RB12)
-- Phiên bản nâng cấp đồng bộ trên develop:
--   1. RB12: Chặn chu trình (kể cả đa dòng & 2 phiên đồng thời) + bắt buộc cùng ngôn ngữ.
--   2. RB11: Chủ đề trong MUC_HOC phải cùng ngôn ngữ với LO_TRINH.
-- =============================================
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER TRIGGER dbo.trg_TienQuyet_ChongChuTrinh
ON dbo.TIEN_QUYET
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    IF NOT EXISTS (SELECT 1 FROM inserted)
        RETURN;

    -- RB12: Các chủ đề trong một liên kết tiên quyết phải cùng ngôn ngữ.
    IF EXISTS (
        SELECT 1
        FROM inserted AS i
        JOIN dbo.CHU_DE_HOC_TAP AS cdCanHoc WITH (READCOMMITTEDLOCK)
            ON cdCanHoc.MaChuDe = i.MaChuDeCanHoc
        JOIN dbo.CHU_DE_HOC_TAP AS cdTienQuyet WITH (READCOMMITTEDLOCK)
            ON cdTienQuyet.MaChuDe = i.MaChuDeTienQuyet
        WHERE cdCanHoc.MaNgonNgu <> cdTienQuyet.MaNgonNgu
    )
        THROW 51242, N'RB12: Hai chủ đề trong quan hệ tiên quyết phải cùng ngôn ngữ.', 1;

    -- Tuần tự hóa kiểm tra DAG giữa các phiên đồng thời (tránh lọt chu trình ở cả Locking & RCSI).
    DECLARE @LockResult INT;
    EXEC @LockResult = sys.sp_getapplock
        @Resource    = N'TIEN_QUYET_KIEM_TRA_CHU_TRINH',
        @LockMode    = 'Exclusive',
        @LockOwner   = 'Transaction',
        @LockTimeout = 10000;

    IF @LockResult < 0
        THROW 51243, N'RB12: Không thể lấy khóa đồng bộ để kiểm tra chu trình tiên quyết.', 1;

    DECLARE @CoChuTrinh BIT = 0;

    ;WITH ChuTrinh AS
    (
        SELECT
            i.MaChuDeCanHoc AS MaDich,
            i.MaChuDeTienQuyet AS MaHienTai,
            CAST('|' + i.MaChuDeTienQuyet + '|' AS VARCHAR(MAX)) AS DuongDi
        FROM inserted AS i

        UNION ALL

        SELECT
            c.MaDich,
            tq.MaChuDeTienQuyet,
            CAST(c.DuongDi + tq.MaChuDeTienQuyet + '|' AS VARCHAR(MAX)) AS DuongDi
        FROM ChuTrinh AS c
        JOIN dbo.TIEN_QUYET AS tq WITH (READCOMMITTEDLOCK)
            ON tq.MaChuDeCanHoc = c.MaHienTai
        WHERE c.MaHienTai <> c.MaDich
          AND CHARINDEX('|' + tq.MaChuDeTienQuyet + '|', c.DuongDi) = 0
    )
    SELECT @CoChuTrinh = CASE WHEN EXISTS (
        SELECT 1 FROM ChuTrinh WHERE MaHienTai = MaDich
    ) THEN 1 ELSE 0 END
    OPTION (MAXRECURSION 1000);

    IF @CoChuTrinh = 1
        THROW 51240, N'RB12: Quan hệ tiên quyết không được tạo chu trình.', 1;
END;
GO

CREATE OR ALTER TRIGGER dbo.trg_MucHoc_KiemTraCungNgonNgu
ON dbo.MUC_HOC
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    IF NOT EXISTS (SELECT 1 FROM inserted)
        RETURN;

    -- RB11: Chủ đề tham chiếu trong mục học phải cùng ngôn ngữ với lộ trình.
    IF EXISTS (
        SELECT 1
        FROM inserted AS i
        JOIN dbo.LO_TRINH AS lt WITH (READCOMMITTEDLOCK)
            ON lt.MaLoTrinh = i.MaLoTrinh
        JOIN dbo.CHU_DE_HOC_TAP AS cd WITH (READCOMMITTEDLOCK)
            ON cd.MaChuDe = i.MaChuDe
        WHERE lt.MaNgonNgu <> cd.MaNgonNgu
    )
        THROW 51241, N'RB11: Chủ đề trong mục học phải cùng ngôn ngữ với lộ trình.', 1;
END;
GO

CREATE OR ALTER TRIGGER dbo.trg_ChuDeHocTap_KiemTraDoiNgonNgu
ON dbo.CHU_DE_HOC_TAP
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    IF NOT EXISTS (
        SELECT 1
        FROM inserted AS i
        JOIN deleted AS d ON d.MaChuDe = i.MaChuDe
        WHERE i.MaNgonNgu <> d.MaNgonNgu
    )
        RETURN;

    IF EXISTS (
        SELECT 1
        FROM inserted AS cd
        JOIN dbo.MUC_HOC AS mh WITH (READCOMMITTEDLOCK)
            ON mh.MaChuDe = cd.MaChuDe
        JOIN dbo.LO_TRINH AS lt WITH (READCOMMITTEDLOCK)
            ON lt.MaLoTrinh = mh.MaLoTrinh
        WHERE lt.MaNgonNgu <> cd.MaNgonNgu
    )
        THROW 51241, N'RB11: Không thể đổi ngôn ngữ chủ đề vì đang được gắn vào mục học của lộ trình khác ngôn ngữ.', 1;

    IF EXISTS (
        SELECT 1
        FROM inserted AS cd
        JOIN dbo.TIEN_QUYET AS tq WITH (READCOMMITTEDLOCK)
            ON tq.MaChuDeCanHoc = cd.MaChuDe OR tq.MaChuDeTienQuyet = cd.MaChuDe
        JOIN dbo.CHU_DE_HOC_TAP AS cdCan WITH (READCOMMITTEDLOCK)
            ON cdCan.MaChuDe = tq.MaChuDeCanHoc
        JOIN dbo.CHU_DE_HOC_TAP AS cdTq WITH (READCOMMITTEDLOCK)
            ON cdTq.MaChuDe = tq.MaChuDeTienQuyet
        WHERE cdCan.MaNgonNgu <> cdTq.MaNgonNgu
    )
        THROW 51242, N'RB12: Không thể đổi ngôn ngữ chủ đề vì đang có liên kết tiên quyết với chủ đề khác ngôn ngữ.', 1;
END;
GO

CREATE OR ALTER TRIGGER dbo.trg_LoTrinh_KiemTraDoiNgonNgu
ON dbo.LO_TRINH
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    IF NOT EXISTS (
        SELECT 1
        FROM inserted AS i
        JOIN deleted AS d ON d.MaLoTrinh = i.MaLoTrinh
        WHERE i.MaNgonNgu <> d.MaNgonNgu
    )
        RETURN;

    IF EXISTS (
        SELECT 1
        FROM inserted AS lt
        JOIN dbo.MUC_HOC AS mh WITH (READCOMMITTEDLOCK)
            ON mh.MaLoTrinh = lt.MaLoTrinh
        JOIN dbo.CHU_DE_HOC_TAP AS cd WITH (READCOMMITTEDLOCK)
            ON cd.MaChuDe = mh.MaChuDe
        WHERE lt.MaNgonNgu <> cd.MaNgonNgu
    )
        THROW 51241, N'RB11: Không thể đổi ngôn ngữ lộ trình vì còn mục học tham chiếu chủ đề khác ngôn ngữ.', 1;
END;
GO
