import express from 'express';
import cors from 'cors';
import { getPool as defaultGetPool, sql } from './db.js';

import { ApiError, badInput } from './errors.js';
import { createAuthRouter } from './routes/auth.js';
import { createPackagesRouter } from './routes/packages.js';
import { createPortalRouter } from './routes/portal.js';
import { createSessionStore, requireAdmin, requireTutor, requireTutorOrAdmin, resolveSessionUser } from './session.js';

function dateValue(value, name) {
  if (typeof value !== 'string' || !/^\d{4}-\d{2}-\d{2}$/.test(value)) badInput(`${name} phải có dạng YYYY-MM-DD.`);
  const date = new Date(`${value}T00:00:00.000Z`);
  if (!Number.isFinite(date.getTime()) || date.toISOString().slice(0, 10) !== value || value < '0001-01-01') {
    badInput(`${name} không phải ngày hợp lệ.`);
  }
  return date;
}
function dateRange(query) {
  const from = dateValue(query.fromDate, 'Ngày bắt đầu');
  const to = dateValue(query.toDate, 'Ngày kết thúc');
  if (from > to) badInput('Ngày bắt đầu không được sau ngày kết thúc.');
  // Ngày người xem chọn theo lịch Việt Nam (UTC+7), gồm hết ngày cuối.
  const fromUtc = new Date(from.getTime() - 7 * 60 * 60 * 1000);
  const untilUtc = new Date(to.getTime() + 24 * 60 * 60 * 1000 - 7 * 60 * 60 * 1000);
  if (fromUtc.getUTCFullYear() < 1 || untilUtc.getUTCFullYear() > 9999) badInput('Khoảng ngày vượt giới hạn SQL.');
  return { from: fromUtc, to: untilUtc };
}
function identifier(value, name, optional = false) {
  if (optional && (value === undefined || value === '')) return null;
  if (typeof value !== 'string' || !/^[a-zA-Z0-9_-]{1,20}$/.test(value)) badInput(`${name} phải là mã dài từ 1 đến 20 ký tự.`);
  return value;
}
function nonnegativeInteger(value, name, maximum) {
  if (value === undefined || value === '') return 0;
  if (typeof value !== 'string' || !/^\d+$/.test(value)) badInput(`${name} phải là số nguyên không âm.`);
  const number = Number(value);
  if (!Number.isSafeInteger(number) || number > maximum) badInput(`${name} vượt giới hạn cho phép.`);
  return number;
}

const NOT_FOUND_SQL_ERRORS = new Set([51136]);
const CONFLICT_SQL_ERRORS = new Set([51002, 51006, 51009, 51105, 51133, 51135, 51137, 51270, 51271, 2601, 2627]);

export function createApp({
  getPool = defaultGetPool,
  origin = process.env.CORS_ORIGIN || 'http://localhost:5173',
  sessions = createSessionStore(),
  demoPassword,
} = {}) {
  const app = express();
  app.disable('x-powered-by');
  app.use(cors({ origin, credentials: true }));
  app.use(express.json({ limit: '32kb' }));

  app.get('/api/health', async (_req, res) => {
    const pool = await getPool();
    await pool.request().query('SELECT 1 AS KetNoi;');
    res.json({ data: { database: 'connected' } });
  });

  app.get('/api/lookups', async (_req, res) => {
    const pool = await getPool();
    const result = await pool.request().query(`
      SELECT g.MaNguoiDung AS id, CONCAT_WS(N' ', n.Ho, NULLIF(n.TenDem, N''), n.Ten) AS name
      FROM dbo.GIA_SU g JOIN dbo.NGUOI_DUNG n ON n.MaNguoiDung = g.MaNguoiDung
      ORDER BY n.Ten, n.Ho, g.MaNguoiDung;
      SELECT MaNgonNgu AS id, TenNgonNgu AS name FROM dbo.NGON_NGU ORDER BY TenNgonNgu, MaNgonNgu;
      SELECT MaLoTrinh AS id, TenLoTrinh AS name, MaGiaSu AS tutorId FROM dbo.LO_TRINH ORDER BY TenLoTrinh, MaLoTrinh;
    `);
    res.json({ data: { tutors: result.recordsets[0], languages: result.recordsets[1], roadmaps: result.recordsets[2] } });
  });

  app.use('/api/packages', createPackagesRouter({ getPool, sql, sessions }));
  app.use('/api/auth', createAuthRouter({ getPool, sql, sessions, demoPassword }));
  app.use('/api', createPortalRouter({ getPool, sql, sessions }));

  app.use('/api/analytics', async (req, res, next) => {
    const user = await resolveSessionUser({ req, res, sessions, getPool, sql });
    requireTutorOrAdmin(user);
    req.authUser = user;
    next();
  });

  app.get('/api/analytics/tutor-revenue', async (req, res) => {
    requireAdmin(req.authUser);
    const { from, to } = dateRange(req.query);
    const language = identifier(req.query.languageId, 'Ngôn ngữ', true);
    const minRevenue = nonnegativeInteger(req.query.minRevenue, 'Doanh thu tối thiểu', 999999999999);
    const minPackages = nonnegativeInteger(req.query.minPackages === undefined || req.query.minPackages === '' ? '1' : req.query.minPackages, 'Số gói tối thiểu', 2147483647);
    const pool = await getPool();
    const result = await pool.request()
      .input('TuNgay', sql.DateTime2(0), from).input('DenNgay', sql.DateTime2(0), to)
      .input('MaNgonNgu', sql.VarChar(20), language)
      .input('DoanhThuToiThieu', sql.Decimal(18, 0), minRevenue)
      .input('SoGoiToiThieu', sql.Int, minPackages)
      .execute('dbo.sp_ThongKeDoanhThuGiaSu');
    res.json({ data: result.recordset });
  });

  app.get('/api/analytics/tutor-net-income', async (req, res) => {
    const { from, to } = dateRange(req.query);
    const tutor = identifier(req.query.tutorId, 'Gia sư');
    if (!req.authUser.isAdmin && tutor !== req.authUser.userId) {
      throw new ApiError(403, 'FORBIDDEN', 'Bạn chỉ được xem thu nhập thực nhận của chính mình.');
    }
    const pool = await getPool();
    const result = await pool.request().input('MaGiaSu', sql.VarChar(20), tutor)
      .input('TuNgay', sql.DateTime2(0), from).input('DenNgay', sql.DateTime2(0), to)
      .query('SELECT dbo.fn_TinhThuNhapThucNhanGiaSu(@MaGiaSu, @TuNgay, @DenNgay) AS ThuNhapThucNhan;');
    const value = result.recordset[0]?.ThuNhapThucNhan;
    if (value === null || value === undefined || Number(value) < 0) {
      throw new ApiError(422, 'FUNCTION_REJECTED', 'Không tính được thu nhập. Kiểm tra mã gia sư và khoảng ngày.');
    }
    res.json({ data: { netIncome: value } });
  });

  app.get('/api/analytics/roadmap-progress', async (req, res) => {
    requireTutor(req.authUser);
    const roadmap = identifier(req.query.roadmapId, 'Lộ trình');
    const pool = await getPool();
    const ownerResult = await pool.request().input('MaLoTrinh', sql.VarChar(20), roadmap)
      .query('SELECT MaGiaSu FROM dbo.LO_TRINH WHERE MaLoTrinh = @MaLoTrinh;');
    const roadmapRow = ownerResult.recordset[0];
    if (roadmapRow?.MaGiaSu && roadmapRow.MaGiaSu !== req.authUser.userId) {
      throw new ApiError(403, 'FORBIDDEN', 'Bạn chỉ được xem tiến độ các lộ trình do mình phụ trách.');
    }
    const result = await pool.request().input('MaLoTrinh', sql.VarChar(20), roadmap)
      .query('SELECT dbo.fn_DanhGiaTienDoLoTrinh(@MaLoTrinh) AS KetQuaDanhGia;');
    const value = result.recordset[0]?.KetQuaDanhGia;
    if (typeof value !== 'string' || /^LOI\s*:/i.test(value)) {
      throw new ApiError(422, 'ROADMAP_NOT_FOUND', 'Không tìm thấy lộ trình.');
    }
    res.json({ data: { progress: value } });
  });

  app.use((_req, res) => res.status(404).json({ error: { code: 'NOT_FOUND', message: 'Đường dẫn không tồn tại.' } }));
  app.use((error, req, res, _next) => {
    if (error.type === 'entity.parse.failed') {
      return res.status(400).json({ error: { code: 'INVALID_JSON', message: 'Nội dung JSON không hợp lệ.' } });
    }
    if (error.type === 'entity.too.large') {
      return res.status(413).json({ error: { code: 'PAYLOAD_TOO_LARGE', message: 'Nội dung yêu cầu vượt quá 32 KB.' } });
    }
    if (['charset.unsupported', 'encoding.unsupported'].includes(error.type)) {
      return res.status(415).json({ error: { code: 'UNSUPPORTED_MEDIA_TYPE', message: 'Bảng mã hoặc cách mã hóa nội dung không được hỗ trợ.' } });
    }
    if (error instanceof ApiError) {
      return res.status(error.status).json({ error: { code: error.code, message: error.message } });
    }
    // Không giả lập số liệu khi phần SQL của thành viên khác chưa được cài.
    if ([208, 2812, 4121].includes(error.number)) {
      return res.status(503).json({ error: { code: 'SQL_DEPENDENCY_MISSING', message: 'Chưa có đầy đủ bảng, thủ tục hoặc hàm SQL cho chức năng này.' } });
    }
    if (NOT_FOUND_SQL_ERRORS.has(error.number)) {
      return res.status(404).json({ error: { code: 'PACKAGE_NOT_FOUND', message: error.message } });
    }
    if (CONFLICT_SQL_ERRORS.has(error.number)) {
      const message = error.number === 2601 || error.number === 2627
        ? (req.path.startsWith('/api/packages')
          ? 'Dữ liệu bị trùng với bản ghi hiện có (mã gói hoặc tên gói đang mở bán).'
          : 'Dữ liệu bị trùng với bản ghi hiện có.')
        : error.message;
      return res.status(409).json({ error: { code: 'BUSINESS_CONFLICT', message } });
    }
    if (error.number >= 50000 && error.number <= 59999) {
      return res.status(400).json({ error: { code: 'SQL_BUSINESS_ERROR', message: error.message } });
    }
    if (error.number === 547 || error.number === 515 || error.number === 2628) {
      return res.status(400).json({ error: { code: 'SQL_CONSTRAINT_ERROR', message: 'Dữ liệu thiếu, vượt độ dài hoặc không phù hợp với thông tin liên quan.' } });
    }
    if (['ESOCKET', 'ELOGIN', 'ETIMEOUT', 'ECONNCLOSED'].includes(error.code)) {
      return res.status(503).json({ error: { code: 'DATABASE_UNAVAILABLE', message: 'Không kết nối được cơ sở dữ liệu.' } });
    }
    return res.status(500).json({ error: { code: 'INTERNAL_ERROR', message: 'Không xử lý được yêu cầu.' } });
  });
  return app;
}
