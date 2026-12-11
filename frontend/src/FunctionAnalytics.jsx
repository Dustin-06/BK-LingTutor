import { useEffect, useState } from 'react'
import { useAuth } from './context/AuthContext'
import { portalApi } from './lib/api'

function localDate(date) {
  const year = date.getFullYear()
  const month = String(date.getMonth() + 1).padStart(2, '0')
  const day = String(date.getDate()).padStart(2, '0')
  return `${year}-${month}-${day}`
}

function initialDates() {
  const to = new Date()
  const from = new Date(to)
  from.setDate(from.getDate() - 30)
  return { fromDate: localDate(from), toDate: localDate(to) }
}

async function getData(url, signal) {
  const response = await fetch(url, { signal, credentials: 'include' })
  let body

  try {
    body = await response.json()
  } catch {
    throw new Error('Phản hồi từ máy chủ không hợp lệ.')
  }

  if (!response.ok) {
    const message = body?.error?.message
    throw new Error(
      typeof message === 'string' && message
        ? message
        : `Yêu cầu thất bại (HTTP ${response.status}).`,
    )
  }

  return body?.data
}

function FunctionAnalytics({ mode = 'tutor' }) {
  const { user } = useAuth()
  const isAdmin = mode === 'admin'
  const [lookups, setLookups] = useState({
    tutors: [],
    roadmaps: [],
    loading: true,
    error: '',
  })
  const [incomeForm, setIncomeForm] = useState(() => ({
    tutorId: isAdmin ? '' : (user?.userId ?? ''),
    ...initialDates(),
  }))
  const [roadmapId, setRoadmapId] = useState('')
  const [income, setIncome] = useState({ loading: false, value: null, error: '' })
  const [progress, setProgress] = useState({ loading: false, value: '', error: '' })

  useEffect(() => {
    const controller = new AbortController()
    setLookups((prev) => ({ ...prev, loading: true, error: '' }))

    const roadmapsPromise = !isAdmin && user?.userId
      ? portalApi.roadmaps({ role: 'tutor' }, controller.signal)
      : Promise.resolve([])

    Promise.all([
      getData('/api/lookups', controller.signal),
      roadmapsPromise,
    ])
      .then(([lookupData, roadmapRows]) => {
        if (!Array.isArray(lookupData?.tutors)) {
          throw new Error('Danh mục gia sư trả về sai định dạng.')
        }
        const roadmaps = roadmapRows.map((item) => ({
          id: item.MaLoTrinh,
          name: item.TenLoTrinh,
          studentName: item.HoTenHocVien ?? '',
          tutorId: item.MaGiaSu ?? '',
        }))
        if (!controller.signal.aborted) {
          setLookups({
            tutors: lookupData.tutors,
            roadmaps,
            loading: false,
            error: '',
          })
        }
      })
      .catch((error) => {
        if (!controller.signal.aborted) {
          setLookups({ tutors: [], roadmaps: [], loading: false, error: error.message })
        }
      })

    return () => controller.abort()
  }, [isAdmin, user?.userId])

  async function submitIncome(event) {
    event.preventDefault()

    if (!incomeForm.tutorId || !incomeForm.fromDate || !incomeForm.toDate) {
      setIncome({ loading: false, value: null, error: 'Chọn gia sư và nhập đủ khoảng ngày.' })
      return
    }
    if (incomeForm.fromDate > incomeForm.toDate) {
      setIncome({ loading: false, value: null, error: 'Ngày bắt đầu không được sau ngày kết thúc.' })
      return
    }

    setIncome({ loading: true, value: null, error: '' })
    const params = new URLSearchParams(incomeForm)

    try {
      const data = await getData(`/api/analytics/tutor-net-income?${params}`)
      const value = Number(data?.netIncome)
      if (!Number.isFinite(value) || value < 0) {
        throw new Error('Không tính được thu nhập. Kiểm tra mã gia sư và khoảng ngày.')
      }
      setIncome({ loading: false, value, error: '' })
    } catch (error) {
      setIncome({ loading: false, value: null, error: error.message })
    }
  }

  async function submitProgress(event) {
    event.preventDefault()

    if (!roadmapId) {
      setProgress({ loading: false, value: '', error: 'Chọn lộ trình cần tra cứu.' })
      return
    }

    setProgress({ loading: true, value: '', error: '' })

    try {
      const params = new URLSearchParams({ roadmapId })
      const data = await getData(`/api/analytics/roadmap-progress?${params}`)
      if (typeof data?.progress !== 'string' || /^LOI\s*:/i.test(data.progress)) {
        throw new Error('Không tìm thấy lộ trình hoặc chưa tính được tiến độ.')
      }
      setProgress({ loading: false, value: data.progress, error: '' })
    } catch (error) {
      setProgress({ loading: false, value: '', error: error.message })
    }
  }

  const currency = new Intl.NumberFormat('vi-VN', {
    style: 'currency',
    currency: 'VND',
    maximumFractionDigits: 0,
  })

  const tutorIdFilter = isAdmin ? '' : (user?.userId ?? '')
  const visibleRoadmaps = isAdmin
    ? []
    : lookups.roadmaps.filter((item) => !item.tutorId || item.tutorId === tutorIdFilter)

  return (
    <section aria-labelledby="function-analytics-heading" className="space-y-5">
      <div>
        <h2 id="function-analytics-heading" className="text-xl font-semibold text-slate-950">
          {isAdmin ? 'Tra cứu thu nhập thực nhận theo gia sư' : 'Thu nhập thực nhận & tiến độ lộ trình'}
        </h2>
        <p className="mt-1 text-sm text-slate-600">
          {isAdmin
            ? 'Tính thu nhập thực nhận sau khấu trừ phí nền tảng và phạt hủy cho từng gia sư.'
            : 'Tính thu nhập thực nhận của bạn theo khoảng thời gian và đánh giá tiến độ từng lộ trình phụ trách.'}
        </p>
      </div>

      {lookups.error && <p role="alert" className="text-sm text-red-700">{lookups.error}</p>}

      <form onSubmit={submitIncome} className="grid gap-4 rounded-2xl border border-slate-200 bg-white p-5 sm:grid-cols-2 lg:grid-cols-5">
        <label className="field">
          Gia sư
          <select
            required
            value={incomeForm.tutorId}
            onChange={(event) => setIncomeForm({ ...incomeForm, tutorId: event.target.value })}
            disabled={!isAdmin || lookups.loading || Boolean(lookups.error)}
          >
            <option value="">Chọn gia sư</option>
            {lookups.tutors.map(({ id, name }) => <option key={id} value={id}>{name}</option>)}
          </select>
        </label>
        <label className="field">
          Từ ngày
          <input
            required
            type="date"
            value={incomeForm.fromDate}
            onChange={(event) => setIncomeForm({ ...incomeForm, fromDate: event.target.value })}
          />
        </label>
        <label className="field">
          Đến ngày
          <input
            required
            type="date"
            value={incomeForm.toDate}
            onChange={(event) => setIncomeForm({ ...incomeForm, toDate: event.target.value })}
          />
        </label>
        <div className="flex items-end">
          <button type="submit" className="button button-primary" disabled={income.loading || lookups.loading || Boolean(lookups.error)}>
            {income.loading ? 'Đang tính…' : 'Tính thu nhập'}
          </button>
        </div>
        <div aria-live="polite" className="flex items-center text-sm">
          {income.error && <p role="alert" className="text-red-700">{income.error}</p>}
          {income.value !== null && <p className="font-semibold text-teal-800">{currency.format(income.value)}</p>}
        </div>
      </form>

      {!isAdmin && (
        <form onSubmit={submitProgress} className="grid gap-4 rounded-2xl border border-slate-200 bg-white p-5 sm:grid-cols-[1fr_auto_1fr]">
          <label className="field">
            Lộ trình phụ trách
            <select
              required
              value={roadmapId}
              onChange={(event) => setRoadmapId(event.target.value)}
              disabled={lookups.loading || Boolean(lookups.error)}
            >
              <option value="">Chọn lộ trình</option>
              {visibleRoadmaps.map(({ id, name, studentName }) => (
                <option key={id} value={id}>
                  {studentName ? `${name} — ${studentName} (${id})` : `${name} (${id})`}
                </option>
              ))}
            </select>
          </label>
          <div className="flex items-end">
            <button type="submit" className="button button-primary" disabled={progress.loading || lookups.loading || Boolean(lookups.error)}>
              {progress.loading ? 'Đang tính…' : 'Xem tiến độ'}
            </button>
          </div>
          <div aria-live="polite" className="flex items-center text-sm">
            {progress.error && <p role="alert" className="text-red-700">{progress.error}</p>}
            {progress.value && <p className="font-semibold text-teal-800">{progress.value}</p>}
          </div>
        </form>
      )}
    </section>
  )
}

export default FunctionAnalytics
