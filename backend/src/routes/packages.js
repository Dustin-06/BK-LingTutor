import express from 'express';
import { ApiError, asciiIdentifier, badInput } from '../errors.js';
import { requireTutorOrAdmin, resolveSessionUser } from '../session.js';

const PACKAGE_STATUSES = new Set(['DangMo', 'TamNgung', 'NgungBan']);
const SORT_OPTIONS = new Set(['TenGoi', 'GiaTang', 'GiaGiam', 'SoBuoiTang', 'SoBuoiGiam']);
const MAX_PRICE = 999_999_999_999;
const MAX_SQL_INT = 2_147_483_647;

function parseFilterPrice(value, name) {
  if (value === undefined || value === null || String(value).trim() === '') {
    return null;
  }
  if (typeof value !== 'string' && typeof value !== 'number') {
    badInput(`${name} phải là số nguyên không âm.`);
  }
  const str = String(value).trim();
  if (!/^\d+$/.test(str)) {
    badInput(`${name} phải là số nguyên không âm.`);
  }
  const num = Number(str);
  if (!Number.isSafeInteger(num) || num > MAX_PRICE) {
    badInput(`${name} vượt quá 12 chữ số cho phép.`);
  }
  return num;
}

function parsePackageStatus(value, required = true, defaultValue = 'DangMo') {
  if (!required && (value === undefined || value === null)) {
    return defaultValue;
  }
  if (typeof value !== 'string') {
    badInput('Trạng thái mở bán không hợp lệ.');
  }
  const trimmed = value.trim();
  if (!required && trimmed === '') return defaultValue;
  if (!PACKAGE_STATUSES.has(trimmed)) {
    badInput('Trạng thái mở bán chỉ nhận DangMo, TamNgung hoặc NgungBan.');
  }
  return trimmed;
}

function parseRequiredText(value, name, maxLength) {
  if (typeof value !== 'string') {
    badInput(`${name} không được để trống.`);
  }
  const trimmed = value.trim();
  if (!trimmed) {
    badInput(`${name} không được để trống.`);
  }
  if (trimmed.length > maxLength) {
    badInput(`${name} không được vượt quá ${maxLength} ký tự.`);
  }
  return trimmed;
}

function parseIntegerInRange(value, name, min, max, errorMessage) {
  if (typeof value === 'string') {
    const trimmed = value.trim();
    if (!/^-?\d+$/.test(trimmed)) {
      badInput(errorMessage);
    }
    value = Number(trimmed);
  }
  if (!Number.isInteger(value) || value < min || value > max) {
    badInput(errorMessage);
  }
  return value;
}

function parsePositiveFeeString(value) {
  let raw;
  if (typeof value === 'number') {
    if (!Number.isInteger(value) || !Number.isSafeInteger(value)) {
      badInput('Tổng học phí phải là số nguyên dương lớn hơn 0 và tối đa 12 chữ số.');
    }
    raw = String(value);
  } else if (typeof value === 'string') {
    raw = value.trim();
  } else {
    badInput('Tổng học phí phải là số nguyên dương lớn hơn 0 và tối đa 12 chữ số.');
  }

  if (!/^\d+$/.test(raw)) {
    badInput('Tổng học phí phải là số nguyên dương lớn hơn 0 và tối đa 12 chữ số.');
  }
  const normalized = raw.replace(/^0+/, '');
  if (!normalized || normalized.length > 12) {
    badInput('Tổng học phí phải là số nguyên dương lớn hơn 0 và tối đa 12 chữ số.');
  }
  return normalized;
}

function parsePackageBody(body, { requireStatus, allowCustomId }) {
  if (!body || typeof body !== 'object' || Array.isArray(body)) {
    badInput('Dữ liệu gửi lên phải là đối tượng JSON hợp lệ.');
  }
  const id = allowCustomId ? asciiIdentifier(body.id, 'Mã gói', true) : null;
  const tutorId = asciiIdentifier(body.tutorId, 'Mã gia sư', false);
  const languageId = asciiIdentifier(body.languageId, 'Mã ngôn ngữ', false);
  const name = parseRequiredText(body.name, 'Tên gói chào bán', 150);
  const description = parseRequiredText(body.description, 'Mô tả gói chào bán', 500);
  const lessonCount = parseIntegerInRange(
    body.lessonCount,
    'Số buổi học',
    1,
    100,
    'Số buổi học phải là số nguyên từ 1 đến 100.',
  );
  const price = parsePositiveFeeString(body.price);
  const validDays = parseIntegerInRange(
    body.validDays,
    'Số ngày sử dụng',
    lessonCount,
    MAX_SQL_INT,
    'Số ngày sử dụng gói phải là số nguyên lớn hơn hoặc bằng số buổi học.',
  );
  const status = parsePackageStatus(body.status, requireStatus, 'DangMo');
  return { id, tutorId, languageId, name, description, lessonCount, price, validDays, status };
}

async function assertPackageOwner({ pool, sql, packageId, actorId }) {
  const ownerResult = await pool
    .request()
    .input('MaGoi', sql.VarChar(20), packageId)
    .query('SELECT MaGiaSu FROM dbo.GOI_CHAO_BAN WHERE MaGoi = @MaGoi;');
  const existing = ownerResult.recordset[0];
  if (existing && existing.MaGiaSu !== actorId) {
    throw new ApiError(403, 'FORBIDDEN', 'Bạn chỉ được phép sửa hoặc xóa gói chào bán của chính mình.');
  }
}

export function createPackagesRouter({ getPool, sql, sessions }) {
  const router = express.Router();

  router.get('/', async (req, res) => {
    if (req.query.keyword !== undefined && typeof req.query.keyword !== 'string') {
      badInput('Từ khóa tìm kiếm phải là một chuỗi duy nhất.');
    }
    const rawKeyword = req.query.keyword === undefined ? '' : req.query.keyword.trim();
    if (rawKeyword.length > 150) {
      badInput('Từ khóa tìm kiếm không được vượt quá 150 ký tự.');
    }
    const keyword = rawKeyword || null;
    const languageId = asciiIdentifier(req.query.languageId, 'Mã ngôn ngữ', true);
    const minPrice = parseFilterPrice(req.query.minPrice, 'Giá từ');
    const maxPrice = parseFilterPrice(req.query.maxPrice, 'Giá đến');
    if (minPrice !== null && maxPrice !== null && minPrice > maxPrice) {
      badInput('Giá từ phải nhỏ hơn hoặc bằng giá đến.');
    }
    const status = parsePackageStatus(req.query.status, false, null);
    const rawSort = req.query.sort === undefined || String(req.query.sort).trim() === ''
      ? 'TenGoi'
      : String(req.query.sort).trim();
    if (!SORT_OPTIONS.has(rawSort)) {
      badInput('Tiêu chí sắp xếp không hợp lệ.');
    }

    const pool = await getPool();
    const result = await pool.request()
      .input('TuKhoa', sql.NVarChar(150), keyword)
      .input('MaNgonNgu', sql.VarChar(20), languageId)
      .input('GiaMin', sql.Decimal(12, 0), minPrice)
      .input('GiaMax', sql.Decimal(12, 0), maxPrice)
      .input('TrangThaiMoBan', sql.NVarChar(20), status)
      .input('TieuChiSapXep', sql.VarChar(20), rawSort)
      .execute('dbo.sp_TimKiemGoiChaoBan');

    res.json({ data: result.recordset });
  });

  router.post('/', async (req, res) => {
    const user = await resolveSessionUser({ req, res, sessions, getPool, sql, required: true });
    requireTutorOrAdmin(user);
    const payload = parsePackageBody(req.body, { requireStatus: false, allowCustomId: true });
    if (!user.isAdmin && payload.tutorId !== user.userId) {
      throw new ApiError(403, 'FORBIDDEN', 'Bạn chỉ được phép tạo gói chào bán cho chính tài khoản gia sư của mình.');
    }
    const pool = await getPool();
    const result = await pool.request()
      .input('MaGoi', sql.NVarChar(sql.MAX), payload.id)
      .input('TenGoi', sql.NVarChar(sql.MAX), payload.name)
      .input('MoTa', sql.NVarChar(sql.MAX), payload.description)
      .input('SoBuoi', sql.Int, payload.lessonCount)
      .input('TongHocPhi', sql.NVarChar(sql.MAX), payload.price)
      .input('SoNgaySuDung', sql.Int, payload.validDays)
      .input('TrangThaiMoBan', sql.NVarChar(sql.MAX), payload.status)
      .input('MaGiaSu', sql.NVarChar(sql.MAX), payload.tutorId)
      .input('MaNgonNgu', sql.NVarChar(sql.MAX), payload.languageId)
      .execute('dbo.sp_ThemGoiChaoBan');

    res.status(201).json({ data: result.recordset[0] });
  });

  router.put('/:id', async (req, res) => {
    const user = await resolveSessionUser({ req, res, sessions, getPool, sql, required: true });
    requireTutorOrAdmin(user);
    const id = asciiIdentifier(req.params.id, 'Mã gói', false);
    const payload = parsePackageBody(req.body, { requireStatus: true, allowCustomId: false });
    if (!user.isAdmin && payload.tutorId !== user.userId) {
      throw new ApiError(403, 'FORBIDDEN', 'Bạn không thể chuyển gói chào bán sang gia sư khác.');
    }
    const pool = await getPool();
    if (!user.isAdmin) {
      await assertPackageOwner({ pool, sql, packageId: id, actorId: user.userId });
    }
    const result = await pool.request()
      .input('MaGoi', sql.NVarChar(sql.MAX), id)
      .input('TenGoi', sql.NVarChar(sql.MAX), payload.name)
      .input('MoTa', sql.NVarChar(sql.MAX), payload.description)
      .input('SoBuoi', sql.Int, payload.lessonCount)
      .input('TongHocPhi', sql.NVarChar(sql.MAX), payload.price)
      .input('SoNgaySuDung', sql.Int, payload.validDays)
      .input('TrangThaiMoBan', sql.NVarChar(sql.MAX), payload.status)
      .input('MaGiaSu', sql.NVarChar(sql.MAX), payload.tutorId)
      .input('MaNgonNgu', sql.NVarChar(sql.MAX), payload.languageId)
      .execute('dbo.sp_CapNhatGoiChaoBan');

    res.json({ data: result.recordset[0] });
  });

  router.delete('/:id', async (req, res) => {
    const user = await resolveSessionUser({ req, res, sessions, getPool, sql, required: true });
    requireTutorOrAdmin(user);
    const id = asciiIdentifier(req.params.id, 'Mã gói', false);
    const pool = await getPool();
    if (!user.isAdmin) {
      await assertPackageOwner({ pool, sql, packageId: id, actorId: user.userId });
    }
    const result = await pool.request()
      .input('MaGoi', sql.NVarChar(sql.MAX), id)
      .execute('dbo.sp_XoaGoiChaoBan');

    res.json({ data: result.recordset[0] });
  });

  return router;
}
