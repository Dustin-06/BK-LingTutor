import assert from 'node:assert/strict'
import test from 'node:test'
import { createPaymentDraftId, formatCalendarDate } from './format.js'

test('SQL calendar dates keep their day in any browser time zone', () => {
  assert.equal(formatCalendarDate('2026-11-20'), '20/11/2026')
  assert.equal(formatCalendarDate('2026-11-20T00:00:00.000Z'), '20/11/2026')
  assert.equal(formatCalendarDate(null), '—')
})

test('payment draft IDs fit the SQL identifier width', () => {
  const ids = Array.from({ length: 50 }, createPaymentDraftId)
  assert.ok(ids.every((id) => /^GD[0-9A-F]{18}$/.test(id)))
  assert.equal(new Set(ids).size, ids.length)
})
