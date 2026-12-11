import { randomBytes } from 'node:crypto';
import { ApiError } from './errors.js';

export const SESSION_COOKIE_NAME = 'lt_sid';
export const ADMIN_USER_ID = 'ADMIN';

export function getAdminEmail() {
  return (process.env.DEMO_ADMIN_EMAIL || 'admin@lingtutor.example').trim().toLowerCase();
}

export function buildAdminAccount() {
  return {
    userId: ADMIN_USER_ID,
    fullName: 'Quản trị viên',
    email: getAdminEmail(),
    accountStatus: 'DangHoatDong',
    timezone: 'Asia/Ho_Chi_Minh',
    createdAt: null,
    isStudent: false,
    isTutor: false,
    isAdmin: true,
    roles: ['admin'],
    defaultRole: 'admin',
    tutorProfile: null,
    studentProfile: null,
  };
}

export const USER_SELECT_SQL = `
  SELECT
    u.MaNguoiDung,
    CONCAT(
      u.Ho,
      CASE WHEN NULLIF(LTRIM(RTRIM(u.TenDem)), N'') IS NOT NULL THEN CONCAT(N' ', LTRIM(RTRIM(u.TenDem))) ELSE N'' END,
      N' ',
      u.Ten
    ) AS HoTen,
    u.EmailDangNhap,
    u.TrangThaiTaiKhoan,
    u.MuiGio,
    u.NgayTao,
    CASE WHEN gs.MaNguoiDung IS NOT NULL THEN CAST(1 AS BIT) ELSE CAST(0 AS BIT) END AS IsTutor,
    CASE WHEN hv.MaNguoiDung IS NOT NULL THEN CAST(1 AS BIT) ELSE CAST(0 AS BIT) END AS IsStudent,
    gs.GioiThieuChuyenMon,
    gs.URLVideoGioiThieu,
    gs.SoNamKinhNghiem,
    hv.NhuCauHocTap,
    hv.HinhThucHocUaThich,
    hv.TrinhDoHienTai
  FROM dbo.NGUOI_DUNG u
  LEFT JOIN dbo.GIA_SU gs ON gs.MaNguoiDung = u.MaNguoiDung
  LEFT JOIN dbo.HOC_VIEN hv ON hv.MaNguoiDung = u.MaNguoiDung
`;

export function formatAccount(row) {
  const isStudent = Boolean(row.IsStudent);
  const isTutor = Boolean(row.IsTutor);
  const roles = [];
  if (isStudent) roles.push('student');
  if (isTutor) roles.push('tutor');

  return {
    userId: row.MaNguoiDung,
    fullName: row.HoTen,
    email: row.EmailDangNhap,
    accountStatus: row.TrangThaiTaiKhoan,
    timezone: row.MuiGio,
    createdAt: row.NgayTao,
    isStudent,
    isTutor,
    isAdmin: false,
    roles,
    defaultRole: isStudent ? 'student' : (isTutor ? 'tutor' : null),
    tutorProfile: isTutor
      ? {
          bio: row.GioiThieuChuyenMon,
          videoUrl: row.URLVideoGioiThieu,
          experienceYears: row.SoNamKinhNghiem,
        }
      : null,
    studentProfile: isStudent
      ? {
          learningGoal: row.NhuCauHocTap,
          preferredFormat: row.HinhThucHocUaThich,
          currentLevel: row.TrinhDoHienTai,
        }
      : null,
  };
}

export function createSessionStore({ ttlMs = 8 * 60 * 60 * 1000 } = {}) {
  const store = new Map();
  let nextCleanupAt = 0;
  return {
    create(userId) {
      const now = Date.now();
      if (now >= nextCleanupAt) {
        for (const [key, entry] of store) {
          if (entry.expiresAt <= now) store.delete(key);
        }
        nextCleanupAt = now + Math.min(ttlMs, 60_000);
      }
      const sid = randomBytes(32).toString('hex');
      store.set(sid, { userId, expiresAt: now + ttlMs });
      return sid;
    },
    get(sid) {
      if (typeof sid !== 'string' || !sid) return null;
      const entry = store.get(sid);
      if (!entry) return null;
      if (Date.now() >= entry.expiresAt) {
        store.delete(sid);
        return null;
      }
      return entry;
    },
    delete(sid) {
      if (typeof sid === 'string' && sid) store.delete(sid);
    },
  };
}

export function parseCookie(cookieHeader, name = SESSION_COOKIE_NAME) {
  if (typeof cookieHeader !== 'string' || !cookieHeader) return null;
  for (const part of cookieHeader.split(';')) {
    const idx = part.indexOf('=');
    if (idx === -1) continue;
    const key = part.slice(0, idx).trim();
    if (key === name) {
      return decodeURIComponent(part.slice(idx + 1).trim());
    }
  }
  return null;
}

export function setSessionCookie(res, sid) {
  res.setHeader('Set-Cookie', `${SESSION_COOKIE_NAME}=${encodeURIComponent(sid)}; Path=/; HttpOnly; SameSite=Lax`);
}

export function clearSessionCookie(res) {
  res.setHeader('Set-Cookie', `${SESSION_COOKIE_NAME}=; Path=/; Max-Age=0; HttpOnly; SameSite=Lax`);
}

export async function loadUserById({ getPool, sql, userId }) {
  const pool = await getPool();
  const result = await pool
    .request()
    .input('UserId', sql.VarChar(20), userId)
    .query(`
      ${USER_SELECT_SQL}
      WHERE u.MaNguoiDung = @UserId
    `);
  return result.recordset[0] ?? null;
}

export async function resolveSessionUser({ req, res, sessions, getPool, sql, required = true }) {
  const sid = parseCookie(req.headers.cookie, SESSION_COOKIE_NAME);
  const entry = sid ? sessions?.get(sid) : null;

  if (!entry) {
    if (required) {
      if (sid && res) clearSessionCookie(res);
      throw new ApiError(401, 'UNAUTHENTICATED', 'Vui lòng đăng nhập để tiếp tục.');
    }
    return null;
  }

  if (entry.userId === ADMIN_USER_ID) {
    return buildAdminAccount();
  }

  const row = await loadUserById({ getPool, sql, userId: entry.userId });
  if (!row) {
    sessions.delete(sid);
    if (res) clearSessionCookie(res);
    if (required) {
      throw new ApiError(401, 'UNAUTHENTICATED', 'Phiên đăng nhập không còn hợp lệ. Vui lòng đăng nhập lại.');
    }
    return null;
  }

  if (row.TrangThaiTaiKhoan === 'BiKhoa') {
    sessions.delete(sid);
    if (res) clearSessionCookie(res);
    throw new ApiError(403, 'ACCOUNT_LOCKED', 'Tài khoản này đang bị khóa và không thể sử dụng.');
  }

  if (row.TrangThaiTaiKhoan !== 'DangHoatDong') {
    sessions.delete(sid);
    if (res) clearSessionCookie(res);
    throw new ApiError(403, 'ACCOUNT_INACTIVE', 'Tài khoản hiện không còn hoạt động.');
  }

  return formatAccount(row);
}

export function requireTutor(user) {
  if (!user?.isTutor) {
    throw new ApiError(403, 'FORBIDDEN', 'Chức năng này chỉ dành cho tài khoản gia sư.');
  }
}

export function requireAdmin(user) {
  if (!user?.isAdmin) {
    throw new ApiError(403, 'FORBIDDEN', 'Chức năng này chỉ dành cho quản trị viên.');
  }
}

export function requireTutorOrAdmin(user) {
  if (!user?.isTutor && !user?.isAdmin) {
    throw new ApiError(403, 'FORBIDDEN', 'Chức năng này chỉ dành cho gia sư hoặc quản trị viên.');
  }
}

export function requireStudent(user) {
  if (!user?.isStudent) {
    throw new ApiError(403, 'FORBIDDEN', 'Chức năng này chỉ dành cho tài khoản học viên.');
  }
}
