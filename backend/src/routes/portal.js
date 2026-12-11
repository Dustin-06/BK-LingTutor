import { randomBytes } from 'node:crypto';
import express from 'express';
import { ApiError, asciiIdentifier, badInput } from '../errors.js';
import { requireStudent, requireTutor, resolveSessionUser } from '../session.js';

const PAYMENT_METHODS = new Set(['ChuyenKhoan', 'TheQuocTe', 'ViMoMo', 'VNPay', 'ZaloPay']);
const ACTIVE_LESSON_STATUSES_SQL = "N'DaDat', N'DangDienRa', N'ChoXacNhan', N'YeuCauDoiLich'";
const SCHEDULE_ROLES = new Set(['student', 'tutor', 'all']);
const SCHEDULE_STATUSES = new Set([
  'DaDat',
  'DangDienRa',
  'ChoXacNhan',
  'YeuCauDoiLich',
  'HoanThanh',
  'DaHuyHV',
  'DaHuyHVMuon',
  'DaHuyGS',
  'HocVienVangMat',
  'GiaSuVangMat',
  'CANCELLED',
]);

const TUTOR_SORT_SQL = Object.assign(Object.create(null), {
  rating: 'DiemTrungBinh DESC, SoDanhGia DESC, HoTenGiaSu ASC',
  experience: 'gs.SoNamKinhNghiem DESC, DiemTrungBinh DESC, HoTenGiaSu ASC',
  price: 'COALESCE(pkg.GiaMotBuoiThapNhat, 999999999) ASC, DiemTrungBinh DESC',
  reviews: 'SoDanhGia DESC, DiemTrungBinh DESC, HoTenGiaSu ASC',
});

const AVAILABLE_SLOT_FILTER_SQL = `
  kg.ThoiDiemBatDau > SYSUTCDATETIME()
  AND NOT EXISTS (
    SELECT 1
    FROM dbo.BUOI_HOC bh
    JOIN dbo.KHUNG_GIO_RANH kb ON kb.MaKhungGio = bh.MaKhungGio
    WHERE bh.TrangThaiBuoiHoc IN (${ACTIVE_LESSON_STATUSES_SQL})
      AND (kb.MaGiaSu = kg.MaGiaSu OR bh.MaHocVien = kg.MaGiaSu)
      AND kg.ThoiDiemBatDau < DATEADD(MINUTE, 50, kb.ThoiDiemBatDau)
      AND kb.ThoiDiemBatDau < DATEADD(MINUTE, 50, kg.ThoiDiemBatDau)
  )
`;

function singleQueryString(value, name) {
  if (value === undefined) return '';
  if (typeof value !== 'string') {
    throw badInput(`${name} phải là một chuỗi duy nhất.`);
  }
  return value.trim();
}

function escapeLike(value) {
  return value.replaceAll('\\', '\\\\').replaceAll('%', '\\%').replaceAll('_', '\\_').replaceAll('[', '\\[');
}

function parsePositiveAmount(value) {
  const text = typeof value === 'string' || typeof value === 'number'
    ? String(value).trim() : '';
  const amount = text.replace(/^0+/, '');
  if (!/^\d{1,12}$/.test(amount)) {
    throw badInput('Số tiền thanh toán phải là số nguyên dương, tối đa 12 chữ số.');
  }
  return amount;
}

function parseOptionalReason(value) {
  if (value === undefined || value === null) return null;
  if (typeof value !== 'string') {
    throw badInput('Lý do phải là chuỗi văn bản.');
  }
  const trimmed = value.trim();
  if (trimmed.length > 1000) {
    throw badInput('Lý do không được vượt quá 1.000 ký tự.');
  }
  return trimmed || null;
}

function parseOptionalExternalRef(value) {
  if (value === undefined || value === null) return null;
  if (typeof value !== 'string') {
    throw badInput('Mã tham chiếu phải là chuỗi văn bản.');
  }
  const trimmed = value.trim();
  if (trimmed && !/^[\x21-\x7E]{1,50}$/.test(trimmed)) {
    throw badInput('Mã tham chiếu chỉ gồm ký tự ASCII, không có khoảng trắng và tối đa 50 ký tự.');
  }
  return trimmed || null;
}

export function createPortalRouter({ getPool, sql, sessions }) {
  const router = express.Router();

  router.get('/tutors', async (req, res) => {
    const rawQ = singleQueryString(req.query.q, 'Từ khóa tìm kiếm');
    if (rawQ.length > 150) {
      throw badInput('Từ khóa tìm kiếm không được vượt quá 150 ký tự.');
    }
    const qPattern = rawQ ? `%${escapeLike(rawQ)}%` : null;

    const rawLang = singleQueryString(req.query.languageId, 'Mã ngôn ngữ');
    const languageId = asciiIdentifier(rawLang || undefined, 'languageId', true);

    const rawSortBy = singleQueryString(req.query.sortBy, 'Tiêu chí sắp xếp') || 'rating';
    if (!Object.hasOwn(TUTOR_SORT_SQL, rawSortBy)) {
      throw badInput('Tiêu chí sắp xếp chỉ hỗ trợ: rating, experience, price hoặc reviews.');
    }
    const orderBy = TUTOR_SORT_SQL[rawSortBy];

    const pool = await getPool();
    const request = pool
      .request()
      .input('Search', sql.NVarChar(sql.MAX), qPattern)
      .input('LanguageId', sql.VarChar(20), languageId || null);

    const [tutorRows, languageRows] = await Promise.all([
      request.query(`
        SELECT
          gs.MaNguoiDung,
          CONCAT(
            u.Ho,
            CASE WHEN NULLIF(LTRIM(RTRIM(u.TenDem)), N'') IS NOT NULL THEN CONCAT(N' ', LTRIM(RTRIM(u.TenDem))) ELSE N'' END,
            N' ',
            u.Ten
          ) AS HoTenGiaSu,
          u.EmailDangNhap,
          u.MuiGio,
          gs.GioiThieuChuyenMon,
          gs.URLVideoGioiThieu,
          gs.SoNamKinhNghiem,
          gs.ThoiDiemBatDauNhanHocVien,
          COALESCE(rev.SoDanhGia, 0) AS SoDanhGia,
          COALESCE(rev.DiemTrungBinh, 0) AS DiemTrungBinh,
          COALESCE(cert.SoChungChi, 0) AS SoChungChi,
          COALESCE(pkg.SoGoiDangMo, 0) AS SoGoiDangMo,
          pkg.GiaGoiThapNhat,
          pkg.GiaMotBuoiThapNhat,
          COALESCE(slotAgg.SoKhungGioTrong, 0) AS SoKhungGioTrong
        FROM dbo.GIA_SU gs
        JOIN dbo.NGUOI_DUNG u ON u.MaNguoiDung = gs.MaNguoiDung
        LEFT JOIN (
          SELECT
            kg.MaGiaSu,
            COUNT(*) AS SoDanhGia,
            CAST(AVG(CAST(dg.DiemDanhGia AS DECIMAL(4, 2))) AS DECIMAL(4, 2)) AS DiemTrungBinh
          FROM dbo.DANH_GIA dg
          JOIN dbo.BUOI_HOC bh ON bh.MaBuoiHoc = dg.MaBuoiHoc
          JOIN dbo.KHUNG_GIO_RANH kg ON kg.MaKhungGio = bh.MaKhungGio
          WHERE dg.MaNguoiViet = bh.MaHocVien
          GROUP BY kg.MaGiaSu
        ) rev ON rev.MaGiaSu = gs.MaNguoiDung
        LEFT JOIN (
          SELECT MaGiaSu, COUNT(*) AS SoChungChi
          FROM dbo.CHUNG_CHI
          GROUP BY MaGiaSu
        ) cert ON cert.MaGiaSu = gs.MaNguoiDung
        LEFT JOIN (
          SELECT
            MaGiaSu,
            COUNT(*) AS SoGoiDangMo,
            MIN(TongHocPhi) AS GiaGoiThapNhat,
            MIN(CAST(TongHocPhi / NULLIF(SoBuoi, 0) AS DECIMAL(12, 0))) AS GiaMotBuoiThapNhat
          FROM dbo.GOI_CHAO_BAN
          WHERE TrangThaiMoBan = N'DangMo'
          GROUP BY MaGiaSu
        ) pkg ON pkg.MaGiaSu = gs.MaNguoiDung
        LEFT JOIN (
          SELECT kg.MaGiaSu, COUNT(*) AS SoKhungGioTrong
          FROM dbo.KHUNG_GIO_RANH kg
          WHERE ${AVAILABLE_SLOT_FILTER_SQL}
          GROUP BY kg.MaGiaSu
        ) slotAgg ON slotAgg.MaGiaSu = gs.MaNguoiDung
        WHERE u.TrangThaiTaiKhoan = N'DangHoatDong'
          AND (@LanguageId IS NULL OR EXISTS (
            SELECT 1 FROM dbo.GIA_SU_DAY_NGON_NGU gdn
            WHERE gdn.MaGiaSu = gs.MaNguoiDung AND gdn.MaNgonNgu = @LanguageId
          ))
          AND (
            @Search IS NULL
            OR CONCAT(
              u.Ho,
              CASE WHEN NULLIF(LTRIM(RTRIM(u.TenDem)), N'') IS NOT NULL THEN CONCAT(N' ', LTRIM(RTRIM(u.TenDem))) ELSE N'' END,
              N' ',
              u.Ten
            ) LIKE @Search ESCAPE N'\\'
            OR gs.GioiThieuChuyenMon LIKE @Search ESCAPE N'\\'
            OR EXISTS (
              SELECT 1
              FROM dbo.GIA_SU_DAY_NGON_NGU gdn
              JOIN dbo.NGON_NGU nn ON nn.MaNgonNgu = gdn.MaNgonNgu
              WHERE gdn.MaGiaSu = gs.MaNguoiDung AND nn.TenNgonNgu LIKE @Search ESCAPE N'\\'
            )
            OR EXISTS (
              SELECT 1 FROM dbo.GOI_CHAO_BAN g
              WHERE g.MaGiaSu = gs.MaNguoiDung AND g.TenGoi LIKE @Search ESCAPE N'\\'
            )
          )
        ORDER BY ${orderBy}
      `),
      pool.request().query(`
        SELECT gdn.MaGiaSu, nn.MaNgonNgu, nn.TenNgonNgu, gdn.GioiThieuKinhNghiem
        FROM dbo.GIA_SU_DAY_NGON_NGU gdn
        JOIN dbo.NGON_NGU nn ON nn.MaNgonNgu = gdn.MaNgonNgu
        ORDER BY gdn.MaGiaSu, nn.TenNgonNgu
      `),
    ]);

    const languagesByTutor = new Map();
    for (const item of languageRows.recordset) {
      if (!languagesByTutor.has(item.MaGiaSu)) {
        languagesByTutor.set(item.MaGiaSu, []);
      }
      languagesByTutor.get(item.MaGiaSu).push({
        languageId: item.MaNgonNgu,
        languageName: item.TenNgonNgu,
        experienceNote: item.GioiThieuKinhNghiem,
      });
    }

    const tutors = tutorRows.recordset.map((row) => ({
      ...row,
      DiemTrungBinh: Number(row.DiemTrungBinh ?? 0),
      NgonNguGiangDay: languagesByTutor.get(row.MaNguoiDung) ?? [],
    }));

    res.json({ data: tutors });
  });

  router.get('/tutors/:tutorId', async (req, res) => {
    const tutorId = asciiIdentifier(req.params.tutorId, 'tutorId');
    const sessionUser = await resolveSessionUser({ req, res, sessions, getPool, sql, required: false });
    const learnerId = sessionUser?.isStudent ? sessionUser.userId : null;
    const pool = await getPool();

    const profileResult = await pool
      .request()
      .input('TutorId', sql.VarChar(20), tutorId)
      .query(`
        SELECT
          gs.MaNguoiDung,
          CONCAT(
            u.Ho,
            CASE WHEN NULLIF(LTRIM(RTRIM(u.TenDem)), N'') IS NOT NULL THEN CONCAT(N' ', LTRIM(RTRIM(u.TenDem))) ELSE N'' END,
            N' ',
            u.Ten
          ) AS HoTenGiaSu,
          gs.GioiThieuChuyenMon,
          gs.URLVideoGioiThieu,
          gs.SoNamKinhNghiem,
          gs.ThoiDiemBatDauNhanHocVien,
          COALESCE(rev.SoDanhGia, 0) AS SoDanhGia,
          COALESCE(rev.DiemTrungBinh, 0) AS DiemTrungBinh
        FROM dbo.GIA_SU gs
        JOIN dbo.NGUOI_DUNG u ON u.MaNguoiDung = gs.MaNguoiDung
        LEFT JOIN (
          SELECT
            kg.MaGiaSu,
            COUNT(*) AS SoDanhGia,
            CAST(AVG(CAST(dg.DiemDanhGia AS DECIMAL(4, 2))) AS DECIMAL(4, 2)) AS DiemTrungBinh
          FROM dbo.DANH_GIA dg
          JOIN dbo.BUOI_HOC bh ON bh.MaBuoiHoc = dg.MaBuoiHoc
          JOIN dbo.KHUNG_GIO_RANH kg ON kg.MaKhungGio = bh.MaKhungGio
          WHERE dg.MaNguoiViet = bh.MaHocVien
          GROUP BY kg.MaGiaSu
        ) rev ON rev.MaGiaSu = gs.MaNguoiDung
        WHERE gs.MaNguoiDung = @TutorId
          AND u.TrangThaiTaiKhoan = N'DangHoatDong'
      `);

    const tutorRow = profileResult.recordset[0];
    if (!tutorRow) {
      throw new ApiError(404, 'NOT_FOUND', `Không tìm thấy gia sư ${tutorId}.`);
    }

    const [languagesResult, certsResult, packagesResult, slotsResult, reviewsResult] = await Promise.all([
      pool.request().input('TutorId', sql.VarChar(20), tutorId).query(`
        SELECT gdn.MaNgonNgu, nn.TenNgonNgu, gdn.GioiThieuKinhNghiem
        FROM dbo.GIA_SU_DAY_NGON_NGU gdn
        JOIN dbo.NGON_NGU nn ON nn.MaNgonNgu = gdn.MaNgonNgu
        WHERE gdn.MaGiaSu = @TutorId
        ORDER BY nn.TenNgonNgu
      `),
      pool.request().input('TutorId', sql.VarChar(20), tutorId).query(`
        SELECT MaChungChi, TenChungChi, ToChucCap, NgayCap, NgayHetHan, DuongDanChungMinh
        FROM dbo.CHUNG_CHI
        WHERE MaGiaSu = @TutorId
        ORDER BY NgayCap DESC, MaChungChi
      `),
      pool.request().input('TutorId', sql.VarChar(20), tutorId).query(`
        SELECT
          g.MaGoi, g.TenGoi, g.MoTa, g.SoBuoi, g.TongHocPhi, g.SoNgaySuDung,
          g.TrangThaiMoBan, g.MaGiaSu, g.MaNgonNgu, nn.TenNgonNgu,
          CAST(g.TongHocPhi / NULLIF(g.SoBuoi, 0) AS DECIMAL(12, 0)) AS GiaMoiBuoi
        FROM dbo.GOI_CHAO_BAN g
        JOIN dbo.NGON_NGU nn ON nn.MaNgonNgu = g.MaNgonNgu
        WHERE g.MaGiaSu = @TutorId AND g.TrangThaiMoBan = N'DangMo'
        ORDER BY g.TongHocPhi ASC, g.MaGoi ASC
      `),
      pool.request().input('TutorId', sql.VarChar(20), tutorId).query(`
        SELECT kg.MaKhungGio, kg.ThoiDiemBatDau, DATEADD(MINUTE, 50, kg.ThoiDiemBatDau) AS ThoiDiemKetThuc
        FROM dbo.KHUNG_GIO_RANH kg
        WHERE kg.MaGiaSu = @TutorId
          AND ${AVAILABLE_SLOT_FILTER_SQL}
        ORDER BY kg.ThoiDiemBatDau ASC
      `),
      pool.request().input('TutorId', sql.VarChar(20), tutorId).query(`
        SELECT
          dg.MaDanhGia, dg.DiemDanhGia, dg.NhanXetTraiNghiem, dg.ThoiDiemTao,
          dg.MaBuoiHoc, dg.MaNguoiViet,
          CONCAT(
            u.Ho,
            CASE WHEN NULLIF(LTRIM(RTRIM(u.TenDem)), N'') IS NOT NULL THEN CONCAT(N' ', LTRIM(RTRIM(u.TenDem))) ELSE N'' END,
            N' ',
            u.Ten
          ) AS HoTenNguoiViet
        FROM dbo.DANH_GIA dg
        JOIN dbo.BUOI_HOC bh ON bh.MaBuoiHoc = dg.MaBuoiHoc
        JOIN dbo.KHUNG_GIO_RANH kg ON kg.MaKhungGio = bh.MaKhungGio
        JOIN dbo.NGUOI_DUNG u ON u.MaNguoiDung = dg.MaNguoiViet
        WHERE kg.MaGiaSu = @TutorId
          AND dg.MaNguoiViet = bh.MaHocVien
        ORDER BY dg.ThoiDiemTao DESC
      `),
    ]);

    let purchasedPackages = [];
    if (learnerId) {
      const boughtResult = await pool
        .request()
        .input('LearnerId', sql.VarChar(20), learnerId)
        .input('TutorId', sql.VarChar(20), tutorId)
        .query(`
          SELECT
            gdm.MaGoiDaMua, gdm.TenGoiDaChot, gdm.GiaDaChot, gdm.SoBuoiDaMua,
            gdm.SoBuoiDaTieuHao,
            COALESCE(held.SoBuoiDangGiuCho, 0) AS SoBuoiDangGiuCho,
            (gdm.SoBuoiDaMua - gdm.SoBuoiDaTieuHao) AS SoBuoiChuaTieuHao,
            CASE
              WHEN gdm.ThoiDiemHetHanHienHanh IS NOT NULL AND gdm.ThoiDiemHetHanHienHanh < SYSUTCDATETIME() THEN CAST(1 AS BIT)
              ELSE CAST(0 AS BIT)
            END AS DaHetHan,
            CASE
              WHEN gdm.TrangThaiThanhToan = N'DaThanhToan'
               AND gdm.ThoiDiemHetHanHienHanh IS NOT NULL
               AND gdm.ThoiDiemHetHanHienHanh >= SYSUTCDATETIME()
               AND (gdm.SoBuoiDaMua - gdm.SoBuoiDaTieuHao - COALESCE(held.SoBuoiDangGiuCho, 0)) > 0
              THEN (gdm.SoBuoiDaMua - gdm.SoBuoiDaTieuHao - COALESCE(held.SoBuoiDangGiuCho, 0))
              ELSE 0
            END AS CoTheDatThem,
            gdm.TrangThaiThanhToan, gdm.ThoiDiemHetHanHienHanh, g.MaNgonNgu, nn.TenNgonNgu
          FROM dbo.GOI_DA_MUA gdm
          JOIN dbo.GOI_CHAO_BAN g ON g.MaGoi = gdm.MaGoi
          JOIN dbo.NGON_NGU nn ON nn.MaNgonNgu = g.MaNgonNgu
          LEFT JOIN (
            SELECT MaGoiDaMua, COUNT(*) AS SoBuoiDangGiuCho
            FROM dbo.BUOI_HOC
            WHERE LoaiBuoiHoc = N'HocChinhThuc'
              AND TrangThaiBuoiHoc IN (${ACTIVE_LESSON_STATUSES_SQL})
            GROUP BY MaGoiDaMua
          ) held ON held.MaGoiDaMua = gdm.MaGoiDaMua
          WHERE gdm.MaHocVien = @LearnerId AND g.MaGiaSu = @TutorId
          ORDER BY gdm.ThoiDiemMua DESC
        `);
      purchasedPackages = boughtResult.recordset;
    }

    res.json({
      data: {
        tutor: {
          ...tutorRow,
          DiemTrungBinh: Number(tutorRow.DiemTrungBinh ?? 0),
          NgonNguGiangDay: languagesResult.recordset,
        },
        certificates: certsResult.recordset,
        packages: packagesResult.recordset,
        availableSlots: slotsResult.recordset,
        reviews: reviewsResult.recordset,
        purchasedPackages,
      },
    });
  });

  router.get('/student/packages', async (req, res) => {
    const user = await resolveSessionUser({ req, res, sessions, getPool, sql, required: true });
    requireStudent(user);
    const learnerId = user.userId;
    const pool = await getPool();

    const [pkgResult, txResult] = await Promise.all([
      pool.request().input('LearnerId', sql.VarChar(20), learnerId).query(`
        SELECT
          gdm.MaGoiDaMua,
          gdm.TenGoiDaChot,
          gdm.GiaDaChot,
          gdm.SoBuoiDaMua,
          gdm.SoNgaySuDungDaChot,
          gdm.ThoiDiemMua,
          gdm.TrangThaiThanhToan,
          gdm.ThoiDiemHetHanHienHanh,
          gdm.SoBuoiDaTieuHao,
          COALESCE(held.SoBuoiDangGiuCho, 0) AS SoBuoiDangGiuCho,
          (gdm.SoBuoiDaMua - gdm.SoBuoiDaTieuHao) AS SoBuoiChuaTieuHao,
          CASE
            WHEN gdm.ThoiDiemHetHanHienHanh IS NOT NULL AND gdm.ThoiDiemHetHanHienHanh < SYSUTCDATETIME() THEN CAST(1 AS BIT)
            ELSE CAST(0 AS BIT)
          END AS DaHetHan,
          CASE
            WHEN gdm.TrangThaiThanhToan = N'DaThanhToan'
             AND gdm.ThoiDiemHetHanHienHanh IS NOT NULL
             AND gdm.ThoiDiemHetHanHienHanh >= SYSUTCDATETIME()
             AND (gdm.SoBuoiDaMua - gdm.SoBuoiDaTieuHao - COALESCE(held.SoBuoiDangGiuCho, 0)) > 0
            THEN (gdm.SoBuoiDaMua - gdm.SoBuoiDaTieuHao - COALESCE(held.SoBuoiDangGiuCho, 0))
            ELSE 0
          END AS CoTheDatThem,
          gdm.MaHocVien,
          gdm.MaGoi,
          g.MaGiaSu,
          g.MaNgonNgu,
          nn.TenNgonNgu,
          CONCAT(
            u.Ho,
            CASE WHEN NULLIF(LTRIM(RTRIM(u.TenDem)), N'') IS NOT NULL THEN CONCAT(N' ', LTRIM(RTRIM(u.TenDem))) ELSE N'' END,
            N' ',
            u.Ten
          ) AS HoTenGiaSu
        FROM dbo.GOI_DA_MUA gdm
        JOIN dbo.GOI_CHAO_BAN g ON g.MaGoi = gdm.MaGoi
        JOIN dbo.NGUOI_DUNG u ON u.MaNguoiDung = g.MaGiaSu
        JOIN dbo.NGON_NGU nn ON nn.MaNgonNgu = g.MaNgonNgu
        LEFT JOIN (
          SELECT MaGoiDaMua, COUNT(*) AS SoBuoiDangGiuCho
          FROM dbo.BUOI_HOC
          WHERE LoaiBuoiHoc = N'HocChinhThuc'
            AND TrangThaiBuoiHoc IN (${ACTIVE_LESSON_STATUSES_SQL})
          GROUP BY MaGoiDaMua
        ) held ON held.MaGoiDaMua = gdm.MaGoiDaMua
        WHERE gdm.MaHocVien = @LearnerId
        ORDER BY gdm.ThoiDiemMua DESC, gdm.MaGoiDaMua DESC
      `),
      pool.request().input('LearnerId', sql.VarChar(20), learnerId).query(`
        SELECT
          gd.MaGiaoDich, gd.MaThamChieuBenThanhToan, gd.PhuongThucThanhToan,
          gd.SoTien, gd.ThoiDiemTao, gd.ThoiDiemCoKetQua, gd.TrangThaiGiaoDich, gd.MaGoiDaMua
        FROM dbo.GIAO_DICH gd
        JOIN dbo.GOI_DA_MUA gdm ON gdm.MaGoiDaMua = gd.MaGoiDaMua
        WHERE gdm.MaHocVien = @LearnerId
        ORDER BY gd.ThoiDiemTao DESC, gd.MaGiaoDich DESC
      `),
    ]);

    const txByPackage = new Map();
    for (const tx of txResult.recordset) {
      if (!txByPackage.has(tx.MaGoiDaMua)) {
        txByPackage.set(tx.MaGoiDaMua, []);
      }
      txByPackage.get(tx.MaGoiDaMua).push(tx);
    }

    const packages = pkgResult.recordset.map((pkg) => ({
      ...pkg,
      GiaoDich: txByPackage.get(pkg.MaGoiDaMua) ?? [],
    }));

    res.json({ data: packages });
  });


  router.post('/student/packages', async (req, res) => {
    const user = await resolveSessionUser({ req, res, sessions, getPool, sql });
    requireStudent(user);
    const packageId = asciiIdentifier(req.body?.packageId, 'packageId');
    const requestId = asciiIdentifier(req.body?.requestId, 'requestId');
    const pool = await getPool();
    try {
      const result = await pool.request()
        .input('MaGoiDaMua', sql.VarChar(20), requestId)
        .input('MaHocVien', sql.VarChar(20), user.userId)
        .input('MaGoi', sql.VarChar(20), packageId)
        .execute('dbo.sp_TaoGoiChoThanhToan');
      res.status(201).json({ data: result.recordset[0] });
    } catch (error) {
      if (![2601, 2627, 51270].includes(error.number)) throw error;
      const existing = await pool.request()
        .input('Id', sql.VarChar(20), requestId)
        .input('Owner', sql.VarChar(20), user.userId)
        .input('Offer', sql.VarChar(20), packageId)
        .query('SELECT MaGoiDaMua FROM dbo.GOI_DA_MUA WHERE MaGoiDaMua = @Id AND MaHocVien = @Owner AND MaGoi = @Offer;');
      if (!existing.recordset.length) throw error;
      res.json({ data: existing.recordset[0] });
    }
  });

  router.post('/schedule/book', async (req, res) => {
    const user = await resolveSessionUser({ req, res, sessions, getPool, sql });
    requireStudent(user);
    const body = req.body ?? {};
    const tutorId = asciiIdentifier(body.tutorId, 'tutorId');
    const slotId = asciiIdentifier(body.slotId, 'slotId');
    const purchasedPackageId = body.purchasedPackageId == null
      ? null : asciiIdentifier(body.purchasedPackageId, 'purchasedPackageId');
    const requestId = body.requestId == null ? null : asciiIdentifier(body.requestId, 'requestId');
    if (requestId && !/^BH[0-9A-F]{18}$/.test(requestId)) {
      throw badInput('Mã yêu cầu đặt buổi không hợp lệ.');
    }
    const pool = await getPool();
    const lessonId = requestId ?? 'BH' + randomBytes(9).toString('hex').toUpperCase();
    try {
      const result = await pool.request()
        .input('MaBuoiHoc', sql.VarChar(20), lessonId)
        .input('MaHocVien', sql.VarChar(20), user.userId)
        .input('MaGiaSu', sql.VarChar(20), tutorId)
        .input('MaKhungGio', sql.VarChar(20), slotId)
        .input('MaGoiDaMua', sql.VarChar(20), purchasedPackageId)
        .execute('dbo.sp_DatBuoiHocTuPortal');
      res.status(201).json({ data: result.recordset[0] });
    } catch (error) {
      if (!requestId || ![2601, 2627, 51271].includes(error.number)) throw error;
      const existing = await pool.request()
        .input('Id', sql.VarChar(20), requestId)
        .input('Learner', sql.VarChar(20), user.userId)
        .input('Tutor', sql.VarChar(20), tutorId)
        .input('Slot', sql.VarChar(20), slotId)
        .input('Purchase', sql.VarChar(20), purchasedPackageId)
        .query(`
          SELECT b.MaBuoiHoc
          FROM dbo.BUOI_HOC b JOIN dbo.KHUNG_GIO_RANH k ON k.MaKhungGio = b.MaKhungGio
          WHERE b.MaBuoiHoc = @Id AND b.MaHocVien = @Learner AND k.MaGiaSu = @Tutor
            AND b.MaKhungGio = @Slot
            AND (b.MaGoiDaMua = @Purchase OR (b.MaGoiDaMua IS NULL AND @Purchase IS NULL));
        `);
      if (!existing.recordset.length) throw error;
      res.json({ data: existing.recordset[0] });
    }
  });

  router.post('/schedule/availability', async (req, res) => {
    const user = await resolveSessionUser({ req, res, sessions, getPool, sql });
    requireTutor(user);
    const instant = req.body?.startsAt;
    if (typeof instant !== 'string' || !/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:00\.000Z$/.test(instant)) {
      throw badInput('Chọn ngày và giờ bắt đầu hợp lệ.');
    }
    const startsAt = new Date(instant);
    if (!Number.isFinite(startsAt.getTime()) || startsAt.toISOString() !== instant) {
      throw badInput('Chọn ngày và giờ bắt đầu hợp lệ.');
    }
    const pool = await getPool();
    const result = await pool.request()
      .input('MaKhungGio', sql.VarChar(20), 'KG' + randomBytes(9).toString('hex'))
      .input('MaGiaSu', sql.VarChar(20), user.userId)
      .input('ThoiDiemBatDau', sql.DateTime2(0), startsAt)
      .execute('dbo.sp_CongBoKhungGio');
    res.status(201).json({ data: result.recordset[0] });
  });

  router.post('/schedule/:lessonId/review', async (req, res) => {
    const user = await resolveSessionUser({ req, res, sessions, getPool, sql });
    const lessonId = asciiIdentifier(req.params.lessonId, 'lessonId');
    const { score, comment } = req.body ?? {};
    if (!Number.isInteger(score) || score < 1 || score > 5) {
      throw badInput('Chọn điểm đánh giá từ 1 đến 5.');
    }
    if (comment != null && (typeof comment !== 'string' || comment.length > 1000)) {
      throw badInput('Nhận xét tối đa 1.000 ký tự.');
    }
    const pool = await getPool();
    const result = await pool.request()
      .input('MaDanhGia', sql.VarChar(20), 'DG' + randomBytes(9).toString('hex'))
      .input('MaNguoiViet', sql.VarChar(20), user.userId)
      .input('MaBuoiHoc', sql.VarChar(20), lessonId)
      .input('DiemDanhGia', sql.TinyInt, score)
      .input('NhanXetTraiNghiem', sql.NVarChar(1000), comment?.trim() || null)
      .execute('dbo.sp_GuiDanhGiaBuoiHoc');
    res.status(201).json({ data: result.recordset[0] });
  });

  router.post('/payments/confirm', async (req, res) => {
    const user = await resolveSessionUser({ req, res, sessions, getPool, sql, required: true });
    requireStudent(user);

    const body = req.body ?? {};
    if (body.createdAt !== undefined || body.resultAt !== undefined) {
      throw badInput('Hệ thống tự ghi nhận thời điểm thanh toán, không cho phép truyền từ client.');
    }

    const transactionId = asciiIdentifier(body.transactionId, 'transactionId');
    const purchasedPackageId = asciiIdentifier(body.purchasedPackageId, 'purchasedPackageId');
    if (typeof body.method !== 'string') {
      throw badInput('Phương thức thanh toán phải là chuỗi hợp lệ.');
    }
    const method = body.method.trim();
    if (!PAYMENT_METHODS.has(method)) {
      throw badInput(`Phương thức thanh toán không hợp lệ. Chỉ hỗ trợ: ${[...PAYMENT_METHODS].join(', ')}.`);
    }
    const amount = parsePositiveAmount(body.amount);
    const externalRef = parseOptionalExternalRef(body.externalRef);

    const pool = await getPool();
    const ownerCheck = await pool
      .request()
      .input('MaGoiDaMua', sql.VarChar(20), purchasedPackageId)
      .query('SELECT MaHocVien FROM dbo.GOI_DA_MUA WHERE MaGoiDaMua = @MaGoiDaMua;');
    const pkgOwner = ownerCheck.recordset[0];
    if (!pkgOwner) {
      throw new ApiError(404, 'NOT_FOUND', `Không tìm thấy gói đã mua ${purchasedPackageId}.`);
    }
    if (pkgOwner.MaHocVien !== user.userId) {
      throw new ApiError(403, 'FORBIDDEN', 'Bạn chỉ được phép thanh toán gói học thuộc tài khoản của mình.');
    }

    try {
      const result = await pool
        .request()
        .input('MaGiaoDich', sql.NVarChar(sql.MAX), transactionId)
        .input('MaGoiDaMua', sql.NVarChar(sql.MAX), purchasedPackageId)
        .input('PhuongThucThanhToan', sql.NVarChar(sql.MAX), method)
        .input('SoTien', sql.NVarChar(sql.MAX), amount)
        .input('MaThamChieuBenThanhToan', sql.NVarChar(sql.MAX), externalRef)
        .input('ThoiDiemTao', sql.DateTime2(0), null)
        .input('ThoiDiemCoKetQua', sql.DateTime2(0), null)
        .execute('dbo.sp_XacNhanThanhToanGoi');
      res.status(201).json({ data: result.recordset[0] ?? null });
    } catch (error) {
      if (![2601, 2627, 51107].includes(error.number)) throw error;
      const existing = await pool.request()
        .input('Transaction', sql.VarChar(20), transactionId)
        .input('Purchase', sql.VarChar(20), purchasedPackageId)
        .input('Learner', sql.VarChar(20), user.userId)
        .input('Method', sql.NVarChar(30), method)
        .input('Amount', sql.Decimal(12, 0), Number(amount))
        .input('Reference', sql.VarChar(50), externalRef)
        .query(`
          SELECT m.MaGoiDaMua, m.TrangThaiThanhToan, m.ThoiDiemHetHanHienHanh, gd.MaGiaoDich, gd.ThoiDiemCoKetQua
          FROM dbo.GOI_DA_MUA m JOIN dbo.GIAO_DICH gd ON gd.MaGoiDaMua = m.MaGoiDaMua
          WHERE m.MaGoiDaMua = @Purchase AND m.MaHocVien = @Learner
            AND gd.MaGiaoDich = @Transaction AND gd.TrangThaiGiaoDich = N'ThanhCong'
            AND gd.PhuongThucThanhToan = @Method AND gd.SoTien = @Amount
            AND (gd.MaThamChieuBenThanhToan = @Reference OR
              (gd.MaThamChieuBenThanhToan IS NULL AND @Reference IS NULL));
        `);
      if (!existing.recordset.length) throw error;
      res.json({ data: existing.recordset[0] });
    }
  });

  router.get('/schedule', async (req, res) => {
    const user = await resolveSessionUser({ req, res, sessions, getPool, sql, required: true });
    const role = singleQueryString(req.query.role, 'Vai trò') || 'all';
    if (!SCHEDULE_ROLES.has(role)) {
      throw badInput('Vai trò chỉ hỗ trợ: student, tutor hoặc all.');
    }
    if (role === 'student') requireStudent(user);
    if (role === 'tutor') requireTutor(user);

    const status = singleQueryString(req.query.status, 'Trạng thái') || null;
    if (status && !SCHEDULE_STATUSES.has(status)) {
      throw badInput('Bộ lọc trạng thái buổi học không hợp lệ.');
    }

    const pool = await getPool();
    const lessonsResult = await pool
      .request()
      .input('UserId', sql.VarChar(20), user.userId)
      .input('Role', sql.VarChar(20), role)
      .input('Status', sql.NVarChar(30), status)
      .query(`
        SELECT
          bh.MaBuoiHoc,
          bh.ThoiDiemDat,
          bh.LoaiBuoiHoc,
          bh.URLPhongHoc,
          bh.TrangThaiBuoiHoc,
          bh.ThoiDiemYeuCau,
          bh.LyDoDoiHuy,
          bh.MaHocVien,
          bh.MaKhungGio,
          bh.MaKhungGioDeNghi,
          bh.MaGoiDaMua,
          bh.MaNguoiYeuCauDoi,
          kg.MaGiaSu,
          kg.ThoiDiemBatDau,
          DATEADD(MINUTE, 50, kg.ThoiDiemBatDau) AS ThoiDiemKetThuc,
          kgReq.ThoiDiemBatDau AS ThoiDiemBatDauDeNghi,
          DATEADD(MINUTE, 50, kgReq.ThoiDiemBatDau) AS ThoiDiemKetThucDeNghi,
          SYSUTCDATETIME() AS ServerNowUtc,
          CAST(CASE WHEN bh.TrangThaiBuoiHoc = N'HoanThanh' AND NOT EXISTS (
            SELECT 1 FROM dbo.DANH_GIA AS dg
            WHERE dg.MaBuoiHoc = bh.MaBuoiHoc AND dg.MaNguoiViet = @UserId
          ) THEN 1 ELSE 0 END AS BIT) AS CanReview,
          CASE
            WHEN bh.TrangThaiBuoiHoc = N'DaDat' AND kg.ThoiDiemBatDau > SYSUTCDATETIME() THEN CAST(1 AS BIT)
            ELSE CAST(0 AS BIT)
          END AS CanReschedule,
          CASE
            WHEN bh.TrangThaiBuoiHoc = N'YeuCauDoiLich'
             AND bh.MaNguoiYeuCauDoi <> @UserId
             AND kg.ThoiDiemBatDau > SYSUTCDATETIME()
             AND kgReq.ThoiDiemBatDau > SYSUTCDATETIME()
            THEN CAST(1 AS BIT)
            ELSE CAST(0 AS BIT)
          END AS CanApproveReschedule,
          CASE
            WHEN bh.TrangThaiBuoiHoc = N'YeuCauDoiLich'
             AND bh.MaNguoiYeuCauDoi <> @UserId
            THEN CAST(1 AS BIT)
            ELSE CAST(0 AS BIT)
          END AS CanRejectReschedule,
          CASE
            WHEN bh.TrangThaiBuoiHoc IN (N'DaDat', N'YeuCauDoiLich') AND kg.ThoiDiemBatDau > SYSUTCDATETIME()
            THEN CAST(1 AS BIT)
            ELSE CAST(0 AS BIT)
          END AS CanCancel,
          CONCAT(
            hvUser.Ho,
            CASE WHEN NULLIF(LTRIM(RTRIM(hvUser.TenDem)), N'') IS NOT NULL THEN CONCAT(N' ', LTRIM(RTRIM(hvUser.TenDem))) ELSE N'' END,
            N' ',
            hvUser.Ten
          ) AS HoTenHocVien,
          CONCAT(
            gsUser.Ho,
            CASE WHEN NULLIF(LTRIM(RTRIM(gsUser.TenDem)), N'') IS NOT NULL THEN CONCAT(N' ', LTRIM(RTRIM(gsUser.TenDem))) ELSE N'' END,
            N' ',
            gsUser.Ten
          ) AS HoTenGiaSu,
          gdm.TenGoiDaChot,
          nn.TenNgonNgu,
          bb.MaBienBan,
          bb.NoiDungTrongTam,
          bb.NhanXetTienDo,
          bb.BaiTapCanOnLuyen,
          bb.ThoiDiemLap AS ThoiDiemLapBienBan
        FROM dbo.BUOI_HOC bh
        JOIN dbo.KHUNG_GIO_RANH kg ON kg.MaKhungGio = bh.MaKhungGio
        LEFT JOIN dbo.KHUNG_GIO_RANH kgReq ON kgReq.MaKhungGio = bh.MaKhungGioDeNghi
        JOIN dbo.NGUOI_DUNG hvUser ON hvUser.MaNguoiDung = bh.MaHocVien
        JOIN dbo.NGUOI_DUNG gsUser ON gsUser.MaNguoiDung = kg.MaGiaSu
        LEFT JOIN dbo.GOI_DA_MUA gdm ON gdm.MaGoiDaMua = bh.MaGoiDaMua
        LEFT JOIN dbo.GOI_CHAO_BAN gcb ON gcb.MaGoi = gdm.MaGoi
        LEFT JOIN dbo.NGON_NGU nn ON nn.MaNgonNgu = gcb.MaNgonNgu
        LEFT JOIN dbo.BIEN_BAN_BUOI_HOC bb ON bb.MaBuoiHoc = bh.MaBuoiHoc
        WHERE (
          (@Role = 'student' AND bh.MaHocVien = @UserId)
          OR (@Role = 'tutor' AND kg.MaGiaSu = @UserId)
          OR (@Role = 'all' AND (bh.MaHocVien = @UserId OR kg.MaGiaSu = @UserId))
        )
        AND (
          @Status IS NULL
          OR (@Status = N'CANCELLED' AND bh.TrangThaiBuoiHoc IN (N'DaHuyGS', N'DaHuyHV', N'DaHuyHVMuon'))
          OR bh.TrangThaiBuoiHoc = @Status
        )
        ORDER BY kg.ThoiDiemBatDau ASC, bh.MaBuoiHoc ASC
      `);

    const tutorIds = [...new Set(lessonsResult.recordset.map((item) => item.MaGiaSu))];
    const availableSlotsByTutor = Object.create(null);
    const availableSlotsByLesson = Object.create(null);

    if (tutorIds.length > 0) {
      const slotRequest = pool.request()
        .input('ViewerId', sql.VarChar(20), user.userId)
        .input('ViewerRole', sql.VarChar(20), role);
      const placeholders = tutorIds.map((id, idx) => {
        slotRequest.input(`TutorId${idx}`, sql.VarChar(20), id);
        return `@TutorId${idx}`;
      });
      const slotResult = await slotRequest.query(`
        SELECT kg.MaKhungGio, kg.MaGiaSu, kg.ThoiDiemBatDau, DATEADD(MINUTE, 50, kg.ThoiDiemBatDau) AS ThoiDiemKetThuc
        FROM dbo.KHUNG_GIO_RANH kg
        WHERE kg.MaGiaSu IN (${placeholders.join(', ')})
          AND ${AVAILABLE_SLOT_FILTER_SQL}
        ORDER BY kg.ThoiDiemBatDau ASC;

        SELECT currentLesson.MaBuoiHoc, kg.MaKhungGio, kg.MaGiaSu, kg.ThoiDiemBatDau
        FROM dbo.BUOI_HOC currentLesson
        JOIN dbo.KHUNG_GIO_RANH currentSlot ON currentSlot.MaKhungGio = currentLesson.MaKhungGio
        JOIN dbo.KHUNG_GIO_RANH kg ON kg.MaGiaSu = currentSlot.MaGiaSu
        WHERE currentLesson.TrangThaiBuoiHoc = N'DaDat'
          AND currentSlot.ThoiDiemBatDau > SYSUTCDATETIME()
          AND kg.MaGiaSu IN (${placeholders.join(', ')})
          AND ((@ViewerRole IN ('student', 'all') AND currentLesson.MaHocVien = @ViewerId)
            OR (@ViewerRole IN ('tutor', 'all') AND currentSlot.MaGiaSu = @ViewerId))
          AND ${AVAILABLE_SLOT_FILTER_SQL}
          AND NOT EXISTS (
            SELECT 1
            FROM dbo.BUOI_HOC busy
            JOIN dbo.KHUNG_GIO_RANH busySlot ON busySlot.MaKhungGio = busy.MaKhungGio
            WHERE busy.TrangThaiBuoiHoc IN (${ACTIVE_LESSON_STATUSES_SQL})
              AND (busy.MaHocVien = currentLesson.MaHocVien OR busySlot.MaGiaSu = currentLesson.MaHocVien)
              AND kg.ThoiDiemBatDau < DATEADD(MINUTE, 50, busySlot.ThoiDiemBatDau)
              AND busySlot.ThoiDiemBatDau < DATEADD(MINUTE, 50, kg.ThoiDiemBatDau)
          )
        ORDER BY kg.ThoiDiemBatDau ASC;
      `);
      for (const slot of slotResult.recordsets?.[1] ?? []) {
        (availableSlotsByLesson[slot.MaBuoiHoc] ??= []).push(slot);
      }
      for (const slot of slotResult.recordset) {
        if (!availableSlotsByTutor[slot.MaGiaSu]) {
          availableSlotsByTutor[slot.MaGiaSu] = [];
        }
        availableSlotsByTutor[slot.MaGiaSu].push(slot);
      }
    }

    res.json({
      data: {
        lessons: lessonsResult.recordset,
        availableSlotsByTutor,
        availableSlotsByLesson,
      },
    });
  });

  router.post('/schedule/:lessonId/reschedule', async (req, res) => {
    const user = await resolveSessionUser({ req, res, sessions, getPool, sql, required: true });
    const lessonId = asciiIdentifier(req.params.lessonId, 'lessonId');
    const newSlotId = asciiIdentifier(req.body?.newSlotId, 'newSlotId');
    const reason = parseOptionalReason(req.body?.reason);

    const pool = await getPool();
    await pool
      .request()
      .input('MaBuoiHoc', sql.VarChar(20), lessonId)
      .input('MaNguoiYeuCau', sql.VarChar(20), user.userId)
      .input('MaKhungGioMoi', sql.VarChar(20), newSlotId)
      .input('LyDo', sql.NVarChar(1000), reason)
      .execute('dbo.sp_TaoYeuCauDoiLich');

    res.json({ data: { lessonId, status: 'YeuCauDoiLich', newSlotId } });
  });

  router.post('/schedule/:lessonId/reschedule-review', async (req, res) => {
    const user = await resolveSessionUser({ req, res, sessions, getPool, sql, required: true });
    const lessonId = asciiIdentifier(req.params.lessonId, 'lessonId');
    if (typeof req.body?.approve !== 'boolean') {
      throw badInput('approve phải là giá trị boolean (true/false).');
    }

    const pool = await getPool();
    await pool
      .request()
      .input('MaBuoiHoc', sql.VarChar(20), lessonId)
      .input('MaNguoiDuyet', sql.VarChar(20), user.userId)
      .input('ChapNhan', sql.Bit, req.body.approve ? 1 : 0)
      .execute('dbo.sp_DuyetYeuCauDoiLich');

    res.json({ data: { lessonId, approved: req.body.approve } });
  });

  router.post('/schedule/:lessonId/cancel', async (req, res) => {
    const user = await resolveSessionUser({ req, res, sessions, getPool, sql, required: true });
    const lessonId = asciiIdentifier(req.params.lessonId, 'lessonId');
    const reason = parseOptionalReason(req.body?.reason);

    const pool = await getPool();
    await pool
      .request()
      .input('MaBuoiHoc', sql.VarChar(20), lessonId)
      .input('MaNguoiHuy', sql.VarChar(20), user.userId)
      .input('LyDo', sql.NVarChar(1000), reason)
      .execute('dbo.sp_HuyBuoiHoc');

    res.json({ data: { lessonId, status: 'CANCELLED' } });
  });

  router.get('/student/roadmaps', async (req, res) => {
    const user = await resolveSessionUser({ req, res, sessions, getPool, sql, required: true });
    const requestedRole = singleQueryString(req.query.role, 'Vai trò') || user.defaultRole;
    if (!['student', 'tutor'].includes(requestedRole)) {
      throw badInput('Vai trò xem lộ trình chỉ hỗ trợ: student hoặc tutor.');
    }
    if (requestedRole === 'student') requireStudent(user);
    if (requestedRole === 'tutor') requireTutor(user);

    const pool = await getPool();
    const roadmapsResult = await pool
      .request()
      .input('LearnerId', sql.VarChar(20), requestedRole === 'student' ? user.userId : null)
      .input('TutorId', sql.VarChar(20), requestedRole === 'tutor' ? user.userId : null)
      .query(`
        SELECT
          lt.MaLoTrinh,
          lt.TenLoTrinh,
          lt.MucTieu,
          lt.NgayTao,
          lt.NgayBatDauDuKien,
          lt.NgayHoanThanhDuKien,
          lt.TrangThaiLoTrinh,
          lt.MaHocVien,
          lt.MaGiaSu,
          lt.MaNgonNgu,
          nn.TenNgonNgu,
          CONCAT(
            hvUser.Ho,
            CASE WHEN NULLIF(LTRIM(RTRIM(hvUser.TenDem)), N'') IS NOT NULL THEN CONCAT(N' ', LTRIM(RTRIM(hvUser.TenDem))) ELSE N'' END,
            N' ',
            hvUser.Ten
          ) AS HoTenHocVien,
          CONCAT(
            gsUser.Ho,
            CASE WHEN NULLIF(LTRIM(RTRIM(gsUser.TenDem)), N'') IS NOT NULL THEN CONCAT(N' ', LTRIM(RTRIM(gsUser.TenDem))) ELSE N'' END,
            N' ',
            gsUser.Ten
          ) AS HoTenGiaSu,
          dbo.fn_DanhGiaTienDoLoTrinh(lt.MaLoTrinh) AS KetQuaDanhGiaTienDo
        FROM dbo.LO_TRINH lt
        JOIN dbo.NGON_NGU nn ON nn.MaNgonNgu = lt.MaNgonNgu
        JOIN dbo.NGUOI_DUNG hvUser ON hvUser.MaNguoiDung = lt.MaHocVien
        JOIN dbo.NGUOI_DUNG gsUser ON gsUser.MaNguoiDung = lt.MaGiaSu
        WHERE (@LearnerId IS NULL OR lt.MaHocVien = @LearnerId)
          AND (@TutorId IS NULL OR lt.MaGiaSu = @TutorId)
        ORDER BY lt.NgayTao DESC, lt.MaLoTrinh ASC
      `);

    const roadmapIds = roadmapsResult.recordset.map((item) => item.MaLoTrinh);
    const itemsByRoadmap = new Map();

    if (roadmapIds.length > 0) {
      const itemRequest = pool.request();
      const placeholders = roadmapIds.map((id, idx) => {
        itemRequest.input(`RoadmapId${idx}`, sql.VarChar(20), id);
        return `@RoadmapId${idx}`;
      });
      const itemsResult = await itemRequest.query(`
        SELECT
          mh.MaLoTrinh, mh.SoThuTuDinhDanh, mh.TenMucHoc, mh.YeuCauCanDat,
          mh.TrangThaiTienDo, mh.NgayHoanThanhThucTe, mh.NhanXetCuaGiaSu,
          mh.MaChuDe, cd.TenChuDe, cd.MucDo
        FROM dbo.MUC_HOC mh
        JOIN dbo.CHU_DE_HOC_TAP cd ON cd.MaChuDe = mh.MaChuDe
        WHERE mh.MaLoTrinh IN (${placeholders.join(', ')})
        ORDER BY mh.MaLoTrinh ASC, mh.SoThuTuDinhDanh ASC
      `);
      for (const item of itemsResult.recordset) {
        if (!itemsByRoadmap.has(item.MaLoTrinh)) {
          itemsByRoadmap.set(item.MaLoTrinh, []);
        }
        itemsByRoadmap.get(item.MaLoTrinh).push(item);
      }
    }

    const roadmaps = roadmapsResult.recordset.map((rm) => {
      const items = itemsByRoadmap.get(rm.MaLoTrinh) ?? [];
      const doneCount = items.filter((item) => item.TrangThaiTienDo === 'HoanThanh').length;
      return {
        ...rm,
        TongMucHoc: items.length,
        SoMucHoanThanh: doneCount,
        MucHoc: items,
      };
    });

    res.json({ data: roadmaps });
  });

  return router;
}
