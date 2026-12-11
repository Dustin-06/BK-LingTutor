import test from 'node:test';
import assert from 'node:assert/strict';
import sql from 'mssql';
import { createApp } from '../src/app.js';

function assertNVarCharMax(typeObj, paramName) {
  assert.ok(typeObj, `${paramName} thiếu khai báo kiểu SQL.`);
  assert.equal(typeObj.type, sql.NVarChar, `${paramName} phải dùng sql.NVarChar.`);
  assert.equal(typeObj.length, sql.MAX, `${paramName} phải dùng độ dài sql.MAX.`);
}

function mockPool(handler) {
  return async () => ({
    request() {
      const inputs = {};
      const types = {};
      return {
        input(name, type, value) {
          inputs[name] = value;
          types[name] = type;
          return this;
        },
        async execute(procName) {
          return handler({ kind: 'execute', procName, inputs, types });
        },
        async query(sqlText) {
          if (sqlText.includes('FROM dbo.NGUOI_DUNG u')) {
            return {
              recordset: [
                {
                  MaNguoiDung: 'ND002',
                  HoTen: 'Lê Thu Hà',
                  EmailDangNhap: 'nd002@example.com',
                  TrangThaiTaiKhoan: 'DangHoatDong',
                  MuiGio: 'Asia/Ho_Chi_Minh',
                  NgayTao: '2026-01-01T00:00:00.000Z',
                  IsTutor: 1,
                  IsStudent: 0,
                },
              ],
            };
          }
          if (sqlText.includes('SELECT MaGiaSu FROM dbo.GOI_CHAO_BAN')) {
            return { recordset: [{ MaGiaSu: 'ND002' }] };
          }
          return handler({ kind: 'query', sqlText, inputs, types });
        },
      };
    },
  });
}

async function withServer(handler, fn) {
  const app = createApp({ getPool: mockPool(handler), demoPassword: 'test-password' });
  const server = await new Promise((resolve) => {
    const s = app.listen(0, '127.0.0.1', () => resolve(s));
  });
  const { port } = server.address();
  const baseUrl = `http://127.0.0.1:${port}`;
  try {
    const loginRes = await fetch(`${baseUrl}/api/auth/login`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ email: 'nd002@example.com', password: 'test-password' }),
    });
    assert.equal(loginRes.status, 200);
    const cookie = loginRes.headers.get('set-cookie').split(';')[0];
    await fn(baseUrl, cookie);
  } finally {
    await new Promise((resolve, reject) => server.close((err) => (err ? reject(err) : resolve())));
  }
}

test('GET /api/packages gọi sp_TimKiemGoiChaoBan với đủ tham số tìm kiếm, lọc và sắp xếp', async () => {
  let captured = null;
  await withServer(
    ({ kind, procName, inputs }) => {
      captured = { kind, procName, inputs };
      return { recordset: [{ MaGoi: 'GOI001', TenGoi: 'IELTS Speaking 1-1 Cơ bản', TongHocPhi: 3500000 }] };
    },
    async (baseUrl) => {
      const res = await fetch(`${baseUrl}/api/packages?keyword=IELTS&languageId=NN01&minPrice=1000000&maxPrice=4000000&status=DangMo&sort=GiaGiam`);
      assert.equal(res.status, 200);
      const body = await res.json();
      assert.equal(body.data.length, 1);
      assert.equal(captured.kind, 'execute');
      assert.equal(captured.procName, 'dbo.sp_TimKiemGoiChaoBan');
      assert.deepEqual(captured.inputs, {
        TuKhoa: 'IELTS',
        MaNgonNgu: 'NN01',
        GiaMin: 1000000,
        GiaMax: 4000000,
        TrangThaiMoBan: 'DangMo',
        TieuChiSapXep: 'GiaGiam',
      });
    },
  );
});

test('POST /api/packages gọi sp_ThemGoiChaoBan thành công (201) và chặn các lỗi đầu vào F06/F07/F08', async () => {
  let captured = null;
  await withServer(
    ({ procName, inputs }) => {
      captured = { procName, inputs };
      return { recordset: [{ MaGoi: 'GOI009', TenGoi: inputs.TenGoi }] };
    },
    async (baseUrl, cookie) => {
      const okRes = await fetch(`${baseUrl}/api/packages`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json', Cookie: cookie },
        body: JSON.stringify({
          tutorId: 'ND002',
          languageId: 'NN01',
          name: '  IELTS Mock  ',
          description: '  Mô tả đầy đủ  ',
          lessonCount: 10,
          price: 3500000,
          validDays: 45,
          status: 'DangMo',
        }),
      });
      assert.equal(okRes.status, 201);
      assert.equal(captured.procName, 'dbo.sp_ThemGoiChaoBan');
      assert.equal(captured.inputs.TongHocPhi, '3500000');
      assert.equal(captured.inputs.MaGoi, null);

      const badCases = [
        { tutorId: 'ND002', languageId: 'NN01', name: 'Test', description: '   ', lessonCount: 5, price: 1000, validDays: 10 },
        { tutorId: 'ND002', languageId: 'NN01', name: 'Test', description: 'x'.repeat(501), lessonCount: 5, price: 1000, validDays: 10 },
        { tutorId: 'ND002', languageId: 'NN01', name: 'Test', description: 'Ok', lessonCount: 5, price: 1.001, validDays: 10 },
        { tutorId: 'ND002', languageId: 'NN01', name: 'Test', description: 'Ok', lessonCount: 5, price: '0001.001', validDays: 10 },
        { id: 'QA_é', tutorId: 'ND002', languageId: 'NN01', name: 'Test', description: 'Ok', lessonCount: 5, price: 1000, validDays: 10 },
        { id: 'ABCDEFGHIJKLMNOPQRSTX', tutorId: 'ND002', languageId: 'NN01', name: 'Test', description: 'Ok', lessonCount: 5, price: 1000, validDays: 10 },
        { tutorId: 'ND002', languageId: 'NN01', name: 'Test', description: 'Ok', lessonCount: 10, price: 1000, validDays: 9 },
      ];
      for (const badBody of badCases) {
        const res = await fetch(`${baseUrl}/api/packages`, {
          method: 'POST',
          headers: { 'Content-Type': 'application/json', Cookie: cookie },
          body: JSON.stringify(badBody),
        });
        assert.equal(res.status, 400);
        const errBody = await res.json();
        assert.equal(errBody.error.code, 'INVALID_INPUT');
      }
    },
  );
});

test('PUT /api/packages/:id & DELETE /api/packages/:id map đúng lỗi SQL 409 / 404 / 400', async () => {
  await withServer(
    ({ procName, inputs }) => {
      if (procName === 'dbo.sp_XoaGoiChaoBan' && inputs.MaGoi === 'GOI001') {
        throw Object.assign(new Error('Không thể xóa gói GOI001 vì đã có 2 lượt học viên mua.'), { number: 51137 });
      }
      if (procName === 'dbo.sp_CapNhatGoiChaoBan' && inputs.MaGoi === 'MISSING') {
        throw Object.assign(new Error('Không tìm thấy gói chào bán cần cập nhật.'), { number: 51136 });
      }
      if (procName === 'dbo.sp_ThemGoiChaoBan') {
        throw Object.assign(new Error('Gia sư chưa đăng ký giảng dạy ngôn ngữ này.'), { number: 51124 });
      }
      return { recordset: [{ MaGoi: inputs.MaGoi, MaGoiDaXoa: inputs.MaGoi }] };
    },
    async (baseUrl, cookie) => {
      const delConflict = await fetch(`${baseUrl}/api/packages/GOI001`, {
        method: 'DELETE',
        headers: { Cookie: cookie },
      });
      assert.equal(delConflict.status, 409);
      const delConflictBody = await delConflict.json();
      assert.match(delConflictBody.error.message, /GOI001/);

      const putNotFound = await fetch(`${baseUrl}/api/packages/MISSING`, {
        method: 'PUT',
        headers: { 'Content-Type': 'application/json', Cookie: cookie },
        body: JSON.stringify({
          tutorId: 'ND002', languageId: 'NN01', name: 'Test', description: 'Ok',
          lessonCount: 5, price: 1000000, validDays: 10, status: 'DangMo',
        }),
      });
      assert.equal(putNotFound.status, 404);

      const postSqlErr = await fetch(`${baseUrl}/api/packages`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json', Cookie: cookie },
        body: JSON.stringify({
          tutorId: 'ND002', languageId: 'NN01', name: 'Test', description: 'Ok',
          lessonCount: 5, price: 1000000, validDays: 10, status: 'DangMo',
        }),
      });
      assert.equal(postSqlErr.status, 400);
      const postSqlErrBody = await postSqlErr.json();
      assert.equal(postSqlErrBody.error.code, 'SQL_BUSINESS_ERROR');

      const delOk = await fetch(`${baseUrl}/api/packages/GOI008`, {
        method: 'DELETE',
        headers: { Cookie: cookie },
      });
      assert.equal(delOk.status, 200);
      const delOkBody = await delOk.json();
      assert.equal(delOkBody.data.MaGoiDaXoa, 'GOI008');
    },
  );
});

test('T02: POST/PUT/DELETE bind sql.NVarChar(sql.MAX) và chặn đầu vào biên trước khi gọi SP', async () => {
  const calls = [];
  await withServer(
    ({ procName, inputs, types }) => {
      calls.push({ procName, inputs, types });
      return { recordset: [{ MaGoi: inputs.MaGoi || 'GOI_OK', TongHocPhi: inputs.TongHocPhi, MaGoiDaXoa: inputs.MaGoi }] };
    },
    async (baseUrl, cookie) => {
      const validBody = {
        id: 'T02_VALID_20CHAR_001',
        tutorId: 'ND002',
        languageId: 'NN01',
        name: 'Gói kiểm thử T02',
        description: 'Mô tả hợp lệ cho T02',
        lessonCount: 8,
        price: `${'0'.repeat(99)}1000`,
        validDays: 30,
        status: 'DangMo',
      };

      const postOk = await fetch(`${baseUrl}/api/packages`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json', Cookie: cookie },
        body: JSON.stringify(validBody),
      });
      assert.equal(postOk.status, 201);

      const putOk = await fetch(`${baseUrl}/api/packages/T02_VALID_20CHAR_001`, {
        method: 'PUT',
        headers: { 'Content-Type': 'application/json', Cookie: cookie },
        body: JSON.stringify({ ...validBody, id: undefined }),
      });
      assert.equal(putOk.status, 200);

      const delOk = await fetch(`${baseUrl}/api/packages/T02_VALID_20CHAR_001`, {
        method: 'DELETE',
        headers: { Cookie: cookie },
      });
      assert.equal(delOk.status, 200);

      assert.equal(calls.length, 3);
      for (const param of ['MaGoi', 'TenGoi', 'MoTa', 'TongHocPhi', 'TrangThaiMoBan', 'MaGiaSu', 'MaNgonNgu']) {
        assertNVarCharMax(calls[0].types[param], `POST.${param}`);
        assertNVarCharMax(calls[1].types[param], `PUT.${param}`);
      }
      assertNVarCharMax(calls[2].types.MaGoi, 'DELETE.MaGoi');
      assert.equal(calls[0].inputs.MaGoi, 'T02_VALID_20CHAR_001');
      assert.equal(calls[0].inputs.TongHocPhi, '1000');
      assert.equal(calls[1].inputs.TongHocPhi, '1000');

      const countBeforeInvalid = calls.length;
      const longInvalidFee = `${'0'.repeat(99)}1.001`;
      const invalidPosts = [
        { ...validBody, id: 'T02_VALID_20CHAR_001X' },
        { ...validBody, id: 'QA_é' },
        { ...validBody, id: undefined, price: longInvalidFee },
        { ...validBody, id: undefined, price: 1.001 },
        { ...validBody, id: undefined, price: '0' },
        { ...validBody, id: undefined, price: '-100' },
        { ...validBody, id: undefined, price: '1000000000000' },
      ];
      for (const body of invalidPosts) {
        const res = await fetch(`${baseUrl}/api/packages`, {
          method: 'POST',
          headers: { 'Content-Type': 'application/json', Cookie: cookie },
          body: JSON.stringify(body),
        });
        assert.equal(res.status, 400);
        const err = await res.json();
        assert.equal(err.error.code, 'INVALID_INPUT');
      }

      const invalidPuts = [
        { id: 'T02_VALID_20CHAR_001X', body: validBody },
        { id: 'QA_%C3%A9', body: validBody },
        { id: 'T02_VALID_20CHAR_001', body: { ...validBody, price: longInvalidFee } },
        { id: 'T02_VALID_20CHAR_001', body: { ...validBody, price: 1.001 } },
        { id: 'T02_VALID_20CHAR_001', body: { ...validBody, price: '0' } },
        { id: 'T02_VALID_20CHAR_001', body: { ...validBody, price: '-100' } },
        { id: 'T02_VALID_20CHAR_001', body: { ...validBody, price: '1000000000000' } },
      ];
      for (const item of invalidPuts) {
        const res = await fetch(`${baseUrl}/api/packages/${item.id}`, {
          method: 'PUT',
          headers: { 'Content-Type': 'application/json', Cookie: cookie },
          body: JSON.stringify(item.body),
        });
        assert.equal(res.status, 400);
        const err = await res.json();
        assert.equal(err.error.code, 'INVALID_INPUT');
      }

      for (const badId of ['T02_VALID_20CHAR_001X', 'QA_%C3%A9']) {
        const res = await fetch(`${baseUrl}/api/packages/${badId}`, {
          method: 'DELETE',
          headers: { Cookie: cookie },
        });
        assert.equal(res.status, 400);
        const err = await res.json();
        assert.equal(err.error.code, 'INVALID_INPUT');
      }

      assert.equal(calls.length, countBeforeInvalid, 'Đầu vào T02 không hợp lệ phải bị chặn trước khi gọi SP.');
    },
  );
});

test('T03: Ánh xạ đầy đủ mã lỗi SQL nghiệp vụ/xung đột/404 và che thông báo thô của 2601/2627', async () => {
  let nextSqlError = null;
  await withServer(
    () => {
      if (nextSqlError) {
        throw Object.assign(new Error(nextSqlError.rawMessage), { number: nextSqlError.number });
      }
      return { recordset: [] };
    },
    async (baseUrl, cookie) => {
      const cases = [
        { number: 51134, status: 400, code: 'SQL_BUSINESS_ERROR', rawMessage: 'Mã gói chỉ gồm ASCII.' },
        { number: 51130, status: 400, code: 'SQL_BUSINESS_ERROR', rawMessage: 'Tổng học phí phải là số nguyên dương.' },
        { number: 51123, status: 400, code: 'SQL_BUSINESS_ERROR', rawMessage: 'Không tìm thấy gia sư.' },
        { number: 51124, status: 400, code: 'SQL_BUSINESS_ERROR', rawMessage: 'Gia sư chưa đăng ký giảng dạy ngôn ngữ này.' },
        { number: 51128, status: 400, code: 'SQL_BUSINESS_ERROR', rawMessage: 'Số ngày sử dụng phải >= số buổi học.' },
        { number: 51133, status: 409, code: 'BUSINESS_CONFLICT', rawMessage: 'Tên gói đang mở bán bị trùng.' },
        { number: 51135, status: 409, code: 'BUSINESS_CONFLICT', rawMessage: 'Mã gói đã tồn tại.' },
        { number: 51105, status: 409, code: 'BUSINESS_CONFLICT', rawMessage: 'Không được đổi gia sư hoặc ngôn ngữ của gói đã có học viên mua.' },
        { number: 51137, status: 409, code: 'BUSINESS_CONFLICT', rawMessage: 'Không thể xóa gói vì đã có học viên mua.' },
        { number: 2601, status: 409, code: 'BUSINESS_CONFLICT', rawMessage: "Cannot insert duplicate key row in object 'dbo.GOI_CHAO_BAN' with unique index 'UQ_GoiChaoBan_GiaSu_TenGoi_DangMo'.", friendly: true },
        { number: 2627, status: 409, code: 'BUSINESS_CONFLICT', rawMessage: "Violation of PRIMARY KEY constraint 'PK_GoiChaoBan'.", friendly: true },
        { number: 51136, status: 404, code: 'PACKAGE_NOT_FOUND', rawMessage: 'Không tìm thấy gói chào bán cần cập nhật.' },
      ];

      for (const c of cases) {
        nextSqlError = c;
        const res = await fetch(`${baseUrl}/api/packages/GOI001`, {
          method: 'DELETE',
          headers: { Cookie: cookie },
        });
        assert.equal(res.status, c.status, `SQL ${c.number} phải trả HTTP ${c.status}`);
        const body = await res.json();
        assert.equal(body.error.code, c.code);
        if (c.friendly) {
          assert.equal(body.error.message, 'Dữ liệu bị trùng với bản ghi hiện có (mã gói hoặc tên gói đang mở bán).');
          assert.doesNotMatch(body.error.message, /dbo\.|UQ_|PK_/);
        } else {
          assert.equal(body.error.message, c.rawMessage);
        }
      }
    },
  );
});

for (const field of ['id', 'status']) {
  for (const value of [[], [''], {}, { toString: null }]) {
    test(`POST từ chối ${field} sai kiểu ${JSON.stringify(value)} trước DB`, async () => {
      let called = false;
      await withServer(() => { called = true; return { recordset: [{}] }; }, async (base, cookie) => {
        const body = { tutorId: 'ND002', languageId: 'NN01', name: 'Test', description: 'Mô tả', lessonCount: 5, price: '1000', validDays: 10, [field]: value };
        const response = await fetch(`${base}/api/packages`, { method: 'POST', headers: { 'Content-Type': 'application/json', Cookie: cookie }, body: JSON.stringify(body) });
        assert.equal(response.status, 400);
        assert.equal((await response.json()).error.code, 'INVALID_INPUT');
        assert.equal(called, false);
      });
    });
  }
}

test('GET từ chối keyword lặp trước DB', async () => {
  let called = false;
  await withServer(() => { called = true; return { recordset: [] }; }, async (base) => {
    const response = await fetch(`${base}/api/packages?keyword=a&keyword=b`);
    assert.equal(response.status, 400);
    assert.equal((await response.json()).error.code, 'INVALID_INPUT');
    assert.equal(called, false);
  });
});

for (const number of [547, 515, 2628]) {
  test(`SQL ${number} không lộ thông báo nội bộ`, async () => {
    await withServer(() => { throw Object.assign(new Error('database PRIVATE_DB table dbo.PRIVATE_TABLE constraint SECRET_CONSTRAINT value PRIVATE_VALUE'), { number }); }, async (base, cookie) => {
      const response = await fetch(`${base}/api/packages/GOI001`, { method: 'DELETE', headers: { Cookie: cookie } });
      assert.equal(response.status, 400);
      const body = await response.json();
      assert.equal(body.error.code, 'SQL_CONSTRAINT_ERROR');
      assert.doesNotMatch(body.error.message, /PRIVATE_|SECRET_|dbo\./);
    });
  });
}
