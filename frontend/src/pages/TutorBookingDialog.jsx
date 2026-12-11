import { useState } from 'react'
import { Link, useNavigate } from 'react-router-dom'
import PortalDialog from '../components/PortalDialog'
import { portalApi } from '../lib/api'
import { createDraftId, formatDateTime, formatVnd } from '../lib/format'

export default function TutorBookingDialog({ action, tutor, availableSlots, purchasedPackages, onClose }) {
  const navigate = useNavigate()
  const isPurchase = action.kind === 'purchase'
  const isTrial = action.kind === 'trial'
  const availablePackages = purchasedPackages.filter((pkg) =>
    pkg.TrangThaiThanhToan === 'DaThanhToan' && !pkg.DaHetHan && pkg.CoTheDatThem > 0,
  )
  const [pkgId, setPkgId] = useState(availablePackages[0]?.MaGoiDaMua ?? '')
  const [slotId, setSlotId] = useState(availableSlots[0]?.MaKhungGio ?? '')
  const [requestId] = useState(() => createDraftId(isPurchase ? 'GM' : 'BH'))
  const [state, setState] = useState({ busy: false, error: '', result: null })
  const pkg = action.pkg
  const canSubmit = isPurchase || (slotId && (isTrial || pkgId))
  const selectedSlot = availableSlots.find((slot) => slot.MaKhungGio === slotId)

  async function submit(event) {
    event.preventDefault()
    if (!canSubmit || state.busy) return
    setState({ busy: true, error: '', result: null })
    try {
      if (isPurchase) {
        await portalApi.buyPackage(pkg.MaGoi, requestId)
        navigate('/student/packages')
        return
      }
      const reply = await portalApi.bookLesson({
        tutorId: tutor.MaNguoiDung,
        slotId,
        requestId,
        purchasedPackageId: isTrial ? null : pkgId,
      })
      setState({ busy: false, error: '', result: reply })
    } catch (error) {
      setState({ busy: false, error: error.message, result: null })
    }
  }

  if (state.result) {
    return (
      <PortalDialog title={isTrial ? 'Đã đặt buổi học thử' : 'Đã đặt buổi chính thức'} onClose={onClose}>
        <p className="mb-4 text-sm text-slate-600">
          {tutor.HoTenGiaSu}, {formatDateTime(selectedSlot?.ThoiDiemBatDau)}. Buổi học đã hiển thị trong lịch.
        </p>
        <div className="flex flex-wrap gap-2">
          <Link className="button button-primary" to={`/schedule#${encodeURIComponent(state.result.MaBuoiHoc)}`}>Mở lịch học</Link>
          <button className="button button-secondary" type="button" onClick={onClose}>Về hồ sơ</button>
        </div>
      </PortalDialog>
    )
  }

  return (
    <PortalDialog
      title={isPurchase ? 'Xác nhận mua gói' : isTrial ? 'Đặt buổi học thử' : 'Đặt buổi chính thức'}
      subtitle={tutor.HoTenGiaSu}
      busy={state.busy}
      onClose={onClose}
      wide
    >
      <form onSubmit={submit} className="space-y-5">
        <div className="grid gap-4 md:grid-cols-[minmax(0,1fr)_17rem]">
          <div className="space-y-4">
            {isPurchase ? (
              <section className="card p-4">
                <h3 className="font-semibold">{pkg.TenGoi}</h3>
                <p className="mt-2 text-sm text-slate-600">{pkg.MoTa}</p>
                <p className="mt-2 text-sm text-slate-600">{pkg.SoBuoi} buổi, 50 phút mỗi buổi, hạn dùng {pkg.SoNgaySuDung} ngày</p>
              </section>
            ) : (
              <>
                {!isTrial && (
                  <label className="field">
                    <span>Gói đã mua</span>
                    <select value={pkgId} onChange={(e) => setPkgId(e.target.value)} disabled={state.busy} required>
                      <option value="">Chọn gói đủ điều kiện</option>
                      {availablePackages.map((item) => (
                        <option key={item.MaGoiDaMua} value={item.MaGoiDaMua}>
                          {item.TenGoiDaChot} / còn {item.CoTheDatThem} buổi
                        </option>
                      ))}
                    </select>
                  </label>
                )}
                <label className="field">
                  <span>Giờ bắt đầu (50 phút mỗi buổi)</span>
                  <select value={slotId} onChange={(e) => setSlotId(e.target.value)} disabled={state.busy} required>
                    <option value="">Chọn khung giờ</option>
                    {availableSlots.map((slot) => (
                      <option key={slot.MaKhungGio} value={slot.MaKhungGio}>{formatDateTime(slot.ThoiDiemBatDau)}</option>
                    ))}
                  </select>
                </label>
              </>
            )}
          </div>
          <aside className="rounded-lg bg-slate-50 p-4">
            <h3 className="font-semibold">Tóm tắt</h3>
            <p className="mt-2 text-sm text-slate-600">
              {isPurchase ? 'Gói sẽ chuyển sang trạng thái chờ thanh toán.' : isTrial ? 'Học thử miễn phí và không sử dụng lượt của gói.' : 'Khi đặt thành công, gói sẽ giữ một lượt.'}
            </p>
            {(isPurchase || isTrial) && (
              <p className="mt-2 text-xl font-bold">{formatVnd(isPurchase ? pkg.TongHocPhi : 0)}</p>
            )}
          </aside>
        </div>
        {state.error && <div role="alert" className="notice-error">{state.error}</div>}
        <div className="flex flex-wrap gap-2">
          <button className="button button-primary" disabled={!canSubmit || state.busy}>
            {state.busy ? 'Đang xử lý…' : isPurchase ? 'Tạo gói chờ thanh toán' : 'Xác nhận đặt buổi'}
          </button>
          <button type="button" className="button button-secondary" onClick={onClose} disabled={state.busy}>Quay lại</button>
        </div>
      </form>
    </PortalDialog>
  )
}
