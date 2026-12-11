import test from 'node:test';
import assert from 'node:assert/strict';
import { once } from 'node:events';
import { createApp } from '../src/app.js';
import { createSessionStore } from '../src/session.js';
import { databaseConfig, sql } from '../src/db.js';

function mockDatabase(result = { recordset: [] }, error) {
  const calls = [];
  return {
    calls,
    getPool: async () => ({ request() {
      const call = { inputs: {} };
      return {
        input(name, type, value) { call.inputs[name] = { type, value }; return this; },
        async query(text) {
          if (text.includes('FROM dbo.NGUOI_DUNG u')) {
            return { recordset: [{ MaNguoiDung: call.inputs.UserId.value, TrangThaiTaiKhoan: 'DangHoatDong', IsTutor: call.inputs.UserId.value === 'ND002', IsStudent: 1 }] };
          }
          if (text.includes('SELECT MaGiaSu FROM dbo.LO_TRINH')) {
            return { recordset: [{ MaGiaSu: call.inputs.MaLoTrinh?.value === 'LT_OTHER' ? 'ND003' : 'ND002' }] };
          }
          calls.push(call);
          call.query = text;
          if (error) throw error;
          return result;
        },
        async execute(name) { calls.push(call); call.procedure = name; if (error) throw error; return result; },
      };
    } }),
  };
}
async function withApi(db, run) {
  const sessions = createSessionStore();
  const admin = sessions.create('ADMIN');
  const tutor = sessions.create('ND002');
  const student = sessions.create('ND006');
  const server = createApp({ getPool: db.getPool, sessions }).listen(0, '127.0.0.1');
  await once(server, 'listening');
  const base = `http://127.0.0.1:${server.address().port}`;
  const adminRequest = (url, options = {}) => fetch(url, { ...options, headers: { ...options.headers, Cookie: `lt_sid=${admin}` } });
  const tutorRequest = (url, options = {}) => fetch(url, { ...options, headers: { ...options.headers, Cookie: `lt_sid=${tutor}` } });
  const studentRequest = (url) => fetch(url, { headers: { Cookie: `lt_sid=${student}` } });
  try { await run(base, adminRequest, studentRequest, tutorRequest); }
  finally { await new Promise((resolve, reject) => server.close(error => error ? reject(error) : resolve())); }
}

test('lọc doanh thu gọi đúng SP, dùng tham số có kiểu và mặc định rõ ràng', async () => {
  const db = mockDatabase({ recordset: [{ MaGiaSu: 'ND002', TongDoanhThu: 3200000 }] });
  await withApi(db, async (base, tutorRequest) => {
    const response = await tutorRequest(`${base}/api/analytics/tutor-revenue?fromDate=2026-11-01&toDate=2026-11-30&languageId=NN01&minRevenue=1000000&minPackages=2`);
    assert.equal(response.status, 200);
    assert.deepEqual((await response.json()).data, [{ MaGiaSu: 'ND002', TongDoanhThu: 3200000 }]);
    assert.equal(db.calls[0].procedure, 'dbo.sp_ThongKeDoanhThuGiaSu');
    assert.equal(db.calls[0].inputs.TuNgay.type.type, sql.DateTime2);
    assert.equal(db.calls[0].inputs.TuNgay.type.scale, 0);
    assert.equal(db.calls[0].inputs.TuNgay.value.toISOString(), '2026-10-31T17:00:00.000Z');
    assert.equal(db.calls[0].inputs.MaNgonNgu.value, 'NN01');
    assert.equal(db.calls[0].inputs.DoanhThuToiThieu.value, 1000000);
    assert.equal(db.calls[0].inputs.SoGoiToiThieu.value, 2);
  });
});
test('bộ lọc tùy chọn mặc định NULL, 0 và 1', async () => {
  const db = mockDatabase();
  await withApi(db, async (base, tutorRequest) => {
    assert.equal((await tutorRequest(`${base}/api/analytics/tutor-revenue?fromDate=2026-11-01&toDate=2026-11-30`)).status, 200);
    assert.equal(db.calls[0].inputs.MaNgonNgu.value, null);
    assert.equal(db.calls[0].inputs.DoanhThuToiThieu.value, 0);
    assert.equal(db.calls[0].inputs.SoGoiToiThieu.value, 1);
  });
});
for (const [name, query] of [
  ['ngày không tồn tại', 'fromDate=2026-02-30&toDate=2026-11-30'],
  ['khoảng ngày đảo ngược', 'fromDate=2026-12-01&toDate=2026-11-30'],
  ['thiếu ngày', 'toDate=2026-11-30'],
  ['ngày lặp tham số', 'fromDate=2026-11-01&fromDate=2026-11-02&toDate=2026-11-30'],
  ['doanh thu âm', 'fromDate=2026-11-01&toDate=2026-11-30&minRevenue=-1'],
  ['số gói dạng số lẻ', 'fromDate=2026-11-01&toDate=2026-11-30&minPackages=1.2'],
  ['số gói tràn INT', 'fromDate=2026-11-01&toDate=2026-11-30&minPackages=2147483648'],
  ['chuỗi chèn SQL trong mã', "fromDate=2026-11-01&toDate=2026-11-30&languageId=NN01%27%3BDROP%20TABLE%20X"],
]) {
  test(`từ chối ${name} trước khi gọi DB`, async () => {
    const db = mockDatabase();
    await withApi(db, async (base, tutorRequest) => {
      const response = await tutorRequest(`${base}/api/analytics/tutor-revenue?${query}`);
      assert.equal(response.status, 400);
      assert.equal((await response.json()).error.code, 'INVALID_INPUT');
      assert.equal(db.calls.length, 0);
    });
  });
}
test('thu nhập gọi đúng hàm với mã được truyền bằng tham số', async () => {
  const db = mockDatabase({ recordset: [{ ThuNhapThucNhan: 2720000 }] });
  await withApi(db, async (base, _adminRequest, _studentRequest, tutorRequest) => {
    const response = await tutorRequest(`${base}/api/analytics/tutor-net-income?tutorId=ND002&fromDate=2026-11-01&toDate=2026-11-30`);
    assert.equal(response.status, 200);
    assert.equal((await response.json()).data.netIncome, 2720000);
    assert.match(db.calls[0].query, /dbo\.fn_TinhThuNhapThucNhanGiaSu\(@MaGiaSu/);
    assert.equal(db.calls[0].inputs.MaGiaSu.value, 'ND002');
    assert.ok(!db.calls[0].query.includes('ND002'));
  });
});
test('hàm thu nhập trả -1 được chuyển thành lỗi nghiệp vụ 422', async () => {
  const db = mockDatabase({ recordset: [{ ThuNhapThucNhan: -1 }] });
  await withApi(db, async (base, _adminRequest, _studentRequest, tutorRequest) => {
    assert.equal((await tutorRequest(`${base}/api/analytics/tutor-net-income?tutorId=ND002&fromDate=2026-11-01&toDate=2026-11-30`)).status, 422);
  });
});
for (const [name, value, status] of [
  ['kết quả hợp lệ', 'Đạt yêu cầu - 75%', 200],
  ['lỗi từ hàm', 'LOI: Không tồn tại lộ trình', 422],
  ['NULL từ hàm', null, 422],
]) {
  test(`tiến độ: ${name}`, async () => {
    const db = mockDatabase({ recordset: [{ KetQuaDanhGia: value }] });
    await withApi(db, async (base, _adminRequest, _studentRequest, tutorRequest) => {
      const response = await tutorRequest(`${base}/api/analytics/roadmap-progress?roadmapId=LT001`);
      assert.equal(response.status, status);
      assert.equal(db.calls[0].inputs.MaLoTrinh.value, 'LT001');
    });
  });
}
test('lookups giữ đúng ba danh sách từ SQL, không dùng danh sách viết cứng', async () => {
  const sets = [[{ id: 'ND002', name: 'Gia sư A' }], [{ id: 'NN01', name: 'Tiếng Anh' }], [{ id: 'LT001', name: 'Lộ trình A' }]];
  const db = mockDatabase({ recordsets: sets });
  await withApi(db, async (base, tutorRequest) => {
    const response = await tutorRequest(`${base}/api/lookups`);
    assert.deepEqual((await response.json()).data, { tutors: sets[0], languages: sets[1], roadmaps: sets[2] });
  });
});
for (const number of [208, 2812, 4121]) {
  test(`thiếu đối tượng SQL ${number} trả 503 và không giả lập kết quả`, async () => {
    const db = mockDatabase(undefined, { number, message: 'private internal details' });
    await withApi(db, async (base, tutorRequest) => {
      const response = await tutorRequest(`${base}/api/analytics/tutor-revenue?fromDate=2026-11-01&toDate=2026-11-30`);
      assert.equal(response.status, 503);
      const body = await response.json();
      assert.equal(body.error.code, 'SQL_DEPENDENCY_MISSING');
      assert.ok(!JSON.stringify(body).includes('private internal details'));
      assert.ok(!('data' in body));
    });
  });
}
test('không lộ chi tiết lỗi SQL không xác định', async () => {
  const db = mockDatabase(undefined, new Error('password=secret'));
  await withApi(db, async (base, tutorRequest) => {
    const response = await tutorRequest(`${base}/api/health`);
    assert.equal(response.status, 500);
    assert.ok(!(await response.text()).includes('secret'));
  });
});
test('cấu hình DB không chấp nhận mật khẩu mẫu hoặc cổng sai', () => {
  assert.throws(() => databaseConfig({ DB_SERVER: 'localhost', DB_DATABASE: 'test', DB_USER: 'sa', DB_PASSWORD: 'CHANGE_ME' }), /DB_PASSWORD/);
  assert.throws(() => databaseConfig({ DB_SERVER: 'localhost', DB_DATABASE: 'test', DB_USER: 'sa', DB_PASSWORD: 'local', DB_PORT: 'abc' }), /DB_PORT/);
});

test('ngày Việt Nam lấy đúng hai mốc UTC, gồm ngày cuối', async () => {
  const db = mockDatabase();
  await withApi(db, async (base, tutorRequest) => {
    assert.equal((await tutorRequest(`${base}/api/analytics/tutor-revenue?fromDate=2026-12-01&toDate=2026-12-01`)).status, 200);
    assert.equal(db.calls[0].inputs.TuNgay.value.toISOString(), '2026-11-30T17:00:00.000Z');
    assert.equal(db.calls[0].inputs.DenNgay.value.toISOString(), '2026-12-01T17:00:00.000Z');
  });
});
test('tiến độ trả data.progress và mã lỗi đã chốt', async () => {
  await withApi(mockDatabase({ recordset: [{ KetQuaDanhGia: 'Tot - 75%' }] }), async (base, _adminRequest, _studentRequest, tutorRequest) => {
    assert.deepEqual(await (await tutorRequest(`${base}/api/analytics/roadmap-progress?roadmapId=LT001`)).json(), { data: { progress: 'Tot - 75%' } });
  });
  await withApi(mockDatabase({ recordset: [{ KetQuaDanhGia: 'LOI: not found' }] }), async (base, _adminRequest, _studentRequest, tutorRequest) => {
    const r=await tutorRequest(`${base}/api/analytics/roadmap-progress?roadmapId=LT999`);
    assert.equal(r.status,422); assert.equal((await r.json()).error.code,'ROADMAP_NOT_FOUND');
  });
});
test('bộ lọc số gói để trống dùng mặc định 1', async () => {
  const db=mockDatabase();
  await withApi(db, async (base, tutorRequest) => {
    const response=await tutorRequest(`${base}/api/analytics/tutor-revenue?fromDate=2026-12-01&toDate=2026-12-01&minPackages=`);
    assert.equal(response.status,200);
    assert.equal(db.calls[0].inputs.SoGoiToiThieu.value,1);
  });
});

for (const [name, body, status, code] of [
  ['JSON sai cú pháp', '{', 400, 'INVALID_JSON'],
  ['JSON vượt 32 KB', JSON.stringify({ text: 'x'.repeat(33 * 1024) }), 413, 'PAYLOAD_TOO_LARGE'],
]) {
  test(`${name} trả lỗi đầu vào và không gọi DB`, async () => {
    const db = mockDatabase();
    await withApi(db, async (base, tutorRequest) => {
      const response = await tutorRequest(`${base}/api/lookups`, {
        method: 'POST', headers: { 'Content-Type': 'application/json' }, body,
      });
      assert.equal(response.status, status);
      assert.equal((await response.json()).error.code, code);
      assert.equal(db.calls.length, 0);
    });
  });
}

for (const [name, headers] of [
  ['charset JSON không hỗ trợ', { 'Content-Type': 'application/json; charset=bogus' }],
  ['encoding body không hỗ trợ', { 'Content-Type': 'application/json', 'Content-Encoding': 'compress' }],
]) {
  test(`${name} trả 415 và không gọi DB`, async () => {
    const db = mockDatabase();
    await withApi(db, async (base, tutorRequest) => {
      const response = await tutorRequest(`${base}/api/lookups`, { method: 'POST', headers, body: '{}' });
      assert.equal(response.status, 415);
      assert.equal((await response.json()).error.code, 'UNSUPPORTED_MEDIA_TYPE');
      assert.equal(db.calls.length, 0);
    });
  });
}

test('analytics phân quyền rạch ròi giữa Admin, Gia sư và Học viên', async () => {
  const db = mockDatabase({ recordset: [{ ThuNhapThucNhan: 2720000 }] });
  await withApi(db, async (base, adminRequest, studentRequest, tutorRequest) => {
    const revenueUrl = `${base}/api/analytics/tutor-revenue?fromDate=2026-11-01&toDate=2026-11-30`;
    assert.equal((await fetch(revenueUrl)).status, 401);
    assert.equal((await studentRequest(revenueUrl)).status, 403);
    assert.equal((await tutorRequest(revenueUrl)).status, 403);
    assert.equal((await adminRequest(revenueUrl)).status, 200);

    const ownIncomeUrl = `${base}/api/analytics/tutor-net-income?tutorId=ND002&fromDate=2026-11-01&toDate=2026-11-30`;
    const otherIncomeUrl = `${base}/api/analytics/tutor-net-income?tutorId=ND003&fromDate=2026-11-01&toDate=2026-11-30`;
    assert.equal((await tutorRequest(otherIncomeUrl)).status, 403);
    assert.equal((await tutorRequest(ownIncomeUrl)).status, 200);
    assert.equal((await adminRequest(otherIncomeUrl)).status, 200);

    const ownRoadmapUrl = `${base}/api/analytics/roadmap-progress?roadmapId=LT001`;
    const otherRoadmapUrl = `${base}/api/analytics/roadmap-progress?roadmapId=LT_OTHER`;
    assert.equal((await adminRequest(ownRoadmapUrl)).status, 403);
    assert.equal((await tutorRequest(otherRoadmapUrl)).status, 403);
  });
});
