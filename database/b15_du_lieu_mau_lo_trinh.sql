-- Seed B15 (10 roadmaps). Prerequisites: b15_ddl_lo_trinh.sql and parent tables.
-- IDs follow the sample users and languages in b09_b11_du_lieu_mau_goi_va_giao_dich.sql.
INSERT INTO dbo.LO_TRINH
    (MaLoTrinh, TenLoTrinh, MucTieu, NgayTao, NgayBatDauDuKien,
     NgayHoanThanhDuKien, TrangThaiLoTrinh, MaHocVien, MaGiaSu, MaNgonNgu)
VALUES
    ('LT001', N'Giao tiếp tiếng Anh nền tảng', N'Tự tin giao tiếp trong các tình huống thường ngày.', '2026-11-01T00:00:00', '2026-11-03', '2027-01-31', N'DangThucHien', 'ND001', 'ND002', 'NN01'),
    ('LT002', N'IELTS Writing Task 2', N'Lập luận và viết bài luận theo cấu trúc IELTS.',          '2026-11-02T00:00:00', '2026-11-05', '2027-02-05', N'DangThucHien', 'ND006', 'ND002', 'NN01'),
    ('LT003', N'Tiếng Nhật giao tiếp N4', N'Giao tiếp tiếng Nhật trình độ N4.',                   '2026-11-03T00:00:00', '2026-11-06', '2027-02-06', N'DangThucHien', 'ND007', 'ND002', 'NN02'),
    ('LT004', N'Tiếng Anh thương mại B2', N'Dùng tiếng Anh trong họp và thư tín công việc.',      '2026-11-04T00:00:00', '2026-11-07', '2027-01-30', N'TamDung',      'ND006', 'ND003', 'NN01'),
    ('LT005', N'Tiếng Hàn sơ cấp', N'Nắm nền tảng từ vựng và ngữ pháp tiếng Hàn.',                '2026-11-05T00:00:00', '2026-11-08', '2027-02-08', N'DangThucHien', 'ND008', 'ND004', 'NN03'),
    ('LT006', N'Tiếng Trung HSK3', N'Phát triển nghe, nói và từ vựng HSK3.',                      '2026-11-06T00:00:00', '2026-11-09', '2027-02-09', N'DangThucHien', 'ND007', 'ND004', 'NN04'),
    ('LT007', N'Tiếng Pháp DELF A2', N'Rèn luyện bốn kỹ năng ở trình độ A2.',                     '2026-11-07T00:00:00', '2026-11-10', '2027-02-10', N'TamDung',      'ND008', 'ND005', 'NN05'),
    ('LT008', N'Phát âm tiếng Anh', N'Cải thiện phát âm và ngữ điệu tiếng Anh.',                  '2026-11-08T00:00:00', '2026-11-11', '2027-01-25', N'DangThucHien', 'ND001', 'ND003', 'NN01'),
    ('LT009', N'Tiếng Nhật công sở', N'Giao tiếp lịch sự trong môi trường công sở Nhật Bản.',     '2026-11-09T00:00:00', '2026-11-12', '2027-02-12', N'DaHoanThanh',  'ND006', 'ND002', 'NN02'),
    ('LT010', N'Tiếng Hàn giao tiếp', N'Giao tiếp cơ bản trong đời sống bằng tiếng Hàn.',         '2026-11-10T00:00:00', '2026-11-13', '2027-02-13', N'DangThucHien', 'ND007', 'ND004', 'NN03');
GO
