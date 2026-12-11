-- BTL2 — Phần 1.2 của Nguyễn Đoàn Quang Vinh.
-- Nạp sau BUOI_HOC, LO_TRINH và MUC_HOC, sau khi cài trigger nghiệp vụ.
-- Mã cha lấy từ seed của nhóm. Mã mới có hậu tố V để dễ nhận ra.
SET NOCOUNT ON;
SET XACT_ABORT ON;

BEGIN TRY
    BEGIN TRANSACTION;

    -- ------------------------------------------------------------------------
    -- 1. Seed B14 (DANH_GIA): dùng Cursor + WHILE + UNION + IF/ELSE chuẩn slide 4A/4B
    -- ------------------------------------------------------------------------
    DECLARE @SoDanhGia INT = 0;
    DECLARE @MaBuoiHoc VARCHAR(20), @MaNguoiViet VARCHAR(20), @ThoiDiemBatDau DATETIME2(0);
    DECLARE @MaDanhGia VARCHAR(20), @Diem TINYINT, @NhanXet NVARCHAR(1000);

    DECLARE cur_dg CURSOR LOCAL FOR
        SELECT bh.MaBuoiHoc, bh.MaHocVien AS MaNguoiViet, kh.ThoiDiemBatDau
        FROM dbo.BUOI_HOC AS bh
        JOIN dbo.KHUNG_GIO_RANH AS kh ON kh.MaKhungGio = bh.MaKhungGio
        JOIN dbo.NGUOI_DUNG AS nd ON nd.MaNguoiDung = bh.MaHocVien
        WHERE bh.TrangThaiBuoiHoc = N'HoanThanh'
          AND bh.MaHocVien <> kh.MaGiaSu
          AND nd.TrangThaiTaiKhoan = N'DangHoatDong'
          AND NOT EXISTS (
              SELECT 1 FROM dbo.DANH_GIA AS d
              WHERE d.MaBuoiHoc = bh.MaBuoiHoc AND d.MaNguoiViet = bh.MaHocVien
          )
        UNION
        SELECT bh.MaBuoiHoc, kh.MaGiaSu AS MaNguoiViet, kh.ThoiDiemBatDau
        FROM dbo.BUOI_HOC AS bh
        JOIN dbo.KHUNG_GIO_RANH AS kh ON kh.MaKhungGio = bh.MaKhungGio
        JOIN dbo.NGUOI_DUNG AS nd ON nd.MaNguoiDung = kh.MaGiaSu
        WHERE bh.TrangThaiBuoiHoc = N'HoanThanh'
          AND bh.MaHocVien <> kh.MaGiaSu
          AND nd.TrangThaiTaiKhoan = N'DangHoatDong'
          AND NOT EXISTS (
              SELECT 1 FROM dbo.DANH_GIA AS d
              WHERE d.MaBuoiHoc = bh.MaBuoiHoc AND d.MaNguoiViet = kh.MaGiaSu
          )
        ORDER BY MaBuoiHoc ASC, MaNguoiViet ASC
        FOR READ ONLY;

    OPEN cur_dg;
    FETCH NEXT FROM cur_dg INTO @MaBuoiHoc, @MaNguoiViet, @ThoiDiemBatDau;

    WHILE @@FETCH_STATUS = 0 AND @SoDanhGia < 12
    BEGIN
        SET @SoDanhGia = @SoDanhGia + 1;

        IF @SoDanhGia < 10
            SET @MaDanhGia = 'DG-V0' + CAST(@SoDanhGia AS VARCHAR(2));
        ELSE
            SET @MaDanhGia = 'DG-V' + CAST(@SoDanhGia AS VARCHAR(2));

        IF @SoDanhGia % 3 = 0
            SET @Diem = 4;
        ELSE
            SET @Diem = 5;

        IF @SoDanhGia % 2 = 0
            SET @NhanXet = N'Buổi học đi đúng mục tiêu đã đặt.';
        ELSE
            SET @NhanXet = N'Nội dung rõ ràng, có bài luyện tập sau buổi.';

        INSERT INTO dbo.DANH_GIA
            (MaDanhGia, DiemDanhGia, NhanXetTraiNghiem, ThoiDiemTao, MaBuoiHoc, MaNguoiViet)
        VALUES
            (@MaDanhGia, @Diem, @NhanXet, DATEADD(MINUTE, 55, @ThoiDiemBatDau), @MaBuoiHoc, @MaNguoiViet);

        FETCH NEXT FROM cur_dg INTO @MaBuoiHoc, @MaNguoiViet, @ThoiDiemBatDau;
    END;

    CLOSE cur_dg;
    DEALLOCATE cur_dg;

    IF @SoDanhGia < 5
        THROW 51050, N'Seed B14 cần ít nhất 5 cặp người tham gia và buổi đã hoàn thành, chưa được đánh giá.', 1;

    -- ------------------------------------------------------------------------
    -- 2. Seed B19 - B22 (TAI_LIEU, CHIA_SE_TAI_LIEU, BAI_TAP_DUOC_GIAO, LAN_NOP)
    -- ------------------------------------------------------------------------
    DECLARE @MucStt INT = 0;
    DECLARE @MaLoTrinh VARCHAR(20), @SoThuTuDinhDanh INT, @MaGiaSu VARCHAR(20), @NgayGiao DATETIME2(0);
    DECLARE @MaTaiLieu VARCHAR(20), @TieuDeTL NVARCHAR(150), @MoTaTL NVARCHAR(500), @ViTriLuuTep NVARCHAR(2048);
    DECLARE @MaBaiTap VARCHAR(20), @TieuDeBT NVARCHAR(150), @YeuCauBT NVARCHAR(1000), @URLTepBT NVARCHAR(2048);

    DECLARE cur_muc CURSOR LOCAL FOR
        SELECT mh.MaLoTrinh, mh.SoThuTuDinhDanh, lt.MaGiaSu,
               DATEADD(DAY, 1, CAST(lt.NgayTao AS DATETIME2(0)))
        FROM dbo.MUC_HOC AS mh
        JOIN dbo.LO_TRINH AS lt ON lt.MaLoTrinh = mh.MaLoTrinh
        ORDER BY mh.MaLoTrinh ASC, mh.SoThuTuDinhDanh ASC
        FOR READ ONLY;

    OPEN cur_muc;
    FETCH NEXT FROM cur_muc INTO @MaLoTrinh, @SoThuTuDinhDanh, @MaGiaSu, @NgayGiao;

    WHILE @@FETCH_STATUS = 0 AND @MucStt < 5
    BEGIN
        SET @MucStt = @MucStt + 1;
        SET @MaTaiLieu = 'TL-V0' + CAST(@MucStt AS VARCHAR(2));
        SET @ViTriLuuTep = N'/demo/tai-lieu/tl-v0' + CAST(@MucStt AS NVARCHAR(2)) + N'.pdf';
        SET @MaBaiTap = 'BT-V0' + CAST(@MucStt AS VARCHAR(2));

        IF @MucStt = 1
        BEGIN
            SET @TieuDeTL = N'Bảng từ vựng theo chủ đề';
            SET @MoTaTL   = N'Từ khóa và câu ví dụ cho mục học.';
            SET @TieuDeBT = N'Viết câu ví dụ';
            SET @YeuCauBT = N'Viết ba câu sử dụng các từ mới trong tài liệu.';
            SET @URLTepBT = NULL;
        END
        ELSE IF @MucStt = 2
        BEGIN
            SET @TieuDeTL = N'Mẫu hội thoại ngắn';
            SET @MoTaTL   = N'Tình huống thực hành và gợi ý phản hồi.';
            SET @TieuDeBT = N'Thực hành hội thoại';
            SET @YeuCauBT = N'Soạn một đoạn hội thoại cho tình huống mẫu.';
            SET @URLTepBT = N'/demo/bai-tap/bt-v02.pdf';
        END
        ELSE IF @MucStt = 3
        BEGIN
            SET @TieuDeTL = N'Bài đọc có chú giải';
            SET @MoTaTL   = N'Đoạn văn ngắn kèm từ mới.';
            SET @TieuDeBT = N'Tóm tắt bài đọc';
            SET @YeuCauBT = N'Viết một đoạn tóm tắt và ghi lại hai ý chính.';
            SET @URLTepBT = NULL;
        END
        ELSE IF @MucStt = 4
        BEGIN
            SET @TieuDeTL = N'Phiếu luyện viết';
            SET @MoTaTL   = N'Mẫu câu và hướng dẫn tổ chức ý.';
            SET @TieuDeBT = N'Viết đoạn văn theo mẫu';
            SET @YeuCauBT = N'Viết đoạn văn ngắn theo dàn ý trong phiếu.';
            SET @URLTepBT = N'/demo/bai-tap/bt-v04.pdf';
        END
        ELSE
        BEGIN
            SET @TieuDeTL = N'Bảng tự kiểm tra phát âm';
            SET @MoTaTL   = N'Các lỗi thường gặp và cách sửa.';
            SET @TieuDeBT = N'Ghi âm bài nói';
            SET @YeuCauBT = N'Nộp một tệp ghi âm và tự nhận xét cách phát âm.';
            SET @URLTepBT = NULL;
        END;

        INSERT INTO dbo.TAI_LIEU
            (MaTaiLieu, TieuDe, MoTa, LoaiTaiLieu, ViTriLuuTep, ThoiDiemTaiLen, MaGiaSu)
        VALUES
            (@MaTaiLieu, @TieuDeTL, @MoTaTL, N'PDF', @ViTriLuuTep, DATEADD(HOUR, 2, @NgayGiao), @MaGiaSu);

        INSERT INTO dbo.CHIA_SE_TAI_LIEU
            (MaTaiLieu, MaLoTrinh, SoThuTuDinhDanh, ThoiDiemChiaSe)
        VALUES
            (@MaTaiLieu, @MaLoTrinh, @SoThuTuDinhDanh, DATEADD(HOUR, 3, @NgayGiao));

        INSERT INTO dbo.BAI_TAP_DUOC_GIAO
            (MaBaiTap, TieuDe, YeuCau, NgayGiao, HanNop, URLTepDinhKem,
             SoLanNopToiDa, TrangThaiBaiTap, MaLoTrinh, SoThuTuDinhDanh)
        VALUES
            (@MaBaiTap, @TieuDeBT, @YeuCauBT, @NgayGiao, DATEADD(DAY, 14, @NgayGiao),
             @URLTepBT, 2, N'DangMo', @MaLoTrinh, @SoThuTuDinhDanh);

        IF @MucStt = 1
        BEGIN
            INSERT INTO dbo.LAN_NOP
                (MaBaiTap, SoThuTuLanNop, ThoiDiemNop, NoiDungTraLoi, URLTep, DiemSo, NhanXet, ThoiDiemPhanHoi)
            VALUES
                (@MaBaiTap, 1, DATEADD(DAY, 2, @NgayGiao), N'Ba câu sử dụng từ khóa của mục học.', NULL, 7.50, N'Cần sửa trật tự từ ở câu hai.', DATEADD(DAY, 3, @NgayGiao)),
                (@MaBaiTap, 2, DATEADD(DAY, 4, @NgayGiao), N'Bài sửa sau khi nhận phản hồi.', NULL, 9.00, N'Đã sửa đúng trật tự từ.', DATEADD(DAY, 5, @NgayGiao));
        END
        ELSE IF @MucStt = 2
        BEGIN
            INSERT INTO dbo.LAN_NOP
                (MaBaiTap, SoThuTuLanNop, ThoiDiemNop, NoiDungTraLoi, URLTep, DiemSo, NhanXet, ThoiDiemPhanHoi)
            VALUES
                (@MaBaiTap, 1, DATEADD(DAY, 2, @NgayGiao), N'Hội thoại mô phỏng cuộc trao đổi với khách hàng.', NULL, 8.00, N'Cần thêm một câu kết.', DATEADD(DAY, 3, @NgayGiao));
        END
        ELSE IF @MucStt = 3
        BEGIN
            INSERT INTO dbo.LAN_NOP
                (MaBaiTap, SoThuTuLanNop, ThoiDiemNop, NoiDungTraLoi, URLTep, DiemSo, NhanXet, ThoiDiemPhanHoi)
            VALUES
                (@MaBaiTap, 1, DATEADD(DAY, 2, @NgayGiao), N'Tóm tắt đoạn đọc và hai ý chính.', NULL, NULL, NULL, NULL);
        END
        ELSE IF @MucStt = 4
        BEGIN
            INSERT INTO dbo.LAN_NOP
                (MaBaiTap, SoThuTuLanNop, ThoiDiemNop, NoiDungTraLoi, URLTep, DiemSo, NhanXet, ThoiDiemPhanHoi)
            VALUES
                (@MaBaiTap, 1, DATEADD(DAY, 3, @NgayGiao), NULL, N'/demo/lan-nop/bt-v04-01.pdf', 8.50, N'Bố cục rõ, chú ý cách nối câu.', DATEADD(DAY, 4, @NgayGiao));
        END
        ELSE
        BEGIN
            INSERT INTO dbo.LAN_NOP
                (MaBaiTap, SoThuTuLanNop, ThoiDiemNop, NoiDungTraLoi, URLTep, DiemSo, NhanXet, ThoiDiemPhanHoi)
            VALUES
                (@MaBaiTap, 1, DATEADD(DAY, 4, @NgayGiao), N'Tự nhận xét về trọng âm.', N'/demo/lan-nop/bt-v05-01.mp3', NULL, NULL, NULL);
        END;

        FETCH NEXT FROM cur_muc INTO @MaLoTrinh, @SoThuTuDinhDanh, @MaGiaSu, @NgayGiao;
    END;

    CLOSE cur_muc;
    DEALLOCATE cur_muc;

    IF @MucStt < 5
        THROW 51051, N'Seed B19–B22 cần nạp ít nhất 5 mục học cùng lộ trình hợp lệ trước.', 1;

    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF CURSOR_STATUS('local', 'cur_dg') >= 0
    BEGIN
        CLOSE cur_dg;
        DEALLOCATE cur_dg;
    END;
    IF CURSOR_STATUS('local', 'cur_muc') >= 0
    BEGIN
        CLOSE cur_muc;
        DEALLOCATE cur_muc;
    END;
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;
GO
