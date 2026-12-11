import assert from 'node:assert/strict'
import test from 'node:test'
import { packageApi, packagePayload } from './packages.js'

const validForm = {
  tutorId: 'ND002', languageId: 'NN01', name: ' Gói mới ', description: ' Luyện giao tiếp tiếng Anh. ',
  lessonCount: '5', price: '1500000', validDays: '30', status: 'DangMo',
}

test('GET maps filters to the API and omits empty fields', async () => {
  const api = packageApi(async (url) => {
    const request = new URL(url, 'http://localhost')
    assert.equal(request.pathname, '/api/packages')
    assert.deepEqual(Object.fromEntries(request.searchParams), {
      keyword: 'Tiếng Anh', minPrice: '0', status: 'DangMo', sort: 'GiaGiam',
    })
    return Response.json({ data: [{ MaGoi: 'GOI001' }] })
  })
  assert.deepEqual(await api.list({
    keyword: ' Tiếng Anh ', minPrice: '0', languageId: '', maxPrice: '', status: 'DangMo', sort: 'GiaGiam',
  }), [{ MaGoi: 'GOI001' }])
  await assert.rejects(api.list({ minPrice: '20', maxPrice: '10' }), /Giá từ/)
})

test('a rejected delete preserves the SQL error message verbatim', async () => {
  const message = 'Gói đã có 2 lượt mua. Vui lòng chuyển sang NgungBan.'
  const api = packageApi(async (url, init) => {
    assert.equal(url, '/api/packages/GOI001')
    assert.equal(init.method, 'DELETE')
    return Response.json({ error: { message } }, { status: 400 })
  })
  await assert.rejects(api.remove('GOI001'), { message })
})

test('create and update send typed fields and keep the package ID in the URL', async () => {
  const body = packagePayload(validForm)
  assert.deepEqual(body, {
    ...validForm, name: 'Gói mới', description: 'Luyện giao tiếp tiếng Anh.', lessonCount: 5, price: 1500000, validDays: 30,
  })
  const requests = []
  const api = packageApi(async (url, init) => {
    requests.push([url, init.method, JSON.parse(init.body)])
    return new Response(null, { status: 204 })
  })
  await api.save(body)
  await api.save(body, 'GOI009')
  assert.deepEqual(requests, [
    ['/api/packages', 'POST', body], ['/api/packages/GOI009', 'PUT', body],
  ])
  assert.throws(() => packagePayload({ ...validForm, lessonCount: '101' }), /1 đến 100/)
  assert.throws(() => packagePayload({ ...validForm, price: '0' }), /lớn hơn 0/)
  assert.throws(() => packagePayload({ ...validForm, validDays: '4' }), /ít nhất bằng số buổi/)
})

test('missing and whitespace-only descriptions show the required error', () => {
  for (const description of [null, '', '   ']) {
    assert.throws(() => packagePayload({ ...validForm, description }), { message: 'Vui lòng nhập mô tả gói' })
  }
})

test('description accepts 500 characters after trim', () => {
  const description = 'ả'.repeat(500)
  assert.equal(packagePayload({ ...validForm, description: ` ${description} ` }).description, description)
})

test('description rejects 501 characters', () => {
  const description = 'ả'.repeat(501)
  assert.throws(() => packagePayload({ ...validForm, description }), { message: 'Mô tả tối đa 500 ký tự.' })
})

test('an unexpected response is shown as an error instead of an empty list', async () => {
  const api = packageApi(async () => Response.json({ data: null }))
  await assert.rejects(api.list({}), /định dạng/)
  await assert.rejects(api.lookups(), /định dạng/)
})
