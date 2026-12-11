import express from 'express';
import { ApiError } from '../errors.js';
import {
  ADMIN_USER_ID,
  buildAdminAccount,
  clearSessionCookie,
  formatAccount,
  getAdminEmail,
  parseCookie,
  resolveSessionUser,
  SESSION_COOKIE_NAME,
  setSessionCookie,
  USER_SELECT_SQL,
} from '../session.js';

export function createAuthRouter({ getPool, sql, sessions, demoPassword }) {
  const router = express.Router();

  router.get('/demo-accounts', async (_req, res) => {
    const pool = await getPool();
    const result = await pool.request().query(`
      ${USER_SELECT_SQL}
      WHERE u.TrangThaiTaiKhoan = N'DangHoatDong'
        AND (hv.MaNguoiDung IS NOT NULL OR gs.MaNguoiDung IS NOT NULL)
      ORDER BY u.MaNguoiDung
    `);
    const accounts = result.recordset.map((row) => {
      const { userId, fullName, email, accountStatus, isStudent, isTutor, isAdmin, roles, defaultRole } = formatAccount(row);
      return { userId, fullName, email, accountStatus, isStudent, isTutor, isAdmin, roles, defaultRole };
    });
    const admin = buildAdminAccount();
    accounts.push({
      userId: admin.userId,
      fullName: admin.fullName,
      email: admin.email,
      accountStatus: admin.accountStatus,
      isStudent: admin.isStudent,
      isTutor: admin.isTutor,
      isAdmin: admin.isAdmin,
      roles: admin.roles,
      defaultRole: admin.defaultRole,
    });
    res.json({ data: accounts });
  });

  router.post('/login', async (req, res) => {
    if (typeof req.body?.email !== 'string' || typeof req.body?.password !== 'string') {
      throw new ApiError(400, 'INVALID_INPUT', 'Email và mật khẩu phải là chuỗi hợp lệ.');
    }
    const email = req.body.email.trim().toLowerCase();
    const password = req.body.password;

    if (!email || !password) {
      throw new ApiError(400, 'INVALID_INPUT', 'Vui lòng nhập đầy đủ email đăng nhập và mật khẩu.');
    }

    const expectedPassword = demoPassword ?? process.env.DEMO_LOGIN_PASSWORD;
    if (!expectedPassword) {
      throw new ApiError(503, 'DEMO_NOT_CONFIGURED', 'Cần đặt DEMO_LOGIN_PASSWORD để đăng nhập demo.');
    }
    if (email === getAdminEmail()) {
      if (password !== expectedPassword) {
        throw new ApiError(401, 'INVALID_CREDENTIALS', 'Email hoặc mật khẩu demo không đúng.');
      }
      const admin = buildAdminAccount();
      const sid = sessions.create(ADMIN_USER_ID);
      setSessionCookie(res, sid);
      return res.json({ data: { user: admin } });
    }

    const pool = await getPool();
    const result = await pool
      .request()
      .input('Email', sql.NVarChar(255), email)
      .query(`
        ${USER_SELECT_SQL}
        WHERE LOWER(u.EmailDangNhap) = @Email
      `);

    const row = result.recordset[0];
    if (!row || password !== expectedPassword) {
      throw new ApiError(401, 'INVALID_CREDENTIALS', 'Email hoặc mật khẩu demo không đúng.');
    }

    if (row.TrangThaiTaiKhoan === 'BiKhoa') {
      throw new ApiError(403, 'ACCOUNT_LOCKED', 'Tài khoản này đang bị khóa. Vui lòng liên hệ quản trị viên.');
    }

    if (row.TrangThaiTaiKhoan !== 'DangHoatDong') {
      throw new ApiError(403, 'ACCOUNT_INACTIVE', 'Tài khoản hiện đã ngừng sử dụng, không thể đăng nhập.');
    }

    const user = formatAccount(row);
    if (!user.roles.length) {
      throw new ApiError(403, 'ROLE_NOT_ASSIGNED', 'Tài khoản chưa được gán vai trò Học viên hoặc Gia sư.');
    }

    const sid = sessions.create(user.userId);
    setSessionCookie(res, sid);
    res.json({ data: { user } });
  });

  router.post('/logout', (req, res) => {
    const sid = parseCookie(req.headers.cookie, SESSION_COOKIE_NAME);
    if (sid) sessions?.delete(sid);
    clearSessionCookie(res);
    res.json({ data: { ok: true } });
  });

  router.get('/me', async (req, res) => {
    const user = await resolveSessionUser({ req, res, sessions, getPool, sql, required: true });
    res.json({ data: { user } });
  });

  return router;
}
