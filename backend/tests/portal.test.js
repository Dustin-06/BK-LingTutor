import test from 'node:test';
import assert from 'node:assert/strict';
import { createApp } from '../src/app.js';

process.env.DEMO_LOGIN_PASSWORD ??= 'unit-test-only-password';

const ACCOUNTS = {
  'minh@example.com': {
    MaNguoiDung: 'ND001',
    HoTen: 'Nguyễn Văn Minh',
    EmailDangNhap: 'minh@example.com',
    TrangThaiTaiKhoan: 'DangHoatDong',
    MuiGio: 'Asia/Ho_Chi_Minh',
    NgayTao: '2026-01-01T00:00:00.000Z',
    IsTutor: 1,
    IsStudent: 1,
    GioiThieuChuyenMon: 'Gia sư IELTS',
    URLVideoGioiThieu: 'https://video.example/nd001',
    SoNamKinhNghiem: 4,
    NhuCauHocTap: 'Nâng cao giao tiếp',
    HinhThucHocUaThich: 'Trực tuyến 1-1',
    TrinhDoHienTai: 'B2',
  },
  'student@example.com': {
    MaNguoiDung: 'ND006',
    HoTen: 'Đỗ Thị Giang',
    EmailDangNhap: 'student@example.com',
    TrangThaiTaiKhoan: 'DangHoatDong',
    MuiGio: 'Asia/Ho_Chi_Minh',
    NgayTao: '2026-01-01T00:00:00.000Z',
    IsTutor: 0,
    IsStudent: 1,
  },
  'locked@example.com': {
    MaNguoiDung: 'ND009',
    HoTen: 'Trần Văn Khóa',
    EmailDangNhap: 'locked@example.com',
    TrangThaiTaiKhoan: 'BiKhoa',
    MuiGio: 'Asia/Ho_Chi_Minh',
    NgayTao: '2026-01-01T00:00:00.000Z',
    IsTutor: 0,
    IsStudent: 1,
  },
};

function findUser({ email, userId }) {
  if (email && ACCOUNTS[email]) return ACCOUNTS[email];
  if (userId) return Object.values(ACCOUNTS).find((u) => u.MaNguoiDung === userId) ?? null;
  return null;
}

function mockPool(handler, { onAuthQuery } = {}) {
  return async () => ({
    request() {
      const inputs = {};
      return {
        input(name, _type, value) {
          inputs[name] = value;
          return this;
        },
        async execute(procName) {
          return handler({ kind: 'execute', procName, inputs });
        },
        async query(sqlText) {
          if (sqlText.includes('FROM dbo.NGUOI_DUNG u')) {
            if (onAuthQuery) {
              const custom = await onAuthQuery({ sqlText, inputs });
              if (custom) return custom;
            }
            const found = findUser({ email: inputs.Email, userId: inputs.UserId });
            return { recordset: found ? [found] : [] };
          }
          return handler({ kind: 'query', sqlText, inputs });
        },
      };
    },
  });
}

async function withServer(handler, fn, options) {
  const app = createApp({ getPool: mockPool(handler, options) });
  const server = await new Promise((resolve) => {
    const s = app.listen(0, '127.0.0.1', () => resolve(s));
  });
  const { port } = server.address();
  const baseUrl = `http://127.0.0.1:${port}`;
  try {
    await fn(baseUrl);
  } finally {
    await new Promise((resolve, reject) => server.close((err) => (err ? reject(err) : resolve())));
  }
}

async function loginCookie(baseUrl, email, password = process.env.DEMO_LOGIN_PASSWORD) {
  const res = await fetch(`${baseUrl}/api/auth/login`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ email, password }),
  });
  return { res, cookie: res.headers.get('set-cookie')?.split(';')[0] ?? '' };
}

test('A01/A15/A16: login đặt HttpOnly cookie, đọc DEMO_LOGIN_PASSWORD động và /me không tin ?userId', async () => {
  const previousEnv = process.env.DEMO_LOGIN_PASSWORD;
  process.env.DEMO_LOGIN_PASSWORD = 'dynamic-runtime-secret';
  try {
    let ngungSuDung = false;
    await withServer(
      () => ({ recordset: [] }),
      async (baseUrl) => {
        const unauthMe = await fetch(`${baseUrl}/api/auth/me?userId=ND001`);
        assert.equal(unauthMe.status, 401);

        const oldPwdRes = await fetch(`${baseUrl}/api/auth/login`, {
          method: 'POST',
          headers: { 'Content-Type': 'application/json' },
          body: JSON.stringify({ email: 'minh@example.com', password: 'intentionally-wrong-test-password' }),
        });
        assert.equal(oldPwdRes.status, 401);

        const { res, cookie } = await loginCookie(baseUrl, 'MINH@example.com', 'dynamic-runtime-secret');
        assert.equal(res.status, 200);
        assert.ok(cookie.startsWith('lt_sid='));
        const loginBody = await res.json();
        assert.equal(loginBody.data.user.userId, 'ND001');
        assert.deepEqual(loginBody.data.user.roles, ['student', 'tutor']);

        const meRes = await fetch(`${baseUrl}/api/auth/me?userId=ND006`, { headers: { Cookie: cookie } });
        assert.equal(meRes.status, 200);
        assert.equal((await meRes.json()).data.user.userId, 'ND001');

        const { res: lockedRes } = await loginCookie(baseUrl, 'locked@example.com', 'dynamic-runtime-secret');
        assert.equal(lockedRes.status, 403);
        const lockedBody = await lockedRes.json();
        assert.equal(lockedBody.error.code, 'ACCOUNT_LOCKED');
        assert.doesNotMatch(lockedBody.error.message, /BiKhoa|RB17/);

        const { res: stuRes, cookie: stuCookie } = await loginCookie(baseUrl, 'student@example.com', 'dynamic-runtime-secret');
        assert.equal(stuRes.status, 200);
        ngungSuDung = true;
        const inactiveMe = await fetch(`${baseUrl}/api/auth/me`, { headers: { Cookie: stuCookie } });
        assert.equal(inactiveMe.status, 403);
        assert.equal((await inactiveMe.json()).error.code, 'ACCOUNT_INACTIVE');
      },
      {
        onAuthQuery: ({ inputs }) => {
          if (inputs.UserId === 'ND006' && ngungSuDung) {
            return { recordset: [{ ...ACCOUNTS['student@example.com'], TrangThaiTaiKhoan: 'NgungSuDung' }] };
          }
          return null;
        },
      },
    );
  } finally {
    if (previousEnv === undefined) delete process.env.DEMO_LOGIN_PASSWORD;
    else process.env.DEMO_LOGIN_PASSWORD = previousEnv;
  }
});

test('A02: /api/packages chặn request chưa đăng nhập (401), học viên thuần (403) và sửa gói gia sư khác (403)', async () => {
  await withServer(
    ({ kind, sqlText }) => {
      if (kind === 'query' && sqlText.includes('FROM dbo.GOI_CHAO_BAN')) {
        return { recordset: [{ MaGiaSu: 'ND002' }] };
      }
      return null;
    },
    async (baseUrl) => {
      const validBody = {
        tutorId: 'ND002',
        languageId: 'NN01',
        name: 'Gói mới',
        description: 'Mô tả hợp lệ.',
        lessonCount: 5,
        price: 1000000,
        validDays: 30,
        status: 'DangMo',
      };

      const noAuth = await fetch(`${baseUrl}/api/packages`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify(validBody),
      });
      assert.equal(noAuth.status, 401);

      const { cookie: studentCookie } = await loginCookie(baseUrl, 'student@example.com');
      const stuPost = await fetch(`${baseUrl}/api/packages`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json', Cookie: studentCookie },
        body: JSON.stringify(validBody),
      });
      assert.equal(stuPost.status, 403);

      const { cookie: tutor1Cookie } = await loginCookie(baseUrl, 'minh@example.com');
      const otherCreate = await fetch(`${baseUrl}/api/packages`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json', Cookie: tutor1Cookie },
        body: JSON.stringify(validBody),
      });
      assert.equal(otherCreate.status, 403);

      const otherPut = await fetch(`${baseUrl}/api/packages/GOI002`, {
        method: 'PUT',
        headers: { 'Content-Type': 'application/json', Cookie: tutor1Cookie },
        body: JSON.stringify({ ...validBody, tutorId: 'ND001' }),
      });
      assert.equal(otherPut.status, 403);

      const otherDel = await fetch(`${baseUrl}/api/packages/GOI002`, {
        method: 'DELETE',
        headers: { Cookie: tutor1Cookie },
      });
      assert.equal(otherDel.status, 403);
    },
  );
});

test('Admin đăng nhập bằng email cấu hình, xem và quản lý mọi gói chào bán (không chạm SQL)', async () => {
  const executed = [];
  await withServer(
    ({ kind, procName, inputs }) => {
      if (kind === 'execute') {
        executed.push({ procName, inputs });
        return { recordset: [{ MaGoi: inputs.MaGoi || 'GOI_NEW', MaGoiDaXoa: inputs.MaGoi }] };
      }
      return { recordset: [] };
    },
    async (baseUrl) => {
      const accountsRes = await fetch(`${baseUrl}/api/auth/demo-accounts`);
      const accounts = (await accountsRes.json()).data;
      const adminAcc = accounts.find((a) => a.userId === 'ADMIN');
      assert.ok(adminAcc);
      assert.equal(adminAcc.isAdmin, true);

      const { res: loginRes, cookie: adminCookie } = await loginCookie(baseUrl, adminAcc.email);
      assert.equal(loginRes.status, 200);
      assert.deepEqual((await loginRes.json()).data.user.roles, ['admin']);

      const meRes = await fetch(`${baseUrl}/api/auth/me`, { headers: { Cookie: adminCookie } });
      assert.equal(meRes.status, 200);
      assert.equal((await meRes.json()).data.user.isAdmin, true);

      const validBody = {
        tutorId: 'ND003',
        languageId: 'NN01',
        name: 'Gói Admin tạo hộ',
        description: 'Mô tả hợp lệ.',
        lessonCount: 5,
        price: 1000000,
        validDays: 30,
        status: 'DangMo',
      };
      const createRes = await fetch(`${baseUrl}/api/packages`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json', Cookie: adminCookie },
        body: JSON.stringify(validBody),
      });
      assert.equal(createRes.status, 201);

      const putRes = await fetch(`${baseUrl}/api/packages/GOI002`, {
        method: 'PUT',
        headers: { 'Content-Type': 'application/json', Cookie: adminCookie },
        body: JSON.stringify(validBody),
      });
      assert.equal(putRes.status, 200);

      const delRes = await fetch(`${baseUrl}/api/packages/GOI002`, {
        method: 'DELETE',
        headers: { Cookie: adminCookie },
      });
      assert.equal(delRes.status, 200);

      assert.deepEqual(
        executed.map((e) => e.procName),
        ['dbo.sp_ThemGoiChaoBan', 'dbo.sp_CapNhatGoiChaoBan', 'dbo.sp_XoaGoiChaoBan'],
      );
    },
  );
});

test('A06/A09/9.2: GET /api/tutors chặn sortBy kế thừa Object, từ khóa > 150 ký tự và tham số lặp', async () => {
  let dbCalled = false;
  await withServer(
    ({ sqlText }) => {
      dbCalled = true;
      if (sqlText.includes('ORDER BY gdn.MaGiaSu, nn.TenNgonNgu')) {
        return { recordset: [{ MaGiaSu: 'ND002', MaNgonNgu: 'NN01', TenNgonNgu: 'Tiếng Anh', GioiThieuKinhNghiem: '6 năm' }] };
      }
      if (sqlText.includes('FROM dbo.GIA_SU gs')) {
        return {
          recordset: [{ MaNguoiDung: 'ND002', HoTenGiaSu: 'Lê Thu Hà', DiemTrungBinh: 4.9, SoDanhGia: 3, SoNamKinhNghiem: 6, SoGoiDangMo: 2, SoKhungGioTrong: 3 }],
        };
      }
      return { recordset: [] };
    },
    async (baseUrl) => {
      for (const badSort of ['constructor', 'toString', '__proto__', 'invalid']) {
        const res = await fetch(`${baseUrl}/api/tutors?sortBy=${badSort}`);
        assert.equal(res.status, 400);
        assert.equal((await res.json()).error.code, 'INVALID_INPUT');
      }

      const tooLong = await fetch(`${baseUrl}/api/tutors?q=${'a'.repeat(151)}`);
      assert.equal(tooLong.status, 400);

      const repeatedQ = await fetch(`${baseUrl}/api/tutors?q=a&q=b`);
      assert.equal(repeatedQ.status, 400);

      const repeatedSort = await fetch(`${baseUrl}/api/tutors?sortBy=price&sortBy=rating`);
      assert.equal(repeatedSort.status, 400);

      assert.equal(dbCalled, false, 'Các đầu vào sai phải bị chặn trước khi gọi DB.');

      const okRes = await fetch(`${baseUrl}/api/tutors?q=${encodeURIComponent('100%_test[a]')}&sortBy=rating`);
      assert.equal(okRes.status, 200);
      assert.equal((await okRes.json()).data[0].NgonNguGiangDay[0].languageName, 'Tiếng Anh');
    },
  );
});

test('A03/A07: POST /api/payments/confirm bắt buộc phiên, chặn truyền createdAt/resultAt và chặn thanh toán gói người khác', async () => {
  const spCalls = [];
  await withServer(
    ({ kind, procName, sqlText, inputs }) => {
      if (kind === 'query' && sqlText.includes('FROM dbo.GOI_DA_MUA')) {
        return { recordset: [{ MaHocVien: inputs.MaGoiDaMua === 'GDM_OTHER' ? 'ND006' : 'ND001' }] };
      }
      if (kind === 'execute') {
        spCalls.push({ procName, inputs });
        return { recordset: [{ MaGoiDaMua: 'GDM008', TrangThaiThanhToan: 'DaThanhToan', MaGiaoDich: 'GD099' }] };
      }
      return { recordset: [] };
    },
    async (baseUrl) => {
      const noSession = await fetch(`${baseUrl}/api/payments/confirm`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ transactionId: 'GD099', purchasedPackageId: 'GDM008', method: 'VNPay', amount: '1500000' }),
      });
      assert.equal(noSession.status, 401);

      const { cookie } = await loginCookie(baseUrl, 'minh@example.com');

      for (const extra of [
        { createdAt: '2035-01-01T00:00:00Z' },
        { resultAt: '2035-01-01T00:00:00Z' },
        { createdAt: { toString: null } },
        { resultAt: ['2035-01-01T00:00:00Z'] },
      ]) {
        const res = await fetch(`${baseUrl}/api/payments/confirm`, {
          method: 'POST',
          headers: { 'Content-Type': 'application/json', Cookie: cookie },
          body: JSON.stringify({
            transactionId: 'GD099',
            purchasedPackageId: 'GDM008',
            method: 'VNPay',
            amount: '1500000',
            ...extra,
          }),
        });
        assert.equal(res.status, 400);
      }

      const otherOwner = await fetch(`${baseUrl}/api/payments/confirm`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json', Cookie: cookie },
        body: JSON.stringify({
          transactionId: 'GD099',
          purchasedPackageId: 'GDM_OTHER',
          method: 'VNPay',
          amount: '1500000',
        }),
      });
      assert.equal(otherOwner.status, 403);

      const okRes = await fetch(`${baseUrl}/api/payments/confirm`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json', Cookie: cookie },
        body: JSON.stringify({
          transactionId: 'GD099',
          purchasedPackageId: 'GDM008',
          method: 'VNPay',
          amount: '1500000',
          externalRef: 'VNP-123',
        }),
      });
      assert.equal(okRes.status, 201);
      assert.equal(spCalls.length, 1);
      assert.equal(spCalls[0].procName, 'dbo.sp_XacNhanThanhToanGoi');
      assert.equal(spCalls[0].inputs.ThoiDiemTao, null);
      assert.equal(spCalls[0].inputs.ThoiDiemCoKetQua, null);
    },
  );
});

test('A08/A01/9.2: lịch học bắt buộc phiên, chặn reason > 1.000 ký tự và dùng user.userId của phiên', async () => {
  const spCalls = [];
  await withServer(
    ({ kind, procName, inputs }) => {
      if (kind === 'execute') spCalls.push({ procName, inputs });
      return { recordset: [] };
    },
    async (baseUrl) => {
      const noSession = await fetch(`${baseUrl}/api/schedule/BH001/cancel`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ actorId: 'ND001', reason: 'test' }),
      });
      assert.equal(noSession.status, 401);

      const { cookie } = await loginCookie(baseUrl, 'minh@example.com');

      const dupRole = await fetch(`${baseUrl}/api/schedule?role=tutor&role=student`, { headers: { Cookie: cookie } });
      assert.equal(dupRole.status, 400);

      const longResched = await fetch(`${baseUrl}/api/schedule/BH001/reschedule`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json', Cookie: cookie },
        body: JSON.stringify({ newSlotId: 'KG010', reason: 'a'.repeat(1001) }),
      });
      assert.equal(longResched.status, 400);

      const objCancel = await fetch(`${baseUrl}/api/schedule/BH001/cancel`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json', Cookie: cookie },
        body: JSON.stringify({ reason: { bad: true } }),
      });
      assert.equal(objCancel.status, 400);

      assert.equal(spCalls.length, 0);

      const ok1 = await fetch(`${baseUrl}/api/schedule/BH001/reschedule`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json', Cookie: cookie },
        body: JSON.stringify({ requesterId: 'SPOOFED', newSlotId: 'KG010', reason: 'a'.repeat(1000) }),
      });
      assert.equal(ok1.status, 200);

      const ok2 = await fetch(`${baseUrl}/api/schedule/BH001/reschedule-review`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json', Cookie: cookie },
        body: JSON.stringify({ approverId: 'SPOOFED', approve: true }),
      });
      assert.equal(ok2.status, 200);

      const ok3 = await fetch(`${baseUrl}/api/schedule/BH001/cancel`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json', Cookie: cookie },
        body: JSON.stringify({ actorId: 'SPOOFED', reason: 'Bận đột xuất' }),
      });
      assert.equal(ok3.status, 200);

      assert.deepEqual(
        spCalls.map((c) => c.procName),
        ['dbo.sp_TaoYeuCauDoiLich', 'dbo.sp_DuyetYeuCauDoiLich', 'dbo.sp_HuyBuoiHoc'],
      );
      assert.equal(spCalls[0].inputs.MaNguoiYeuCau, 'ND001');
      assert.equal(spCalls[1].inputs.MaNguoiDuyet, 'ND001');
      assert.equal(spCalls[2].inputs.MaNguoiHuy, 'ND001');
    },
  );
});

test('GET /api/student/roadmaps bắt buộc phiên và kiểm vai trò', async () => {
  await withServer(
    () => ({ recordset: [] }),
    async (baseUrl) => {
      const noSession = await fetch(`${baseUrl}/api/student/roadmaps`);
      assert.equal(noSession.status, 401);

      const { cookie: stuCookie } = await loginCookie(baseUrl, 'student@example.com');
      const badRole = await fetch(`${baseUrl}/api/student/roadmaps?role=tutor`, { headers: { Cookie: stuCookie } });
      assert.equal(badRole.status, 403);

      const okRes = await fetch(`${baseUrl}/api/student/roadmaps?role=student`, { headers: { Cookie: stuCookie } });
      assert.equal(okRes.status, 200);
      assert.deepEqual((await okRes.json()).data, []);
    },
  );
});

test('demo account list includes only sign-in data for active accounts with a role', async () => {
  await withServer(
    () => ({ recordset: [] }),
    async (baseUrl) => {
      const response = await fetch(baseUrl + '/api/auth/demo-accounts');
      assert.equal(response.status, 200);
      const list = (await response.json()).data;
      const [account, adminAccount] = list;
      assert.equal(account.userId, 'ND001');
      assert.deepEqual(Object.keys(account).sort(), [
        'accountStatus', 'defaultRole', 'email', 'fullName', 'isAdmin', 'isStudent', 'isTutor', 'roles', 'userId',
      ]);
      assert.equal(adminAccount.userId, 'ADMIN');
      assert.equal(adminAccount.isAdmin, true);
    },
    {
      onAuthQuery: ({ sqlText }) => {
        assert.match(sqlText, /WHERE u\.TrangThaiTaiKhoan = N'DangHoatDong'/);
        assert.match(sqlText, /hv\.MaNguoiDung IS NOT NULL OR gs\.MaNguoiDung IS NOT NULL/);
        return { recordset: [ACCOUNTS['minh@example.com']] };
      },
    },
  );
});

test('a paid request can be replayed with the same payment details', async () => {
  let confirmed = false;
  const transaction = {
    MaGoiDaMua: 'GDM001',
    MaGiaoDich: 'GD0001',
    TrangThaiThanhToan: 'DaThanhToan',
  };
  await withServer(({ kind, sqlText, procName, inputs }) => {
    if (kind === 'execute') {
      assert.equal(procName, 'dbo.sp_XacNhanThanhToanGoi');
      assert.equal(inputs.SoTien, '2400000');
      if (confirmed) throw Object.assign(new Error('Gói đã thanh toán.'), { number: 51107 });
      confirmed = true;
      return { recordset: [transaction] };
    }
    if (sqlText.includes('SELECT MaHocVien FROM')) return { recordset: [{ MaHocVien: 'ND006' }] };
    assert.equal(inputs.Learner, 'ND006');
    assert.equal(inputs.Method, 'VNPay');
    return { recordset: inputs.Reference === 'REF-1' && inputs.Amount === 2400000 ? [transaction] : [] };
  }, async (base) => {
    const { cookie } = await loginCookie(base, 'student@example.com');
    const payload = { transactionId: 'GD0001', purchasedPackageId: 'GDM001', amount: '02400000', method: 'VNPay', externalRef: 'REF-1' };
    const pay = (body) => fetch(base + '/api/payments/confirm', {
      method: 'POST',
      headers: { Cookie: cookie, 'Content-Type': 'application/json' },
      body: JSON.stringify(body),
    });
    assert.equal((await pay(payload)).status, 201);
    const again = await pay(payload);
    assert.equal(again.status, 200);
    assert.deepEqual((await again.json()).data, transaction);
    assert.equal((await pay({ ...payload, externalRef: 'REF-2' })).status, 400);
    assert.equal((await pay({ ...payload, amount: '10.5' })).status, 400);
    assert.equal((await pay({ ...payload, externalRef: 'A'.repeat(51) })).status, 400);
  });
});

test('a booking retry returns the original lesson only for the same reservation', async () => {
  let booked = false;
  const requestId = 'BH' + '0'.repeat(18);
  await withServer(({ kind, procName, inputs }) => {
    if (kind === 'execute') {
      assert.equal(procName, 'dbo.sp_DatBuoiHocTuPortal');
      assert.equal(inputs.MaBuoiHoc, requestId);
      assert.equal(inputs.MaHocVien, 'ND006');
      if (booked) throw Object.assign(new Error('Mã buổi đã tồn tại.'), { number: 2627 });
      booked = true;
      return { recordset: [{ MaBuoiHoc: requestId }] };
    }
    assert.equal(inputs.Learner, 'ND006');
    return { recordset: inputs.Slot === 'KG001' ? [{ MaBuoiHoc: requestId }] : [] };
  }, async (base) => {
    const { cookie } = await loginCookie(base, 'student@example.com');
    const place = (slotId) => fetch(base + '/api/schedule/book', {
      method: 'POST',
      headers: { Cookie: cookie, 'Content-Type': 'application/json' },
      body: JSON.stringify({ tutorId: 'ND002', slotId, requestId }),
    });
    assert.equal((await place('KG001')).status, 201);
    const again = await place('KG001');
    assert.equal(again.status, 200);
    assert.equal((await again.json()).data.MaBuoiHoc, requestId);
    assert.equal((await place('KG002')).status, 409);
  });
});
