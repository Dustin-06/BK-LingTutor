import { useEffect, useRef, useState } from 'react'
import { Link } from 'react-router-dom'
import { useAuth } from '../context/AuthContext'
import { portalApi } from '../lib/api'
import {
  formatDate,
  formatDateTime,
  createPaymentDraftId,
  formatVnd,
  PAYMENT_METHOD_LABELS,
  PAYMENT_STATUS_META,
  TX_STATUS_META,
} from '../lib/format'

function PaymentConfirmDialog({ pkg, onClose, onSuccess }) {
  const dialogRef = useRef(null)
  const [form, setForm] = useState(() => {
    const transactionId = createPaymentDraftId()
    return {
      transactionId,
      method: 'VNPay',
      amount: String(pkg.GiaDaChot),
      externalRef: `PAY-${transactionId}`,
    }
  })
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState('')

  useEffect(() => {
    const modal = dialogRef.current
    modal.showModal()
    return () => modal.close()
  }, [])

  async function submit(event) {
    event.preventDefault()
    if (busy) return
    setBusy(true)
    setError('')
    try {
      await portalApi.confirmPayment({
        transactionId: form.transactionId.trim(),
        purchasedPackageId: pkg.MaGoiDaMua,
        method: form.method,
        amount: form.amount.trim(),
        externalRef: form.externalRef.trim() || null,
      })
      onSuccess(`Đã xác nhận thanh toán gói ${pkg.MaGoiDaMua}.`)
    } catch (failure) {
      setError(failure.message)
    } finally {
      setBusy(false)
    }
  }

  return (
    <dialog
      ref={dialogRef}
      aria-labelledby="payment-dialog-title"
      onCancel={(event) => {
        event.preventDefault()
        if (!busy) onClose()
      }}
      className="m-auto w-[calc(100%-2rem)] max-w-lg rounded-2xl border border-slate-200 bg-white p-0 shadow-xl"
    >
      <form onSubmit={submit}>
        <div className="space-y-4 p-6">
          <div>
            <h2 id="payment-dialog-title" className="text-xl font-semibold text-slate-950">
              Xác nhận thanh toán mô phỏng — {pkg.MaGoiDaMua}
            </h2>
            <p className="mt-1 text-sm text-slate-600">
              {pkg.TenGoiDaChot} / Gia sư: {pkg.HoTenGiaSu}
            </p>
            <p className="mt-1 text-xs text-slate-500">
              Thanh toán mô phỏng: thời điểm thanh toán và hạn sử dụng được ghi nhận theo giờ máy chủ.
            </p>
          </div>

          <div className="grid gap-4 sm:grid-cols-2">
            <label className="field">
              <span>Mã giao dịch mới</span>
              <input
                required
                maxLength={20}
                value={form.transactionId}
                onChange={(e) => setForm({ ...form, transactionId: e.target.value })}
                disabled={busy}
              />
            </label>
            <label className="field">
              <span>Phương thức thanh toán</span>
              <select
                value={form.method}
                onChange={(e) => setForm({ ...form, method: e.target.value })}
                disabled={busy}
              >
                {Object.entries(PAYMENT_METHOD_LABELS).map(([key, label]) => (
                  <option key={key} value={key}>
                    {label}
                  </option>
                ))}
              </select>
            </label>
            <label className="field">
              <span>Số tiền thanh toán (đ)</span>
              <input
                required
                maxLength={12}
                inputMode="numeric"
                pattern="[0-9]+"
                value={form.amount}
                onChange={(e) => setForm({ ...form, amount: e.target.value })}
                disabled={busy}
              />
              <p className="text-xs text-slate-500">Giá chốt của gói: {formatVnd(pkg.GiaDaChot)}</p>
            </label>
            <label className="field">
              <span>Mã tham chiếu đối tác</span>
              <input
                maxLength={50}
                pattern="[!-~]+"
                value={form.externalRef}
                onChange={(e) => setForm({ ...form, externalRef: e.target.value })}
                disabled={busy}
              />
            </label>
          </div>

          {error && <div className="notice-error">{error}</div>}
        </div>

        <div className="flex justify-end gap-2 border-t border-slate-200 bg-slate-50 px-6 py-4">
          <button type="button" onClick={onClose} disabled={busy} className="button button-secondary">
            Hủy
          </button>
          <button type="submit" disabled={busy} className="button button-primary">
            {busy ? 'Đang xử lý…' : 'Xác nhận thanh toán'}
          </button>
        </div>
      </form>
    </dialog>
  )
}

export default function StudentPackagesPage() {
  const { user } = useAuth()
  const [state, setState] = useState({ loading: true, rows: [], error: '' })
  const [refresh, setRefresh] = useState(0)
  const [selectedPkg, setSelectedPkg] = useState(null)
  const [notice, setNotice] = useState('')

  useEffect(() => {
    if (!user?.userId) return
    const controller = new AbortController()
    setState((prev) => ({ ...prev, loading: true, error: '' }))
    portalApi
      .studentPackages(controller.signal)
      .then((rows) => {
        if (!controller.signal.aborted) {
          setState({ loading: false, rows, error: '' })
        }
      })
      .catch((failure) => {
        if (!controller.signal.aborted) setState({ loading: false, rows: [], error: failure.message })
      })
    return () => controller.abort()
  }, [user?.userId, refresh])

  return (
    <div className="space-y-6">
      <div className="flex flex-wrap items-end justify-between gap-4">
        <div>
          <h1 className="page-heading">Gói học đã mua & Thanh toán</h1>
          <p className="mt-1 text-sm text-slate-600">
            Theo dõi số buổi đã tiêu hao, đang giữ chỗ, số buổi có thể đặt thêm và xác nhận thanh toán cho gói chờ.
          </p>
        </div>
        <Link to="/tutors" className="button button-secondary">
          Tìm thêm gia sư
        </Link>
      </div>

      {notice && (
        <div role="status" className="rounded-xl border border-emerald-200 bg-emerald-50 px-4 py-3 text-sm font-medium text-emerald-900">
          {notice}
        </div>
      )}

      {state.loading && <div className="card p-6 text-sm text-slate-600">Đang tải danh sách gói đã mua…</div>}

      {state.error && (
        <div className="flex flex-wrap items-center gap-3">
          <div className="notice-error flex-1">{state.error}</div>
          <button type="button" onClick={() => setRefresh((v) => v + 1)} className="button button-secondary">
            Tải lại
          </button>
        </div>
      )}

      {!state.loading && !state.error && state.rows.length === 0 && (
        <div className="card p-8 text-center text-sm text-slate-600">
          Tài khoản {user?.userId} hiện chưa có gói học nào.
        </div>
      )}

      <div className="space-y-4">
        {state.rows.map((pkg) => {
          const statusMeta = PAYMENT_STATUS_META[pkg.TrangThaiThanhToan] ?? PAYMENT_STATUS_META.ChoThanhToan
          const isPending = pkg.TrangThaiThanhToan === 'ChoThanhToan'

          return (
            <article key={pkg.MaGoiDaMua} className="card p-5">
              <div className="flex flex-wrap items-start justify-between gap-4">
                <div>
                  <div className="flex flex-wrap items-center gap-2">
                    <span className="rounded bg-slate-100 px-2 py-0.5 text-xs font-mono text-slate-700">
                      {pkg.MaGoiDaMua}
                    </span>
                    <span className={`rounded-md px-2.5 py-0.5 text-xs font-semibold ring-1 ${statusMeta.badge}`}>
                      {statusMeta.label}
                    </span>
                    {pkg.DaHetHan && (
                      <span className="rounded-md bg-rose-50 px-2.5 py-0.5 text-xs font-semibold text-rose-700 ring-1 ring-rose-200">
                        Đã hết hạn
                      </span>
                    )}
                    <span className="text-xs font-medium text-blue-700">{pkg.TenNgonNgu}</span>
                  </div>
                  <h2 className="mt-2 text-lg font-semibold text-slate-950">{pkg.TenGoiDaChot}</h2>
                  <p className="mt-1 text-sm text-slate-600">
                    Gia sư:{' '}
                    <Link to={`/tutors/${pkg.MaGiaSu}`} className="font-medium text-blue-700 hover:underline">
                      {pkg.HoTenGiaSu}
                    </Link>
                    {', '}Ngày mua: {formatDateTime(pkg.ThoiDiemMua)}
                  </p>
                </div>

                <div className="text-right">
                  <p className="text-xl font-bold text-slate-950">{formatVnd(pkg.GiaDaChot)}</p>
                  <p className="mt-0.5 text-xs text-slate-700">
                    Có thể đặt thêm: <strong className="text-slate-950">{pkg.CoTheDatThem}</strong> buổi
                  </p>
                  <p className="mt-0.5 text-xs text-slate-600">
                    Chưa tiêu hao: {pkg.SoBuoiChuaTieuHao}/{pkg.SoBuoiDaMua} / Đã tiêu hao: {pkg.SoBuoiDaTieuHao} / Đang giữ: {pkg.SoBuoiDangGiuCho}
                  </p>
                  <p className="mt-0.5 text-xs text-slate-500">
                    Hết hạn: {pkg.ThoiDiemHetHanHienHanh ? formatDate(pkg.ThoiDiemHetHanHienHanh) : 'Chưa kích hoạt'}
                  </p>
                </div>
              </div>

              {isPending && (
                <div className="mt-4 flex flex-wrap items-center justify-between gap-3 rounded-xl border border-amber-200 bg-amber-50/70 px-4 py-3">
                  <p className="text-xs text-amber-900">
                    Gói đang chờ thanh toán (mô phỏng). Xác nhận giao dịch sẽ đối soát số tiền và kích hoạt thời hạn sử dụng.
                  </p>
                  <button
                    type="button"
                    onClick={() => {
                      setNotice('')
                      setSelectedPkg(pkg)
                    }}
                    className="button button-primary shrink-0 px-3.5 py-1.5 text-xs"
                  >
                    Xác nhận thanh toán
                  </button>
                </div>
              )}

              {pkg.GiaoDich?.length > 0 && (
                <div className="mt-4 border-t border-slate-100 pt-3">
                  <p className="mb-2 text-xs font-semibold uppercase tracking-wider text-slate-500">Lịch sử giao dịch</p>
                  <div className="space-y-2">
                    {pkg.GiaoDich.map((tx) => {
                      const txMeta = TX_STATUS_META[tx.TrangThaiGiaoDich] ?? {
                        label: tx.TrangThaiGiaoDich,
                        badge: 'bg-slate-100 text-slate-700 ring-slate-200',
                      }
                      return (
                        <div
                          key={tx.MaGiaoDich}
                          className="flex flex-wrap items-center justify-between gap-2 rounded-xl bg-slate-50 px-3 py-2 text-xs"
                        >
                          <div className="flex flex-wrap items-center gap-2">
                            <span className="font-mono font-semibold text-slate-800">{tx.MaGiaoDich}</span>
                            <span className={`rounded px-2 py-0.5 font-medium ring-1 ${txMeta.badge}`}>
                              {txMeta.label}
                            </span>
                            <span className="text-slate-600">
                              {PAYMENT_METHOD_LABELS[tx.PhuongThucThanhToan] ?? tx.PhuongThucThanhToan}
                            </span>
                            {tx.MaThamChieuBenThanhToan && (
                              <span className="text-slate-400">Ref: {tx.MaThamChieuBenThanhToan}</span>
                            )}
                          </div>
                          <div className="text-right text-slate-700">
                            <strong>{formatVnd(tx.SoTien)}</strong> / {formatDateTime(tx.ThoiDiemCoKetQua || tx.ThoiDiemTao)}
                          </div>
                        </div>
                      )
                    })}
                  </div>
                </div>
              )}
            </article>
          )
        })}
      </div>

      {selectedPkg && (
        <PaymentConfirmDialog
          pkg={selectedPkg}
          onClose={() => setSelectedPkg(null)}
          onSuccess={(msg) => {
            setSelectedPkg(null)
            setNotice(msg)
            setRefresh((v) => v + 1)
          }}
        />
      )}
    </div>
  )
}
