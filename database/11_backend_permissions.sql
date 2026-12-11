-- V04. Chạy bằng tài khoản quản trị, chọn đúng DB gộp sau khi cài các SP và hàm.
SET XACT_ABORT ON;
IF DB_ID() <= 4 OR OBJECT_ID(N'dbo.GOI_DA_MUA', N'U') IS NULL
    THROW 51960, N'Chọn database LingTutor đã dựng schema trước khi cấp quyền.', 1;

BEGIN TRY
    BEGIN TRANSACTION;
    IF DATABASE_PRINCIPAL_ID(N'lingtutor_app') IS NULL
    BEGIN
        IF SUSER_ID(N'lingtutor_app') IS NULL
            THROW 51961, N'Cần tạo login lingtutor_app trên instance trước khi chạy V04.', 1;
        CREATE USER [lingtutor_app] FOR LOGIN [lingtutor_app];
    END;
    IF SUSER_ID(N'lingtutor_app') IS NOT NULL AND NOT EXISTS (
        SELECT 1 FROM sys.database_principals
        WHERE name = N'lingtutor_app' AND sid = SUSER_SID(N'lingtutor_app'))
        THROW 51972, N'User lingtutor_app trong DB chưa map đúng login trên instance.', 1;
    IF IS_SRVROLEMEMBER(N'sysadmin', N'lingtutor_app') = 1
        OR IS_ROLEMEMBER(N'db_owner', N'lingtutor_app') = 1
        OR IS_ROLEMEMBER(N'db_datawriter', N'lingtutor_app') = 1
        OR IS_ROLEMEMBER(N'db_datareader', N'lingtutor_app') = 1
        THROW 51973, N'Dùng tài khoản backend riêng, bỏ quyền quản trị hoặc đọc/ghi toàn DB trước khi cấp V04.', 1;
    IF DATABASE_PRINCIPAL_ID(N'lingtutor_app_role') IS NULL
        CREATE ROLE [lingtutor_app_role] AUTHORIZATION dbo;
    IF IS_ROLEMEMBER(N'lingtutor_app_role', N'lingtutor_app') = 0
        ALTER ROLE [lingtutor_app_role] ADD MEMBER [lingtutor_app];

    -- /api/lookups, /api/auth, /api/tutors, /api/student/*, /api/schedule đọc trực tiếp dữ liệu hiển thị. Không cấp đọc cột ThongTinXacThucDaBam.
    GRANT SELECT ON OBJECT::dbo.NGUOI_DUNG (MaNguoiDung, Ho, TenDem, Ten, EmailDangNhap, NgayTao, TrangThaiTaiKhoan, MuiGio) TO [lingtutor_app_role];
    GRANT SELECT ON OBJECT::dbo.GIA_SU (MaNguoiDung, GioiThieuChuyenMon, URLVideoGioiThieu, SoNamKinhNghiem, ThoiDiemBatDauNhanHocVien) TO [lingtutor_app_role];
    GRANT SELECT ON OBJECT::dbo.HOC_VIEN (MaNguoiDung, NhuCauHocTap, HinhThucHocUaThich, TrinhDoHienTai) TO [lingtutor_app_role];
    GRANT SELECT ON OBJECT::dbo.NGON_NGU (MaNgonNgu, TenNgonNgu) TO [lingtutor_app_role];
    GRANT SELECT ON OBJECT::dbo.GIA_SU_DAY_NGON_NGU (MaGiaSu, MaNgonNgu, GioiThieuKinhNghiem) TO [lingtutor_app_role];
    GRANT SELECT ON OBJECT::dbo.CHUNG_CHI (MaChungChi, TenChungChi, ToChucCap, NgayCap, NgayHetHan, DuongDanChungMinh, MaGiaSu) TO [lingtutor_app_role];
    GRANT SELECT ON OBJECT::dbo.KHUNG_GIO_RANH (MaKhungGio, ThoiDiemBatDau, MaGiaSu) TO [lingtutor_app_role];
    GRANT SELECT ON OBJECT::dbo.DANH_GIA (MaDanhGia, DiemDanhGia, NhanXetTraiNghiem, ThoiDiemTao, MaBuoiHoc, MaNguoiViet) TO [lingtutor_app_role];
    GRANT SELECT ON OBJECT::dbo.GOI_CHAO_BAN (MaGoi, TenGoi, MoTa, SoBuoi, TongHocPhi, SoNgaySuDung, TrangThaiMoBan, MaGiaSu, MaNgonNgu) TO [lingtutor_app_role];
    GRANT SELECT ON OBJECT::dbo.GOI_DA_MUA (MaGoiDaMua, TenGoiDaChot, GiaDaChot, SoBuoiDaMua, SoNgaySuDungDaChot, ThoiDiemMua, TrangThaiThanhToan, ThoiDiemHetHanHienHanh, SoBuoiDaTieuHao, MaHocVien, MaGoi) TO [lingtutor_app_role];
    GRANT SELECT ON OBJECT::dbo.GIAO_DICH (MaGiaoDich, MaThamChieuBenThanhToan, PhuongThucThanhToan, SoTien, ThoiDiemTao, ThoiDiemCoKetQua, TrangThaiGiaoDich, MaGoiDaMua) TO [lingtutor_app_role];
    GRANT SELECT ON OBJECT::dbo.BUOI_HOC (MaBuoiHoc, ThoiDiemDat, LoaiBuoiHoc, URLPhongHoc, TrangThaiBuoiHoc, ThoiDiemYeuCau, LyDoDoiHuy, MaHocVien, MaKhungGio, MaKhungGioDeNghi, MaGoiDaMua, MaNguoiYeuCauDoi) TO [lingtutor_app_role];
    GRANT SELECT ON OBJECT::dbo.BIEN_BAN_BUOI_HOC (MaBienBan, MaBuoiHoc, NoiDungTrongTam, NhanXetTienDo, BaiTapCanOnLuyen, ThoiDiemLap) TO [lingtutor_app_role];
    GRANT SELECT ON OBJECT::dbo.LO_TRINH (MaLoTrinh, TenLoTrinh, MucTieu, NgayTao, NgayBatDauDuKien, NgayHoanThanhDuKien, TrangThaiLoTrinh, MaHocVien, MaGiaSu, MaNgonNgu) TO [lingtutor_app_role];
    GRANT SELECT ON OBJECT::dbo.MUC_HOC (MaLoTrinh, SoThuTuDinhDanh, TenMucHoc, YeuCauCanDat, TrangThaiTienDo, NgayHoanThanhThucTe, NhanXetCuaGiaSu, MaChuDe) TO [lingtutor_app_role];
    GRANT SELECT ON OBJECT::dbo.CHU_DE_HOC_TAP (MaChuDe, TenChuDe, MoTa, MucDo, MaNgonNgu) TO [lingtutor_app_role];

    GRANT EXECUTE ON OBJECT::dbo.sp_TimKiemGoiChaoBan TO [lingtutor_app_role];
    GRANT EXECUTE ON OBJECT::dbo.sp_ThemGoiChaoBan TO [lingtutor_app_role];
    GRANT EXECUTE ON OBJECT::dbo.sp_CapNhatGoiChaoBan TO [lingtutor_app_role];
    GRANT EXECUTE ON OBJECT::dbo.sp_XoaGoiChaoBan TO [lingtutor_app_role];
    GRANT EXECUTE ON OBJECT::dbo.sp_ThongKeDoanhThuGiaSu TO [lingtutor_app_role];
    GRANT EXECUTE ON OBJECT::dbo.fn_TinhThuNhapThucNhanGiaSu TO [lingtutor_app_role];
    GRANT EXECUTE ON OBJECT::dbo.fn_DanhGiaTienDoLoTrinh TO [lingtutor_app_role];
    GRANT EXECUTE ON OBJECT::dbo.sp_XacNhanThanhToanGoi TO [lingtutor_app_role];
    GRANT EXECUTE ON OBJECT::dbo.sp_TaoYeuCauDoiLich TO [lingtutor_app_role];
    GRANT EXECUTE ON OBJECT::dbo.sp_DuyetYeuCauDoiLich TO [lingtutor_app_role];
    GRANT EXECUTE ON OBJECT::dbo.sp_HuyBuoiHoc TO [lingtutor_app_role];

    -- Có thể chạy lại file quyền sau khi cài các chức năng ghi bổ sung cho portal.
    IF OBJECT_ID(N'dbo.sp_TaoGoiChoThanhToan', N'P') IS NOT NULL
        GRANT EXECUTE ON OBJECT::dbo.sp_TaoGoiChoThanhToan TO [lingtutor_app_role];
    IF OBJECT_ID(N'dbo.sp_DatBuoiHocTuPortal', N'P') IS NOT NULL
        GRANT EXECUTE ON OBJECT::dbo.sp_DatBuoiHocTuPortal TO [lingtutor_app_role];
    IF OBJECT_ID(N'dbo.sp_CongBoKhungGio', N'P') IS NOT NULL
        GRANT EXECUTE ON OBJECT::dbo.sp_CongBoKhungGio TO [lingtutor_app_role];
    IF OBJECT_ID(N'dbo.sp_GuiDanhGiaBuoiHoc', N'P') IS NOT NULL
        GRANT EXECUTE ON OBJECT::dbo.sp_GuiDanhGiaBuoiHoc TO [lingtutor_app_role];


    -- Backend có thể đối soát kết quả. Ghi dữ liệu qua các procedure cùng chủ sở hữu dbo.
    GRANT SELECT ON OBJECT::dbo.GOI_DA_MUA TO [lingtutor_app_role];
    GRANT SELECT ON OBJECT::dbo.GIAO_DICH TO [lingtutor_app_role];
    GRANT SELECT ON OBJECT::dbo.BUOI_HOC TO [lingtutor_app_role];
    DENY INSERT, UPDATE, DELETE ON OBJECT::dbo.GOI_DA_MUA TO [lingtutor_app_role];
    DENY INSERT, UPDATE, DELETE ON OBJECT::dbo.GIAO_DICH TO [lingtutor_app_role];
    DENY INSERT, UPDATE, DELETE ON OBJECT::dbo.BUOI_HOC TO [lingtutor_app_role];
    COMMIT;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK;
    THROW;
END CATCH;
GO
