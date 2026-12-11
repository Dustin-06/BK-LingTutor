-- Huỳnh Duy Khang. Ghép sau dữ liệu tài khoản và gói của Tuấn.
-- 16 khung, 14 buổi, 5 biên bản. Có 5 buổi HoanThanh để đủ 5 biên bản hợp lệ.
-- Dùng cùng quy ước mã ND001..ND008, GDM001..GDM008 với Tuấn.
-- Cài 04 và trigger dẫn xuất của Vinh trước khi nạp. Hai kết quả hủy/vắng mặt GS
-- được chuyển bằng UPDATE ở cuối: seed B10 chưa cộng sẵn hai sự kiện này.
-- Nếu Vinh nhập thẳng kết quả cuối thì hạn B10 phải bao gồm sự kiện lịch sử.
-- Literal lịch VN được đổi UTC đúng một lần, riêng KG007 ghi trực tiếp giờ UTC.
-- Dùng B09-B11 bản UTC của Tuấn (609b3fb), không quy đổi lại lần thứ hai.
-- INSERT/UPDATE: 4A_SQL PDF 86-88, 93-95; DATEADD: 4B_AdvancedSQL PDF 30.
-- UTC và transaction bao seed là phần triển khai SQL Server, không phải công thức mới.
SET XACT_ABORT ON;
BEGIN TRANSACTION;

INSERT INTO dbo.KHUNG_GIO_RANH (MaKhungGio, ThoiDiemBatDau, MaGiaSu) VALUES
('KG001', DATEADD(HOUR, -7, CONVERT(datetime2(0), '2026-11-21T19:00:00')), 'ND002'),
('KG002', DATEADD(HOUR, -7, CONVERT(datetime2(0), '2026-11-22T19:00:00')), 'ND002'),
('KG003', DATEADD(HOUR, -7, CONVERT(datetime2(0), '2026-11-23T19:00:00')), 'ND002'),
('KG004', DATEADD(HOUR, -7, CONVERT(datetime2(0), '2026-11-24T19:00:00')), 'ND003'),
('KG005', DATEADD(HOUR, -7, CONVERT(datetime2(0), '2026-11-25T19:00:00')), 'ND004'),
('KG006', DATEADD(HOUR, -7, CONVERT(datetime2(0), '2026-12-05T19:00:00')), 'ND002'),
('KG007', CONVERT(datetime2(0), '2026-11-29T02:40:00'), 'ND002'),
('KG008', DATEADD(HOUR, -7, CONVERT(datetime2(0), '2026-11-28T19:00:00')), 'ND003'),
('KG009', DATEADD(HOUR, -7, CONVERT(datetime2(0), '2026-11-27T20:00:00')), 'ND002'),
('KG010', DATEADD(HOUR, -7, CONVERT(datetime2(0), '2026-11-28T19:00:00')), 'ND002'),
('KG011', DATEADD(HOUR, -7, CONVERT(datetime2(0), '2026-11-28T20:00:00')), 'ND003'),
('KG012', DATEADD(HOUR, -7, CONVERT(datetime2(0), '2026-11-26T19:00:00')), 'ND002'),
('KG013', DATEADD(HOUR, -7, CONVERT(datetime2(0), '2026-11-27T19:00:00')), 'ND004'),
('KG014', DATEADD(HOUR, -7, CONVERT(datetime2(0), '2026-12-04T19:00:00')), 'ND002'),
('KG015', DATEADD(HOUR, -7, CONVERT(datetime2(0), '2026-12-06T19:00:00')), 'ND002'),
('KG016', DATEADD(HOUR, -7, CONVERT(datetime2(0), '2026-12-05T19:50:00')), 'ND002');

INSERT INTO dbo.BUOI_HOC
(MaBuoiHoc, ThoiDiemDat, LoaiBuoiHoc, URLPhongHoc, TrangThaiBuoiHoc,
 ThoiDiemYeuCau, LyDoDoiHuy, MaHocVien, MaKhungGio, MaKhungGioDeNghi,
 MaGoiDaMua, MaNguoiYeuCauDoi) VALUES
('BH001', DATEADD(HOUR, -7, CONVERT(datetime2(0), '2026-11-19T09:00:00')), N'HocChinhThuc', N'https://example.org/room/BH001', N'HoanThanh', NULL, NULL, 'ND001', 'KG001', NULL, 'GDM001', NULL),
('BH002', DATEADD(HOUR, -7, CONVERT(datetime2(0), '2026-11-19T09:05:00')), N'HocChinhThuc', N'https://example.org/room/BH002', N'HoanThanh', NULL, NULL, 'ND006', 'KG002', NULL, 'GDM002', NULL),
('BH003', DATEADD(HOUR, -7, CONVERT(datetime2(0), '2026-11-19T09:10:00')), N'HocThu', N'https://example.org/room/BH003', N'HoanThanh', NULL, NULL, 'ND008', 'KG003', NULL, NULL, NULL),
('BH004', DATEADD(HOUR, -7, CONVERT(datetime2(0), '2026-11-19T09:15:00')), N'HocChinhThuc', N'https://example.org/room/BH004', N'HoanThanh', NULL, NULL, 'ND006', 'KG004', NULL, 'GDM004', NULL),
('BH005', DATEADD(HOUR, -7, CONVERT(datetime2(0), '2026-11-19T09:20:00')), N'HocChinhThuc', N'https://example.org/room/BH005', N'HoanThanh', NULL, NULL, 'ND008', 'KG005', NULL, 'GDM005', NULL),
('BH006', DATEADD(HOUR, -7, CONVERT(datetime2(0), '2026-11-29T08:00:00')), N'HocChinhThuc', N'https://example.org/room/BH006', N'DaDat', NULL, NULL, 'ND001', 'KG006', NULL, 'GDM001', NULL),
-- BH007 đang diễn ra tại mốc ghi nhận dữ liệu 29/11/2026 03:00 UTC (10:00 VN).
-- Đây là trạng thái lịch sử, không khẳng định buổi đang diễn ra vào lúc nạp DB.
('BH007', DATEADD(HOUR, -7, CONVERT(datetime2(0), '2026-11-28T08:00:00')), N'HocThu', N'https://example.org/room/BH007', N'DangDienRa', NULL, NULL, 'ND007', 'KG007', NULL, NULL, NULL),
('BH008', DATEADD(HOUR, -7, CONVERT(datetime2(0), '2026-11-25T08:00:00')), N'HocChinhThuc', N'https://example.org/room/BH008', N'ChoXacNhan', NULL, NULL, 'ND006', 'KG008', NULL, 'GDM004', NULL),
('BH009', DATEADD(HOUR, -7, CONVERT(datetime2(0), '2026-11-24T08:00:00')), N'HocChinhThuc', N'https://example.org/room/BH009', N'DaHuyHV', DATEADD(HOUR, -7, CONVERT(datetime2(0), '2026-11-26T20:00:00')), N'Hủy trước đúng 24 giờ', 'ND001', 'KG009', NULL, 'GDM001', NULL),
('BH010', DATEADD(HOUR, -7, CONVERT(datetime2(0), '2026-11-24T08:05:00')), N'HocChinhThuc', N'https://example.org/room/BH010', N'DaHuyHVMuon', DATEADD(HOUR, -7, CONVERT(datetime2(0), '2026-11-27T19:01:00')), N'Hủy trước 23 giờ 59 phút', 'ND001', 'KG010', NULL, 'GDM001', NULL),
('BH011', DATEADD(HOUR, -7, CONVERT(datetime2(0), '2026-11-24T08:10:00')), N'HocChinhThuc', N'https://example.org/room/BH011', N'DaDat', NULL, N'Gia sư có việc đột xuất', 'ND006', 'KG011', NULL, 'GDM004', NULL),
('BH012', DATEADD(HOUR, -7, CONVERT(datetime2(0), '2026-11-24T08:00:00')), N'HocChinhThuc', N'https://example.org/room/BH012', N'HocVienVangMat', NULL, N'Học viên không tham gia', 'ND007', 'KG012', NULL, 'GDM006', NULL),
('BH013', DATEADD(HOUR, -7, CONVERT(datetime2(0), '2026-11-24T08:05:00')), N'HocChinhThuc', N'https://example.org/room/BH013', N'DaDat', NULL, N'Gia sư không tham gia', 'ND008', 'KG013', NULL, 'GDM005', NULL),
('BH014', DATEADD(HOUR, -7, CONVERT(datetime2(0), '2026-11-29T08:15:00')), N'HocChinhThuc', N'https://example.org/room/BH014', N'YeuCauDoiLich', DATEADD(HOUR, -7, CONVERT(datetime2(0), '2026-11-29T09:00:00')), N'Mong chuyển sang chủ nhật', 'ND007', 'KG014', 'KG015', 'GDM006', 'ND007');

UPDATE dbo.BUOI_HOC SET TrangThaiBuoiHoc = N'DaHuyGS',
    ThoiDiemYeuCau = DATEADD(HOUR, -7, CONVERT(datetime2(0), '2026-11-27T08:00:00')) WHERE MaBuoiHoc = 'BH011';
UPDATE dbo.BUOI_HOC SET TrangThaiBuoiHoc = N'GiaSuVangMat' WHERE MaBuoiHoc = 'BH013';

INSERT INTO dbo.BIEN_BAN_BUOI_HOC
(MaBienBan, MaBuoiHoc, NoiDungTrongTam, NhanXetTienDo, BaiTapCanOnLuyen, ThoiDiemLap) VALUES
('BB001', 'BH001', N'Phát âm và giới thiệu bản thân', N'Phát âm rõ hơn', N'Luyện đọc đoạn giới thiệu', DATEADD(HOUR, -7, CONVERT(datetime2(0), '2026-11-21T20:00:00'))),
('BB002', 'BH002', N'Cấu trúc bài viết Task 2', N'Luận điểm có ví dụ cụ thể', N'Viết một đoạn thân bài', DATEADD(HOUR, -7, CONVERT(datetime2(0), '2026-11-22T20:00:00'))),
('BB003', 'BH003', N'Trao đổi mục tiêu học tập trong buổi thử', N'Cần luyện nghe thêm', N'Nghe lại đoạn giới thiệu và ghi các từ chưa rõ', DATEADD(HOUR, -7, CONVERT(datetime2(0), '2026-11-23T20:00:00'))),
('BB004', 'BH004', N'Thuyết trình trong công việc', N'Sử dụng từ nối phù hợp', N'Chuẩn bị bài nói 3 phút', DATEADD(HOUR, -7, CONVERT(datetime2(0), '2026-11-24T20:00:00'))),
('BB005', 'BH005', N'Ngữ pháp sơ cấp tiếng Hàn', N'Nắm được mẫu câu cơ bản', N'Hoàn thành 10 câu luyện tập', DATEADD(HOUR, -7, CONVERT(datetime2(0), '2026-11-25T20:00:00')));

COMMIT TRANSACTION;
GO
