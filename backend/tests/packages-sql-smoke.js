// Chạy trên DB test đã dựng đủ SQL và cài V04, bằng SQL login lingtutor_app.
import dotenv from 'dotenv';
import { fileURLToPath } from 'node:url';
import { once } from 'node:events';
import { writeFile } from 'node:fs/promises';
import assert from 'node:assert/strict';
import { createApp } from '../src/app.js';
import { getPool, closePool } from '../src/db.js';

dotenv.config({ path: fileURLToPath(new URL('../.env', import.meta.url)), quiet: true });
const evidencePath = new URL('../../.local/backend-packages-http-sql.json', import.meta.url);
const evidence = { status: 'Running', startedUtc: new Date().toISOString(), checks: [] };
await writeFile(evidencePath, JSON.stringify(evidence, null, 2));
let server;
let base;
let failure;
let nd002Cookie = '';
const runDate = new Date().toISOString().slice(0, 10).replaceAll('-', '');
const ids = [1, 2, 3].map((number) => `TEST_GOI_${runDate}_${String(number).padStart(2, '0')}`);
const createdIds = new Set();
const name = `Kiểm backend ${ids[0]}`;
const validBody = { id: ids[0], tutorId: 'ND002', languageId: 'NN01', name, description: 'Mô tả kiểm thử', lessonCount: 5, price: `${'0'.repeat(99)}2500000`, validDays: 10, status: 'DangMo' };

function passed(checkName) {
  evidence.checks.push(checkName);
  console.log(`PASS ${checkName}`);
}

async function request(path, status, { method = 'GET', body, cookie } = {}, code) {
  const headers = {};
  if (body !== undefined) headers['Content-Type'] = 'application/json';
  if (cookie) headers.Cookie = cookie;
  const response = await fetch(base + path, {
    method,
    headers,
    body: body === undefined ? undefined : JSON.stringify(body),
  });
  const result = await response.json();
  assert.equal(response.status, status, `${method} ${path}: ${JSON.stringify(result)}`);
  if (code) assert.equal(result.error?.code, code);
  return result;
}

async function loginAs(email) {
  const password = process.env.DEMO_LOGIN_PASSWORD;
  assert.ok(password, 'Cần đặt DEMO_LOGIN_PASSWORD để chạy kiểm thử SQL.');
  const response = await fetch(`${base}/api/auth/login`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ email, password }),
  });
  assert.equal(response.status, 200, `Đăng nhập ${email} thất bại.`);
  return response.headers.get('set-cookie').split(';')[0];
}

async function readOwnOffer() {
  const result = await request(`/api/packages?keyword=${encodeURIComponent(name)}`, 200);
  return result.data.find((row) => row.MaGoi === ids[0]);
}

try {
  const pool = await getPool();
  const identity = await pool.request().query(`SELECT DB_NAME() AS DatabaseName, ORIGINAL_LOGIN() AS LoginName, USER_NAME() AS UserName,
    IS_ROLEMEMBER('lingtutor_app_role') AS BackendRole, IS_ROLEMEMBER('db_owner') AS DbOwner,
    IS_ROLEMEMBER('db_datawriter') AS DataWriter, IS_ROLEMEMBER('db_datareader') AS DataReader;`);
  evidence.identity = identity.recordset[0];
  assert.equal(evidence.identity.LoginName, 'lingtutor_app');
  assert.equal(evidence.identity.UserName, 'lingtutor_app');
  assert.equal(evidence.identity.BackendRole, 1);
  for (const role of ['DbOwner', 'DataWriter', 'DataReader']) assert.equal(evidence.identity[role], 0);
  passed('SQL login thật lingtutor_app, đúng role và không có role đọc/ghi/quản trị toàn DB');

  server = createApp().listen(0, '127.0.0.1');
  await once(server, 'listening');
  base = `http://127.0.0.1:${server.address().port}`;
  assert.equal((await request('/api/health', 200)).data.database, 'connected');
  const lookups = (await request('/api/lookups', 200)).data;
  assert.ok(lookups.tutors.length >= 5 && lookups.languages.length >= 5 && lookups.roadmaps.length >= 5);
  passed('HTTP health và lookups đọc được bằng quyền V04');

  const demoAccounts = (await request('/api/auth/demo-accounts', 200)).data;
  const adminAccount = demoAccounts.find((a) => a.userId === 'ADMIN');
  const nd002Account = demoAccounts.find((a) => a.userId === 'ND002');
  const nd005Account = demoAccounts.find((a) => a.userId === 'ND005');
  const nd006Account = demoAccounts.find((a) => a.userId === 'ND006');
  assert.ok(adminAccount && nd002Account && nd005Account && nd006Account);
  const adminCookie = await loginAs(adminAccount.email);
  nd002Cookie = await loginAs(nd002Account.email);
  const nd005Cookie = await loginAs(nd005Account.email);
  const nd006Cookie = await loginAs(nd006Account.email);

  await request('/api/packages', 401, { method: 'POST', body: validBody }, 'UNAUTHENTICATED');
  await request('/api/packages', 403, { method: 'POST', body: validBody, cookie: nd006Cookie }, 'FORBIDDEN');

  const original = (await request('/api/packages?keyword=IELTS', 200)).data.find((row) => row.MaGoi === 'GOI001');
  assert.ok(original);
  passed('GET packages gọi thủ tục tìm gói trên SQL Server');

  const created = (await request('/api/packages', 201, { method: 'POST', body: validBody, cookie: nd002Cookie })).data;
  createdIds.add(ids[0]);
  assert.equal(created.MaGoi, ids[0]);
  assert.equal(created.TongHocPhi, 2500000);
  const before = await readOwnOffer();
  for (const body of [
    { ...validBody, id: `${ids[0]}X` }, { ...validBody, id: 'QA_é' },
    { ...validBody, id: { toString: null } }, { ...validBody, status: [] },
    { ...validBody, price: `${'0'.repeat(99)}1.001` }, { ...validBody, price: 1.001 },
    { ...validBody, description: '' }, { ...validBody, description: 'x'.repeat(501) },
  ]) {
    await request('/api/packages', 400, { method: 'POST', body, cookie: nd002Cookie }, 'INVALID_INPUT');
  }
  for (const badId of [`${ids[0]}X`, 'QA_é']) {
    await request(`/api/packages/${encodeURIComponent(badId)}`, 400, { method: 'PUT', body: validBody, cookie: nd002Cookie }, 'INVALID_INPUT');
    await request(`/api/packages/${encodeURIComponent(badId)}`, 400, { method: 'DELETE', cookie: nd002Cookie }, 'INVALID_INPUT');
  }
  await request(`/api/packages/${ids[0]}`, 400, { method: 'PUT', body: { ...validBody, price: `${'0'.repeat(99)}1.001` }, cookie: nd002Cookie }, 'INVALID_INPUT');
  assert.deepEqual(await readOwnOffer(), before);
  passed('POST/PUT/DELETE chặn F07/F08, sai kiểu và mô tả sai, đọc lại giữ nguyên gói');

  await request('/api/packages', 409, { method: 'POST', body: { ...validBody, id: ids[2] }, cookie: nd002Cookie }, 'BUSINESS_CONFLICT');
  await request('/api/packages', 409, { method: 'POST', body: { ...validBody, name: `${name} khác tên` }, cookie: nd002Cookie }, 'BUSINESS_CONFLICT');
  await request('/api/packages', 403, { method: 'POST', body: { ...validBody, id: ids[2], tutorId: 'ND999' }, cookie: nd002Cookie }, 'FORBIDDEN');
  await request('/api/packages', 400, { method: 'POST', body: { ...validBody, id: ids[2], tutorId: 'ND005', languageId: 'NN01' }, cookie: nd005Cookie }, 'SQL_BUSINESS_ERROR');
  passed('SQL thật trả đúng lỗi trùng tên/mã, chặn mạo danh gia sư và sai cặp gia sư-ngôn ngữ');

  await request('/api/packages', 201, { method: 'POST', body: { ...validBody, id: ids[1], name: `${name} thứ hai`, price: '3000000' }, cookie: nd002Cookie });
  createdIds.add(ids[1]);
  const sorted = (await request(`/api/packages?keyword=${encodeURIComponent(name)}&languageId=NN01&minPrice=2500000&maxPrice=3000000&sort=GiaGiam`, 200)).data;
  assert.deepEqual(sorted.map((row) => row.MaGoi), [ids[1], ids[0]]);
  await request('/api/packages?keyword=a&keyword=b', 400, {}, 'INVALID_INPUT');
  passed('GET lọc và sắp xếp đúng trên hai gói thật, từ chối keyword lặp');

  await request(`/api/packages/${ids[0]}`, 200, { method: 'PUT', body: { ...validBody, price: '2700000', description: 'x'.repeat(500), status: 'NgungBan' }, cookie: nd002Cookie });
  const updated = await readOwnOffer();
  assert.equal(updated.TongHocPhi, 2700000);
  assert.equal(updated.MoTa.length, 500);
  assert.equal(updated.TrangThaiMoBan, 'NgungBan');
  const soldBody = { ...validBody, name: original.TenGoi, description: original.MoTa, price: String(original.TongHocPhi), lessonCount: original.SoBuoi, validDays: original.SoNgaySuDung, tutorId: 'ND002' };
  await request('/api/packages/GOI001', 409, { method: 'PUT', body: { ...soldBody, languageId: 'NN02' }, cookie: nd002Cookie }, 'BUSINESS_CONFLICT');
  await request('/api/packages/GOI001', 409, { method: 'DELETE', cookie: nd002Cookie }, 'BUSINESS_CONFLICT');
  const rereadOriginal = (await request('/api/packages?keyword=IELTS', 200)).data.find((row) => row.MaGoi === 'GOI001');
  assert.deepEqual(rereadOriginal, original);
  passed('PUT hợp lệ lưu đúng, đổi ngôn ngữ/xóa gói đã bán bị chặn và giữ dữ liệu');

  const adminCreated = (await request('/api/packages', 201, { method: 'POST', body: { ...validBody, id: ids[2], name: `${name} admin tạo` }, cookie: adminCookie })).data;
  createdIds.add(ids[2]);
  assert.equal(adminCreated.MaGoi, ids[2]);
  await request(`/api/packages/${ids[2]}`, 409, { method: 'PUT', body: { ...validBody, name: `${name} thứ hai` }, cookie: adminCookie }, 'BUSINESS_CONFLICT');
  await request(`/api/packages/${ids[2]}`, 200, { method: 'PUT', body: { ...validBody, name: `${name} admin sửa`, price: '2800000' }, cookie: adminCookie });
  await request(`/api/packages/${ids[2]}`, 200, { method: 'DELETE', cookie: adminCookie });
  await request('/api/packages/GOI001', 409, { method: 'DELETE', cookie: adminCookie }, 'BUSINESS_CONFLICT');
  passed('Admin quản lý được gói bất kỳ và vẫn chịu ràng buộc SQL 409/gói đã bán');

  await request(`/api/packages/${ids[0]}`, 200, { method: 'DELETE', cookie: nd002Cookie });
  createdIds.delete(ids[0]);
  assert.equal(await readOwnOffer(), undefined);
  await request(`/api/packages/${ids[0]}`, 404, { method: 'DELETE', cookie: nd002Cookie }, 'PACKAGE_NOT_FOUND');
  passed('DELETE gói chưa bán thành công, xóa lại trả404');

  await request('/api/analytics/tutor-revenue?fromDate=2026-11-10&toDate=2026-11-10', 403, { cookie: nd002Cookie }, 'FORBIDDEN');
  await request('/api/analytics/tutor-net-income?tutorId=ND003&fromDate=2026-11-10&toDate=2026-11-10', 403, { cookie: nd002Cookie }, 'FORBIDDEN');
  await request('/api/analytics/roadmap-progress?roadmapId=LT004', 403, { cookie: nd002Cookie }, 'FORBIDDEN');
  await request('/api/analytics/roadmap-progress?roadmapId=LT009', 403, { cookie: adminCookie }, 'FORBIDDEN');

  const revenue = (await request('/api/analytics/tutor-revenue?fromDate=2026-11-10&toDate=2026-11-10', 200, { cookie: adminCookie })).data;
  assert.equal(revenue.find((row) => row.MaGiaSu === 'ND002')?.TongDoanhThu, 3200000);
  assert.equal((await request('/api/analytics/tutor-net-income?tutorId=ND002&fromDate=2026-11-10&toDate=2026-11-10', 200, { cookie: adminCookie })).data.netIncome, 2720000);
  assert.equal((await request('/api/analytics/tutor-net-income?tutorId=ND002&fromDate=2026-11-10&toDate=2026-11-10', 200, { cookie: nd002Cookie })).data.netIncome, 2720000);
  assert.equal((await request('/api/analytics/roadmap-progress?roadmapId=LT009', 200, { cookie: nd002Cookie })).data.progress, 'Hoàn thành - 100.00%');
  passed('Ba API analytics phân quyền đúng Admin/Gia sư và khớp 3.200.000, 2.720.000, 100%');
} catch (error) {
  failure = error;
} finally {
  const cleanupErrors = [];
  if (base && nd002Cookie) {
    for (const id of createdIds) {
      try {
        const response = await fetch(`${base}/api/packages/${id}`, { method: 'DELETE', headers: { Cookie: nd002Cookie } });
        assert.ok([200, 404].includes(response.status), `Không dọn được fixture ${id}, HTTP ${response.status}`);
      } catch (error) { cleanupErrors.push(error.message); }
    }
  }
  if (server) {
    try { await new Promise((resolve, reject) => server.close((error) => (error ? reject(error) : resolve()))); }
    catch (error) { cleanupErrors.push(error.message); }
  }
  try { await closePool(); }
  catch (error) { cleanupErrors.push(error.message); }
  evidence.status = failure || cleanupErrors.length ? 'Failed' : 'Passed';
  evidence.completedUtc = new Date().toISOString();
  evidence.cleanupErrors = cleanupErrors;
  if (failure) evidence.error = failure.message;
  await writeFile(evidencePath, JSON.stringify(evidence, null, 2));
  if (!failure && cleanupErrors.length) failure = new Error(cleanupErrors.join('\n'));
}
if (failure) throw failure;
console.log(`Đạt ${evidence.checks.length} nhóm HTTP/SQL, đã dọn các gói kiểm thử.`);
