
import { useEffect, useState } from 'react'
import {
  analyticsApi,
  createInitialAnalyticsFilters,
} from './analytics.js'
import { useAuth } from './context/AuthContext'
import FunctionAnalytics from './FunctionAnalytics.jsx'

const api = analyticsApi()

const currency = new Intl.NumberFormat('vi-VN', {
  style: 'currency',
  currency: 'VND',
  maximumFractionDigits: 0,
})

const numberFormat = new Intl.NumberFormat('vi-VN')

function Field({ label, children, className = '' }) {
  return (
    <div className={`field ${className}`}>
      <label>{label}</label>
      {children}
    </div>
  )
}

function ErrorMessage({ children }) {
  return children && (
    <p role="alert" className="notice-error">
      {children}
    </p>
  )
}

function SummaryCard({ label, value, description }) {
  return (
    <section className="rounded-2xl border border-slate-200 bg-white p-5">
      <p className="text-sm font-medium text-slate-500">{label}</p>
      <p className="mt-2 text-2xl font-bold tracking-tight text-slate-950">
        {value}
      </p>
      <p className="mt-1 text-xs text-slate-500">{description}</p>
    </section>
  )
}

function RevenueFilters({ filters, languages, onSearch, onReset, loading }) {
  const [draft, setDraft] = useState(filters)

  useEffect(() => {
    setDraft(filters)
  }, [filters])

  const bind = (key) => ({
    value: draft[key],
    onChange: (event) =>
      setDraft({ ...draft, [key]: event.target.value }),
  })

  function submit(event) {
    event.preventDefault()
    onSearch({ ...draft })
  }

  function reset() {
    const initial = createInitialAnalyticsFilters()
    setDraft(initial)
    onReset(initial)
  }

  return (
    <form
      className="grid gap-4 rounded-2xl border border-slate-200 bg-white p-5 sm:grid-cols-2 lg:grid-cols-5"
      onSubmit={submit}
    >
      <Field label="Từ ngày">
        <input
          {...bind('fromDate')}
          type="date"
          required
        />
      </Field>

      <Field label="Đến ngày">
        <input
          {...bind('toDate')}
          type="date"
          required
        />
      </Field>

      <Field label="Ngôn ngữ">
        <select {...bind('languageId')}>
          <option value="">Tất cả ngôn ngữ</option>
          {languages.map(({ id, name }) => (
            <option key={id} value={id}>
              {name}
            </option>
          ))}
        </select>
      </Field>

      <Field label="Doanh thu tối thiểu">
        <input
          {...bind('minRevenue')}
          type="number"
          min="0"
          step="1"
          placeholder="Không giới hạn"
        />
      </Field>

      <Field label="Số gói tối thiểu">
        <input
          {...bind('minPackages')}
          type="number"
          min="0"
          step="1"
          placeholder="Không giới hạn"
        />
      </Field>

      <div className="col-span-full flex items-center justify-end gap-2">
        <button
          type="button"
          className="button button-secondary"
          onClick={reset}
          disabled={loading}
        >
          Đặt lại
        </button>

        <button
          type="submit"
          className="button button-primary"
          disabled={loading}
        >
          {loading ? 'Đang tải…' : 'Thống kê'}
        </button>
      </div>
    </form>
  )
}

function RevenueTable({ rows }) {
  return (
    <div className="overflow-x-auto">
      <table
        aria-label="Thống kê doanh thu gia sư"
        className="w-full min-w-[850px] text-left text-sm"
      >
        <thead className="border-b border-slate-200 bg-slate-50 text-xs font-semibold text-slate-700">
          <tr>
            {[
              'STT',
              'Mã gia sư',
              'Họ và tên',
              'Số gói đã bán',
              'Tổng doanh thu',
              'Doanh thu trung bình',
              'Tổng số buổi',
            ].map((heading) => (
              <th
                scope="col"
                key={heading}
                className="px-4 py-3"
              >
                {heading}
              </th>
            ))}
          </tr>
        </thead>

        <tbody className="divide-y divide-slate-100">
          {rows.map((item, index) => (
            <tr
              key={item.MaGiaSu}
              className="hover:bg-slate-50"
            >
              <td className="px-4 py-4">{index + 1}</td>

              <td className="px-4 py-4 font-medium text-slate-700">
                {item.MaGiaSu}
              </td>

              <th
                scope="row"
                className="px-4 py-4 font-semibold text-slate-950"
              >
                {item.HoTenGiaSu}
              </th>

              <td className="px-4 py-4 tabular-nums">
                {numberFormat.format(Number(item.SoGoiDaMua) || 0)}
              </td>

              <td className="whitespace-nowrap px-4 py-4 font-semibold text-teal-800 tabular-nums">
                {currency.format(Number(item.TongDoanhThu) || 0)}
              </td>

              <td className="whitespace-nowrap px-4 py-4 tabular-nums">
                {currency.format(Number(item.DoanhThuTrungBinh) || 0)}
              </td>

              <td className="px-4 py-4 tabular-nums">
                {numberFormat.format(Number(item.TongSoBuoiDaMua) || 0)}
              </td>
            </tr>
          ))}
        </tbody>
      </table>
    </div>
  )
}

export default function AnalyticsPage() {
  const { user } = useAuth()
  const isAdmin = Boolean(user?.isAdmin)
  const [filters, setFilters] = useState(createInitialAnalyticsFilters)

  const [report, setReport] = useState({
    loading: isAdmin,
    rows: [],
    error: '',
  })

  const [lookups, setLookups] = useState({
    languages: [],
    loading: isAdmin,
    error: '',
  })

  const [refresh, setRefresh] = useState(0)
  const [lookupRetry, setLookupRetry] = useState(0)

  useEffect(() => {
    if (!isAdmin) return
    const controller = new AbortController()

    setLookups({
      languages: [],
      loading: true,
      error: '',
    })

    api.lookups(controller.signal).then(
      (languages) => {
        if (!controller.signal.aborted) {
          setLookups({
            languages,
            loading: false,
            error: '',
          })
        }
      },
      (error) => {
        if (!controller.signal.aborted) {
          setLookups({
            languages: [],
            loading: false,
            error: error.message,
          })
        }
      },
    )

    return () => controller.abort()
  }, [isAdmin, lookupRetry])

  useEffect(() => {
    if (!isAdmin) return
    const controller = new AbortController()

    setReport({
      loading: true,
      rows: [],
      error: '',
    })

    api.tutorRevenue(filters, controller.signal).then(
      (rows) => {
        if (!controller.signal.aborted) {
          setReport({
            loading: false,
            rows,
            error: '',
          })
        }
      },
      (error) => {
        if (!controller.signal.aborted) {
          setReport({
            loading: false,
            rows: [],
            error: error.message,
          })
        }
      },
    )

    return () => controller.abort()
  }, [isAdmin, filters, refresh])

  if (!isAdmin) {
    return (
      <div className="space-y-6">
        <div>
          <h1 className="page-heading">Thu nhập & Tiến độ của tôi</h1>
          <p className="mt-2 text-sm text-slate-600">
            Tính thu nhập thực nhận của bạn theo kỳ và theo dõi tiến độ các lộ trình bạn phụ trách.
          </p>
        </div>
        <FunctionAnalytics mode="tutor" />
      </div>
    )
  }

  const totalRevenue = report.rows.reduce(
    (sum, item) => sum + (Number(item.TongDoanhThu) || 0),
    0,
  )

  const totalPackages = report.rows.reduce(
    (sum, item) => sum + (Number(item.SoGoiDaMua) || 0),
    0,
  )

  const totalLessons = report.rows.reduce(
    (sum, item) => sum + (Number(item.TongSoBuoiDaMua) || 0),
    0,
  )

  return (
    <div className="space-y-6">
      <div>
        <h1 className="page-heading">
          Thống kê doanh thu gia sư
        </h1>

        <p className="mt-2 text-sm text-slate-600">
          Theo dõi doanh thu, số gói đã bán và số buổi học theo từng gia sư.
        </p>
      </div>

      <section className="space-y-3">
        <h2 className="font-semibold text-slate-900">
          Bộ lọc thống kê
        </h2>

        <RevenueFilters
          filters={filters}
          languages={lookups.languages}
          loading={report.loading}
          onSearch={setFilters}
          onReset={setFilters}
        />

        {lookups.error && (
          <div className="flex flex-wrap items-center gap-3">
            <ErrorMessage>
              Không tải được danh mục ngôn ngữ. {lookups.error}
            </ErrorMessage>

            <button
              type="button"
              className="button button-secondary"
              onClick={() => setLookupRetry((value) => value + 1)}
            >
              Tải lại danh mục
            </button>
          </div>
        )}
      </section>

      <section className="space-y-3">
        <h2 className="font-semibold text-slate-900">
          Tổng quan doanh thu
        </h2>

        <div className="grid gap-4 sm:grid-cols-2 lg:grid-cols-4">
          <SummaryCard
            label="Số gia sư"
            value={numberFormat.format(report.rows.length)}
            description="Gia sư thỏa mãn điều kiện lọc"
          />

          <SummaryCard
            label="Tổng doanh thu"
            value={currency.format(totalRevenue)}
            description="Tổng doanh thu của các gia sư"
          />

          <SummaryCard
            label="Tổng số gói"
            value={numberFormat.format(totalPackages)}
            description="Số gói đã mua thành công"
          />

          <SummaryCard
            label="Tổng số buổi"
            value={numberFormat.format(totalLessons)}
            description="Số buổi đã mua"
          />
        </div>
      </section>

      <section
        aria-labelledby="revenue-table-heading"
        aria-busy={report.loading}
        className="overflow-hidden rounded-2xl border border-slate-200 bg-white"
      >
        <div className="flex flex-wrap items-center justify-between gap-2 border-b border-slate-200 px-5 py-4">
          <div>
            <h2
              id="revenue-table-heading"
              className="font-semibold text-slate-950"
            >
              Chi tiết doanh thu theo gia sư
            </h2>

            <p className="mt-1 text-xs text-slate-500">
              Kết quả được sắp xếp theo tổng doanh thu giảm dần.
            </p>
          </div>

          {!report.loading && !report.error && (
            <span className="text-sm text-slate-600">
              {report.rows.length} gia sư
            </span>
          )}
        </div>

        {report.loading && (
          <p role="status" className="p-5 text-slate-600">
            Đang tải dữ liệu thống kê…
          </p>
        )}

        {report.error && (
          <div className="flex flex-wrap items-center gap-3 p-5">
            <ErrorMessage>{report.error}</ErrorMessage>

            <button
              type="button"
              className="button button-secondary"
              onClick={() => setRefresh((value) => value + 1)}
            >
              Thử lại
            </button>
          </div>
        )}

        {!report.loading && !report.error && (
          report.rows.length > 0 ? (
            <RevenueTable rows={report.rows} />
          ) : (
            <p className="p-7 text-center text-slate-600">
              Không tìm thấy gia sư phù hợp với điều kiện thống kê.
            </p>
          )
        )}
      </section>

      <FunctionAnalytics mode="admin" />
    </div>
  )
}
