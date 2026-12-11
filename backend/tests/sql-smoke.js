// Dùng SQL Server thật. Không tạo procedure/function giả để cho báo cáo chạy xanh.
import dotenv from 'dotenv';
import { fileURLToPath } from 'node:url';
import { once } from 'node:events';
import assert from 'node:assert/strict';
import { createApp } from '../src/app.js';
import { createSessionStore } from '../src/session.js';
import { closePool, getPool, sql } from '../src/db.js';

dotenv.config({ path: fileURLToPath(new URL('../.env', import.meta.url)), quiet: true });
// Hai hợp đồng riêng: DB thiếu phụ thuộc trả 503, DB đủ SQL thật phải trả 200.
const fullSchema = process.argv.includes('--full-schema');
await getPool();
const sessions = createSessionStore();
const cookie = `lt_sid=${sessions.create('ND002')}`;
const request = (url) => fetch(url, { headers: { Cookie: cookie } });
const server = createApp({ sessions }).listen(0, '127.0.0.1');
await once(server, 'listening');
const base = `http://127.0.0.1:${server.address().port}`;
try {
  const pool = await getPool();
  const accounts = await pool.request().query(`
    SELECT MaNguoiDung, TrangThaiTaiKhoan FROM dbo.NGUOI_DUNG
    WHERE MaNguoiDung IN ('ND009','ND010') ORDER BY MaNguoiDung;
    SELECT name FROM sys.check_constraints
    WHERE parent_object_id=OBJECT_ID('dbo.NGUOI_DUNG')
      AND name='CK_NguoiDung_TrangThaiTaiKhoan' AND is_disabled=0 AND is_not_trusted=0;
  `);
  assert.deepEqual(accounts.recordsets[0], [
    { MaNguoiDung: 'ND009', TrangThaiTaiKhoan: 'BiKhoa' },
    { MaNguoiDung: 'ND010', TrangThaiTaiKhoan: 'NgungSuDung' },
  ]);
  assert.equal(accounts.recordsets[1].length, 1);
  console.log('PASS kết nối đúng B01 thật, CHECK đang bật và seed có BiKhoa/NgungSuDung.');
  const dates = await pool.request()
    .input('TuNgay', sql.DateTime2(0), new Date('2026-11-30T17:00:00Z'))
    .input('DenNgay', sql.DateTime2(0), new Date('2026-12-01T17:00:00Z'))
    .query(`SELECT t FROM (VALUES
      (CAST('2026-11-30T16:59:59' AS datetime2(0))),
      (CAST('2026-11-30T17:00:00' AS datetime2(0))),
      (CAST('2026-12-01T16:59:59' AS datetime2(0))),
      (CAST('2026-12-01T17:00:00' AS datetime2(0)))) v(t)
      WHERE t>=@TuNgay AND t<@DenNgay ORDER BY t;`);
  assert.deepEqual(dates.recordset.map(x => x.t.toISOString()),
    ['2026-11-30T17:00:00.000Z', '2026-12-01T16:59:59.000Z']);
  console.log('PASS SQL thật giữ phần giờ UTC, nhận đầu kỳ và loại đúng cuối kỳ.');
  const rights = await pool.request().query(`SELECT
    HAS_PERMS_BY_NAME('dbo.BUOI_HOC','OBJECT','INSERT') AS Them,
    HAS_PERMS_BY_NAME('dbo.BUOI_HOC','OBJECT','UPDATE') AS Sua,
    HAS_PERMS_BY_NAME('dbo.BUOI_HOC','OBJECT','DELETE') AS Xoa;`);
  assert.deepEqual(rights.recordset[0], { Them: 0, Sua: 0, Xoa: 0 });
  console.log('PASS tài khoản backend không có quyền INSERT/UPDATE/DELETE trực tiếp buổi học.');
  await assert.rejects(pool.request().query(`UPDATE dbo.BUOI_HOC
    SET ThoiDiemYeuCau='2026-01-01',TrangThaiBuoiHoc=N'DaHuyHV'
    WHERE MaBuoiHoc='RT_APP_CANCEL';`), e => e.number === 229);
  console.log('PASS SQL từ chối UPDATE giả thời điểm hủy bằng principal ứng dụng.');
  const fixture = await pool.request().query("SELECT MaHocVien FROM dbo.BUOI_HOC WHERE MaBuoiHoc='RT_APP_CANCEL';");
  const learner = fixture.recordset[0]?.MaHocVien;
  assert.match(learner || '', /^[A-Za-z0-9_-]{1,20}$/);
  await assert.rejects(pool.request().input('MaBuoiHoc', sql.VarChar(20), 'RT_APP_CANCEL')
    .input('MaNguoiHuy', sql.VarChar(20), 'ND008').execute('dbo.sp_HuyBuoiHoc'),
    e => e.number === 51031);
  console.log('PASS thủ tục từ chối người ngoài buổi học.');
  await assert.rejects(pool.request().input('MaBuoiHoc', sql.VarChar(20), 'RT_APP_CANCEL')
    .input('MaNguoiHuy', sql.VarChar(20), learner)
    .input('ThoiDiemYeuCau', sql.DateTime2(0), new Date('2026-01-01T00:00:00Z'))
    .execute('dbo.sp_HuyBuoiHoc'), e => e.number === 8145);
  console.log('PASS thủ tục không nhận tham số thời điểm hủy do người gọi gửi.');
  const cancelled = await pool.request().input('MaHocVien', sql.VarChar(20), learner).query(`BEGIN TRAN;
    EXEC dbo.sp_HuyBuoiHoc 'RT_APP_CANCEL',@MaHocVien;
    SELECT TrangThaiBuoiHoc,ThoiDiemYeuCau,CONVERT(datetime2(0),SYSUTCDATETIME()) AS GioServer
      FROM dbo.BUOI_HOC WHERE MaBuoiHoc='RT_APP_CANCEL';
    ROLLBACK;`);
  assert.equal(cancelled.recordset[0].TrangThaiBuoiHoc, 'DaHuyHVMuon');
  assert.ok(Math.abs(cancelled.recordset[0].ThoiDiemYeuCau - cancelled.recordset[0].GioServer) <= 1000);
  console.log('PASS principal ứng dụng EXECUTE hủy thành công bằng giờ server, không cần UPDATE trực tiếp.');
  const health = await fetch(`${base}/api/health`);
  assert.equal(health.status, 200);
  assert.equal((await health.json()).data.database, 'connected');
  const lookups = await fetch(`${base}/api/lookups`);
  assert.equal(lookups.status, 200);
  const { data } = await lookups.json();
  assert.ok(data.tutors.length >= 5 && data.languages.length >= 5 && data.roadmaps.length >= 5);
  console.log('PASS HTTP health và lookups đọc SQL Server thật.');
  if (fullSchema) {
    const schema = await pool.request().query('SELECT COUNT(*) AS SoBang FROM sys.tables WHERE is_ms_shipped=0;');
    assert.equal(schema.recordset[0].SoBang, 22);
    const revenue = await request(base + '/api/analytics/tutor-revenue?fromDate=2026-11-10&toDate=2026-11-10');
    assert.equal(revenue.status, 200);
    const revenueBody = await revenue.json();
    assert.equal(revenueBody.data.find(row => row.MaGiaSu === 'ND002')?.TongDoanhThu, 3200000);
    console.log('PASS HTTP 200 gọi SP Minh thật: ND002 doanh thu ngày 10/11 VN là 3.200.000.');
    const income = await request(base + '/api/analytics/tutor-net-income?tutorId=ND002&fromDate=2026-11-10&toDate=2026-11-10');
    assert.equal(income.status, 200);
    assert.equal((await income.json()).data.netIncome, 2720000);
    console.log('PASS HTTP 200 gọi hàm Trí thật: ND002 thực nhận 2.720.000.');
    const progress = await request(base + '/api/analytics/roadmap-progress?roadmapId=LT009');
    assert.equal(progress.status, 200);
    assert.equal((await progress.json()).data.progress, 'Hoàn thành - 100.00%');
    console.log('PASS HTTP 200 gọi hàm tiến độ thật: LT009 Hoàn thành - 100.00%.');
    const filteredQuery = '/api/analytics/tutor-revenue?fromDate=2026-11-10&toDate=2026-11-10&languageId=NN01&minRevenue=1000000&minPackages=1';
    const filtered = await request(base + filteredQuery);
    assert.equal(filtered.status, 200);
    const expected = await pool.request()
      .input('TuNgay', sql.DateTime2(0), new Date('2026-11-09T17:00:00Z'))
      .input('DenNgay', sql.DateTime2(0), new Date('2026-11-10T17:00:00Z'))
      .input('MaNgonNgu', sql.VarChar(20), 'NN01')
      .input('DoanhThuToiThieu', sql.Decimal(18, 0), 1000000)
      .input('SoGoiToiThieu', sql.Int, 1)
      .execute('dbo.sp_ThongKeDoanhThuGiaSu');
    assert.ok(expected.recordset.length > 0);
    assert.deepEqual((await filtered.json()).data, expected.recordset);
    console.log('PASS HTTP bộ lọc ngôn ngữ/doanh thu/số gói khớp gọi SP thật trực tiếp.');
    const empty = await request(base + '/api/analytics/tutor-revenue?fromDate=2026-11-10&toDate=2026-11-10&languageId=NO_SUCH_LANGUAGE');
    assert.equal(empty.status, 200);
    assert.deepEqual((await empty.json()).data, []);
    console.log('PASS HTTP bộ lọc không khớp trả danh sách rỗng.');
    for (const [path, code] of [
      ['/api/analytics/tutor-net-income?tutorId=NO_SUCH_TUTOR&fromDate=2026-11-10&toDate=2026-11-10', 'FUNCTION_REJECTED'],
      ['/api/analytics/roadmap-progress?roadmapId=NO_SUCH_ROADMAP', 'ROADMAP_NOT_FOUND'],
    ]) {
      const response = await request(base + path);
      assert.equal(response.status, 422);
      assert.equal((await response.json()).error.code, code);
    }
    console.log('PASS HTTP mã gia sư/lộ trình không tồn tại nhận 422 từ hàm SQL thật.');
  } else for (const path of [
    '/api/analytics/tutor-revenue?fromDate=2026-11-01&toDate=2026-11-30',
    '/api/analytics/tutor-net-income?tutorId=ND002&fromDate=2026-11-01&toDate=2026-11-30',
    '/api/analytics/roadmap-progress?roadmapId=LT001',
  ]) {
    const response = await request(base + path);
    const body = await response.json();
    // Bộ SQL hiện tại chưa có ba đối tượng của Minh/Trí. Đây là kiểm thử xử lý
    // phụ thuộc thiếu, không phải kiểm chứng kết quả tính của ba đối tượng đó.
    assert.equal(response.status, 503);
    assert.equal(body.error.code, 'SQL_DEPENDENCY_MISSING');
    console.log(`PASS báo thiếu SQL thật: ${path.split('?')[0]}`);
  }
  const invalid = await request(base + '/api/analytics/tutor-revenue?fromDate=2026-02-30&toDate=2026-11-30');
  assert.equal(invalid.status, 400);
  assert.equal((await invalid.json()).error.code, 'INVALID_INPUT');
  console.log('PASS HTTP ngày không tồn tại nhận 400.');
  const invalidJson = await request(base + '/api/lookups', {
    method: 'POST', headers: { 'Content-Type': 'application/json' }, body: '{',
  });
  assert.equal(invalidJson.status, 400);
  assert.equal((await invalidJson.json()).error.code, 'INVALID_JSON');
  console.log('PASS HTTP JSON sai nhận 400.');
} finally {
  await new Promise(resolve => server.close(resolve));
  await closePool();
}
