/* =========================================
   B17 - CHU_DE_HOC_TAP
   ========================================= */

INSERT INTO dbo.CHU_DE_HOC_TAP
    (MaChuDe, TenChuDe, MoTa, MucDo, MaNgonNgu)
VALUES
    ('CD01', N'Bảng chữ cái tiếng Anh',
     N'Làm quen với bảng chữ cái tiếng Anh',
     N'CoBan', 'NN01'),

    ('CD02', N'Từ vựng cơ bản',
     N'Học các từ vựng thông dụng',
     N'CoBan', 'NN01'),

    ('CD03', N'Ngữ pháp cơ bản',
     N'Làm quen với cấu trúc ngữ pháp',
     N'CoBan', 'NN01'),

    ('CD04', N'Giao tiếp hằng ngày',
     N'Luyện tập các tình huống giao tiếp',
     N'TrungCap', 'NN01'),

    ('CD05', N'Đọc hiểu nâng cao',
     N'Phát triển kỹ năng đọc hiểu',
     N'NangCao', 'NN01'),

    ('CD06', N'Bảng chữ cái tiếng Nhật',
     N'Làm quen với hệ thống chữ viết tiếng Nhật',
     N'CoBan', 'NN02'),

    ('CD07', N'Từ vựng tiếng Nhật',
     N'Học từ vựng tiếng Nhật thông dụng',
     N'TrungCap', 'NN02'),

    ('CD08', N'Ngữ pháp tiếng Hàn cơ bản',
     N'Làm quen với cấu trúc ngữ pháp tiếng Hàn',
     N'CoBan', 'NN03'),
    ('CD09', N'Từ vựng tiếng Trung HSK3',
     N'Học từ vựng nền tảng trình độ HSK3',
     N'CoBan', 'NN04'),

    ('CD10', N'Nghe hiểu tiếng Trung HSK3',
     N'Rèn luyện kỹ năng nghe hiểu tiếng Trung',
     N'TrungCap', 'NN04'),

    ('CD11', N'Từ vựng tiếng Pháp DELF A2',
     N'Học từ vựng cơ bản trình độ DELF A2',
     N'CoBan', 'NN05'),

    ('CD12', N'Giao tiếp tiếng Pháp DELF A2',
     N'Thực hành giao tiếp trình độ DELF A2',
     N'TrungCap', 'NN05');
GO


/* =========================================
   B16 - MUC_HOC
   ========================================= */

INSERT INTO dbo.MUC_HOC
    (MaLoTrinh, SoThuTuDinhDanh, TenMucHoc,
     YeuCauCanDat, TrangThaiTienDo,
     NgayHoanThanhThucTe, NhanXetCuaGiaSu, MaChuDe)
VALUES

    /* LT001 - Giao tiếp tiếng Anh nền tảng */

    ('LT001', 1, N'Làm quen bảng chữ cái',
     N'Nhận biết và phát âm đúng bảng chữ cái',
     N'HoanThanh',
     '2026-11-10',
     N'Học viên nắm vững kiến thức cơ bản',
     'CD01'),

    ('LT001', 2, N'Học từ vựng cơ bản',
     N'Ghi nhớ các từ vựng thông dụng',
     N'DangHoc',
     NULL,
     NULL,
     'CD02'),

    ('LT001', 3, N'Ngữ pháp cơ bản',
     N'Hiểu và sử dụng được cấu trúc ngữ pháp',
     N'ChuaBatDau',
     NULL,
     NULL,
     'CD03'),

    ('LT001', 4, N'Luyện giao tiếp',
     N'Có thể giao tiếp trong tình huống hằng ngày',
     N'ChuaBatDau',
     NULL,
     NULL,
     'CD04'),

    /* LT002 - IELTS Writing Task 2 */

    ('LT002', 1, N'Phân tích đề IELTS Writing',
     N'Nhận diện dạng đề và lập dàn ý',
     N'HoanThanh',
     '2026-11-12',
     N'Nắm tốt kỹ năng phân tích đề',
     'CD03'),

    ('LT002', 2, N'Luyện viết bài luận',
     N'Viết được bài luận hoàn chỉnh theo cấu trúc IELTS',
     N'DangHoc',
     NULL,
     NULL,
     'CD05'),

    /* LT003 - Tiếng Nhật giao tiếp N4 */

    ('LT003', 1, N'Làm quen chữ viết tiếng Nhật',
     N'Nhận biết các ký tự tiếng Nhật cơ bản',
     N'HoanThanh',
     '2026-11-15',
     N'Tiếp thu tốt',
     'CD06'),

    ('LT003', 2, N'Từ vựng tiếng Nhật',
     N'Ghi nhớ và sử dụng từ vựng thông dụng',
     N'DangHoc',
     NULL,
     NULL,
     'CD07'),

    /* LT009 - Tiếng Nhật công sở */

    ('LT009', 1, N'Kính ngữ trong công sở',
     N'Sử dụng đúng các mẫu kính ngữ thông dụng',
     N'HoanThanh',
     '2026-11-20',
     N'Đạt yêu cầu',
     'CD06'),

    ('LT009', 2, N'Giao tiếp công sở tiếng Nhật',
     N'Trao đổi công việc và giao tiếp lịch sự',
     N'HoanThanh',
     '2026-11-25',
     N'Hoàn thành xuất sắc',
     'CD07'),
/* LT004 - Tiếng Anh thương mại B2 */

    ('LT004', 1, N'Thư tín thương mại',
     N'Viết email công việc chuyên nghiệp',
     N'DangHoc',
     NULL,
     NULL,
     'CD05'),

    ('LT004', 2, N'Giao tiếp trong cuộc họp',
     N'Tham gia họp bằng tiếng Anh hiệu quả',
     N'ChuaBatDau',
     NULL,
     NULL,
     'CD04'),

    /* LT005 - Tiếng Hàn sơ cấp */

    ('LT005', 1, N'Ngữ pháp tiếng Hàn cơ bản',
     N'Nắm được các mẫu ngữ pháp cơ bản',
     N'DangHoc',
     NULL,
     NULL,
     'CD08'),

    /* LT006 - Tiếng Trung HSK3 */

    ('LT006', 1, N'Từ vựng HSK3',
     N'Ghi nhớ từ vựng HSK3',
     N'DangHoc',
     NULL,
     NULL,
     'CD09'),

    ('LT006', 2, N'Nghe hiểu HSK3',
     N'Nghe hiểu hội thoại trình độ HSK3',
     N'ChuaBatDau',
     NULL,
     NULL,
     'CD10'),

    /* LT007 - Tiếng Pháp DELF A2 */

    ('LT007', 1, N'Từ vựng DELF A2',
     N'Ghi nhớ từ vựng trình độ A2',
     N'DangHoc',
     NULL,
     NULL,
     'CD11'),

    ('LT007', 2, N'Giao tiếp DELF A2',
     N'Thực hành giao tiếp hằng ngày',
     N'ChuaBatDau',
     NULL,
     NULL,
     'CD12'),

    /* LT008 - Phát âm tiếng Anh */

    ('LT008', 1, N'Phát âm cơ bản',
     N'Phát âm đúng nguyên âm và phụ âm',
     N'DangHoc',
     NULL,
     NULL,
     'CD01'),

    /* LT010 - Tiếng Hàn giao tiếp */

    ('LT010', 1, N'Giao tiếp tiếng Hàn cơ bản',
     N'Giao tiếp trong tình huống hằng ngày',
     N'DangHoc',
     NULL,
     NULL,
     'CD08');

GO


/* =========================================
   B18 - TIEN_QUYET
   ========================================= */

INSERT INTO dbo.TIEN_QUYET
    (MaChuDeCanHoc, MaChuDeTienQuyet)
VALUES
    ('CD02', 'CD01'),
    ('CD03', 'CD01'),
    ('CD04', 'CD02'),
    ('CD04', 'CD03'),
    ('CD05', 'CD04'),
    ('CD07', 'CD06');
GO
