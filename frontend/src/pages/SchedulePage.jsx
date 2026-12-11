import { useLocation } from 'react-router-dom'
import ScheduleActionDialog from './ScheduleActionDialog'
import { useEffect, useRef, useState } from 'react'
import { useAuth } from '../context/AuthContext'
import { portalApi } from '../lib/api'
import { formatDate, formatDateTime, LESSON_STATUS_META, LESSON_TYPE_LABELS } from '../lib/format'

const STATUS_FILTERS = [
  { value: '', label: 'Tất cả' },
  { value: 'DaDat', label: 'Đã đặt' },
  { value: 'YeuCauDoiLich', label: 'Chờ duyệt đổi lịch' },
  { value: 'HoanThanh', label: 'Hoàn thành' },
  { value: 'CANCELLED', label: 'Đã hủy' },
]

function RescheduleDialog({ lesson, availableSlots, onClose, onSuccess }) {
  const dialogRef = useRef(null)
  const [newSlotId, setNewSlotId] = useState(availableSlots[0]?.MaKhungGio ?? '')
  const [reason, setReason] = useState('')
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState('')

  useEffect(() => {
    const modal = dialogRef.current
    modal.showModal()
    return () => modal.close()
  }, [])

  async function submit(event) {
    event.preventDefault()
    if (busy || !newSlotId) return
    if (reason.trim().length > 1000) {
      setError('Lý do đổi lịch tối đa 1.000 ký tự.')
      return
    }
    setBusy(true)
    setError('')
    try {
      await portalApi.requestReschedule(lesson.MaBuoiHoc, {
        newSlotId,
        reason: reason.trim() || null,
      })
      onSuccess(`Đã gửi yêu cầu đổi lịch buổi ${lesson.MaBuoiHoc}.`)
    } catch (failure) {
      setError(failure.message)
    } finally {
      setBusy(false)
    }
  }

  return (
    <dialog
      ref={dialogRef}
      aria-labelledby="reschedule-title"
      onCancel={(e) => {
        e.preventDefault()
        if (!busy) onClose()
      }}
      className="m-auto w-[calc(100%-2rem)] max-w-lg rounded-2xl border border-slate-200 bg-white p-0 shadow-xl"
    >
      <form onSubmit={submit}>
        <div className="space-y-4 p-6">
          <div>
            <h2 id="reschedule-title" className="text-xl font-semibold text-slate-950">
              Đề nghị đổi lịch buổi {lesson.MaBuoiHoc}
            </h2>
            <p className="mt-1 text-sm text-slate-600">Lịch hiện tại: {formatDateTime(lesson.ThoiDiemBatDau)}</p>
          </div>

          {availableSlots.length === 0 ? (
            <div className="notice-error">Gia sư {lesson.HoTenGiaSu} hiện không còn khung giờ trống sắp tới.</div>
          ) : (
            <>
              <label className="field">
                <span>Chọn khung giờ trống mới của gia sư</span>
                <select value={newSlotId} onChange={(e) => setNewSlotId(e.target.value)} disabled={busy}>
                  {availableSlots.map((slot) => (
                    <option key={slot.MaKhungGio} value={slot.MaKhungGio}>
                      {formatDateTime(slot.ThoiDiemBatDau)}
                    </option>
                  ))}
                </select>
              </label>

              <label className="field">
                <span>Lý do đổi lịch (tùy chọn, tối đa 1.000 ký tự)</span>
                <textarea
                  rows={3}
                  maxLength={1000}
                  value={reason}
                  onChange={(e) => setReason(e.target.value)}
                  placeholder="Ví dụ: Thay đổi lịch công tác / lịch thi…"
                  disabled={busy}
                />
                <span className="text-right text-xs font-normal text-slate-400">{reason.length}/1000</span>
              </label>
            </>
          )}

          {error && <div className="notice-error">{error}</div>}
        </div>

        <div className="flex justify-end gap-2 border-t border-slate-200 bg-slate-50 px-6 py-4">
          <button type="button" onClick={onClose} disabled={busy} className="button button-secondary">
            Đóng
          </button>
          {availableSlots.length > 0 && (
            <button type="submit" disabled={busy || !newSlotId} className="button button-primary">
              {busy ? 'Đang gửi…' : 'Gửi yêu cầu đổi lịch'}
            </button>
          )}
        </div>
      </form>
    </dialog>
  )
}

function CancelDialog({ lesson, activeRole, onClose, onSuccess }) {
  const dialogRef = useRef(null)
  const [reason, setReason] = useState('')
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState('')
  const isTutor = activeRole === 'tutor'
  const isTrial = lesson.LoaiBuoiHoc === 'HocThu'

  useEffect(() => {
    const modal = dialogRef.current
    modal.showModal()
    return () => modal.close()
  }, [])

  async function submit(event) {
    event.preventDefault()
    if (busy) return
    if (reason.trim().length > 1000) {
      setError('Lý do hủy buổi tối đa 1.000 ký tự.')
      return
    }
    setBusy(true)
    setError('')
    try {
      await portalApi.cancelLesson(lesson.MaBuoiHoc, {
        reason: reason.trim() || null,
      })
      onSuccess(`Đã hủy buổi học ${lesson.MaBuoiHoc}.`)
    } catch (failure) {
      setError(failure.message)
    } finally {
      setBusy(false)
    }
  }

  const policyNote = isTrial
    ? isTutor
      ? 'Buổi học thử miễn phí: gia sư hủy bắt buộc nhập lý do (không trừ lượt gói vì buổi học thử không gắn gói).'
      : 'Buổi học thử miễn phí: hủy buổi không gắn với gói học đã mua và không trừ lượt gói.'
    : isTutor
      ? 'Gia sư hủy buổi chính thức bắt buộc phải nhập lý do; học viên được hoàn buổi đã đặt và gia hạn gói thêm 7 ngày nếu cần.'
      : 'Học viên hủy trước ít nhất 24 giờ được hoàn lượt; hủy muộn trong vòng 24 giờ trước giờ học vẫn tính tiêu hao 1 buổi.'

  return (
    <dialog
      ref={dialogRef}
      aria-labelledby="cancel-title"
      onCancel={(e) => {
        e.preventDefault()
        if (!busy) onClose()
      }}
      className="m-auto w-[calc(100%-2rem)] max-w-lg rounded-2xl border border-slate-200 bg-white p-0 shadow-xl"
    >
      <form onSubmit={submit}>
        <div className="space-y-4 p-6">
          <div>
            <h2 id="cancel-title" className="text-xl font-semibold text-slate-950">
              Hủy buổi học {lesson.MaBuoiHoc}
            </h2>
            <p className="mt-1 text-sm text-slate-600">
              {formatDateTime(lesson.ThoiDiemBatDau)} / {lesson.HoTenGiaSu} / {lesson.HoTenHocVien}
            </p>
          </div>

          <div className="rounded-xl border border-amber-200 bg-amber-50 p-3 text-xs text-amber-900">
            {policyNote}
          </div>

          <label className="field">
            <span>Lý do hủy buổi {isTutor ? '(bắt buộc với gia sư)' : '(tùy chọn)'}</span>
            <textarea
              rows={3}
              maxLength={1000}
              required={isTutor}
              value={reason}
              onChange={(e) => setReason(e.target.value)}
              placeholder="Nhập lý do hủy buổi học…"
              disabled={busy}
            />
            <span className="text-right text-xs font-normal text-slate-400">{reason.length}/1000</span>
          </label>

          {error && <div className="notice-error">{error}</div>}
        </div>

        <div className="flex justify-end gap-2 border-t border-slate-200 bg-slate-50 px-6 py-4">
          <button type="button" onClick={onClose} disabled={busy} className="button button-secondary">
            Quay lại
          </button>
          <button type="submit" disabled={busy} className="button button-danger">
            {busy ? 'Đang hủy…' : 'Xác nhận hủy buổi'}
          </button>
        </div>
      </form>
    </dialog>
  )
}

export default function SchedulePage() {
  const { user, activeRole } = useAuth()
  const { hash } = useLocation()
  const [weekOffset, setWeekOffset] = useState(null)
  const [statusFilter, setStatusFilter] = useState('')
  const [state, setState] = useState({ loading: true, lessons: [], availableSlotsByTutor: {}, error: '' })
  const [refresh, setRefresh] = useState(0)
  const [modal, setModal] = useState(null)
  const [notice, setNotice] = useState('')

  useEffect(() => {
    if (!user?.userId) return
    const controller = new AbortController()
    setState((prev) => ({ ...prev, loading: true, error: '' }))
    portalApi
      .schedule({ role: activeRole, status: statusFilter }, controller.signal)
      .then((data) => {
        if (!controller.signal.aborted) {
          setState({
            loading: false,
            lessons: data.lessons,
            availableSlotsByTutor: data.availableSlotsByTutor ?? {},
            availableSlotsByLesson: data.availableSlotsByLesson,
            error: '',
          })
        }
      })
      .catch((failure) => {
        if (!controller.signal.aborted) {
          setState({ loading: false, lessons: [], availableSlotsByTutor: {}, error: failure.message })
        }
      })
    return () => controller.abort()
  }, [user?.userId, activeRole, statusFilter, refresh])

  useEffect(() => {
    if (!state.loading && hash) document.getElementById(hash.slice(1))?.scrollIntoView({ block: 'center' })
  }, [state.loading, hash])

  const isTutorMode = activeRole === 'tutor'
  const weekStart = new Date()
  weekStart.setHours(0, 0, 0, 0)
  weekStart.setDate(weekStart.getDate() - (weekStart.getDay() + 6) % 7 + (weekOffset ?? 0) * 7)
  const weekDays = Array.from({ length: 7 }, (_, i) => {
    const date = new Date(weekStart)
    date.setDate(weekStart.getDate() + i)
    return date
  })
  const weekEnd = new Date(weekStart)
  weekEnd.setDate(weekStart.getDate() + 7)
  const lessons = weekOffset === null ? state.lessons : state.lessons.filter((lesson) => {
    const startsAt = new Date(lesson.ThoiDiemBatDau)
    return startsAt >= weekStart && startsAt < weekEnd
  })

  return (
    <div className="space-y-6">
      <header className="flex flex-wrap items-start justify-between gap-3">
        <div>
          <h1 className="page-heading">{isTutorMode ? 'Lịch dạy' : 'Lịch học'}</h1>
          <p className="mt-1 text-sm text-slate-600">Xem lịch tuần và quản lý các buổi đã đặt.</p>
        </div>
        {isTutorMode && (
          <button className="button button-primary" type="button" onClick={() => setModal({ type: 'publish' })}>Công bố giờ rảnh</button>
        )}
      </header>
      <section className="card space-y-3 p-4" aria-label="Lịch tuần">
        <div className="flex flex-wrap items-center justify-between gap-2">
          <h2 className="text-base font-bold">{formatDate(weekStart)} – {formatDate(weekDays[6])}</h2>
          <div className="flex flex-wrap items-center gap-2">
            <button className="button button-secondary" type="button" aria-label="Tuần trước" onClick={() => setWeekOffset((v) => (v ?? 0) - 1)}>‹</button>
            <button className="button button-secondary" type="button" onClick={() => setWeekOffset(0)}>Tuần này</button>
            <button className="button button-secondary" type="button" aria-label="Tuần sau" onClick={() => setWeekOffset((v) => (v ?? 0) + 1)}>›</button>
            <button className="button button-secondary" type="button" onClick={() => setWeekOffset(null)}>Tất cả ngày</button>
          </div>
        </div>
        <ol className="grid grid-cols-4 gap-1.5 sm:grid-cols-7">
          {weekDays.map((date) => (
            <li key={date.toISOString()} className="rounded-md bg-slate-50 px-2 py-2 text-xs font-semibold text-slate-600">
              {date.toLocaleDateString('vi-VN', { weekday: 'short', day: '2-digit', month: '2-digit' })}
            </li>
          ))}
        </ol>
      </section>

      <div className="flex flex-wrap gap-2">
        {STATUS_FILTERS.map((item) => (
          <button
            key={item.value || 'all'}
            type="button"
            onClick={() => setStatusFilter(item.value)}
            className={`rounded-xl px-3.5 py-2 text-xs font-semibold transition ${
              statusFilter === item.value
                ? 'bg-blue-700 text-white'
                : 'border border-slate-200 bg-white text-slate-700 hover:bg-slate-50'
            }`}
          >
            {item.label}
          </button>
        ))}
      </div>

      {notice && (
        <div role="status" className="rounded-xl border border-emerald-200 bg-emerald-50 px-4 py-3 text-sm font-medium text-emerald-900">
          {notice}
        </div>
      )}

      {state.loading && <div className="card p-6 text-sm text-slate-600">Đang tải lịch buổi học…</div>}
      {state.error && (
        <div className="flex flex-wrap items-center gap-3">
          <div className="notice-error flex-1">{state.error}</div>
          <button type="button" onClick={() => setRefresh((v) => v + 1)} className="button button-secondary">
            Tải lại
          </button>
        </div>
      )}

      {!state.loading && !state.error && lessons.length === 0 && (
        <div className="card p-8 text-center text-sm text-slate-600">
          Không có buổi học nào khớp bộ lọc hiện tại cho vai trò {isTutorMode ? 'Gia sư' : 'Học viên'}.
        </div>
      )}

      <div className="space-y-4">
        {lessons.map((lesson) => {
          const statusMeta = LESSON_STATUS_META[lesson.TrangThaiBuoiHoc] ?? {
            label: lesson.TrangThaiBuoiHoc,
            badge: 'bg-slate-100 text-slate-700 ring-slate-200',
          }
          const isPendingReschedule = lesson.TrangThaiBuoiHoc === 'YeuCauDoiLich'
          const canRequestChange = Boolean(lesson.CanReschedule)
          const canApprove = Boolean(lesson.CanApproveReschedule)
          const canReject = Boolean(lesson.CanRejectReschedule)
          const canCancel = Boolean(lesson.CanCancel)
          const isRowLocked = state.loading

          return (
            <article key={lesson.MaBuoiHoc} id={lesson.MaBuoiHoc} className="card scroll-mt-4 p-5">
              <div className="flex flex-wrap items-start justify-between gap-4">
                <div>
                  <div className="flex flex-wrap items-center gap-2">
                    <span className="rounded bg-slate-100 px-2 py-0.5 font-mono text-xs text-slate-700">
                      {lesson.MaBuoiHoc}
                    </span>
                    <span className={`rounded-md px-2.5 py-0.5 text-xs font-semibold ring-1 ${statusMeta.badge}`}>
                      {statusMeta.label}
                    </span>
                    <span className="rounded bg-blue-50 px-2 py-0.5 text-xs font-medium text-blue-700">
                      {LESSON_TYPE_LABELS[lesson.LoaiBuoiHoc] ?? lesson.LoaiBuoiHoc}
                    </span>
                  </div>

                  <h2 className="mt-2 text-lg font-semibold text-slate-950">
                    {formatDateTime(lesson.ThoiDiemBatDau)} — 50 phút
                  </h2>

                  <p className="mt-1 text-sm text-slate-600">
                    {isTutorMode ? (
                      <>
                        Học viên: <strong className="text-slate-900">{lesson.HoTenHocVien}</strong>
                      </>
                    ) : (
                      <>
                        Gia sư: <strong className="text-slate-900">{lesson.HoTenGiaSu}</strong>
                      </>
                    )}
                    {lesson.TenGoiDaChot && ` / Gói: ${lesson.TenGoiDaChot}`}
                    {lesson.TenNgonNgu && ` (${lesson.TenNgonNgu})`}
                  </p>

                  {/^https?:\/\//i.test(lesson.URLPhongHoc ?? '') && (
                    <a
                      href={lesson.URLPhongHoc}
                      target="_blank"
                      rel="noreferrer"
                      className="mt-1.5 inline-block text-xs font-semibold text-blue-700 hover:underline"
                    >
                      Mở phòng học trực tuyến ↗
                    </a>
                  )}
                </div>

                <div className="flex flex-wrap gap-2">
                  {canRequestChange && (
                    <button
                      type="button"
                      disabled={isRowLocked}
                      onClick={() => {
                        setNotice('')
                        setModal({ type: 'reschedule', lesson })
                      }}
                      className="button button-secondary px-3 py-1.5 text-xs"
                    >
                      Đổi lịch
                    </button>
                  )}

                  {(canApprove || canReject) && (
                    <button
                      className="button button-secondary"
                      type="button"
                      disabled={isRowLocked}
                      onClick={() => setModal({ type: 'decision', lesson })}
                    >
                      Xem yêu cầu đổi lịch
                    </button>
                  )}
                  {lesson.CanReview && (
                    <button className="button button-secondary" type="button" onClick={() => setModal({ type: 'review', lesson })}>
                      Viết đánh giá
                    </button>
                  )}

                  {canCancel && (
                    <button
                      type="button"
                      disabled={isRowLocked}
                      onClick={() => {
                        setNotice('')
                        setModal({ type: 'cancel', lesson })
                      }}
                      className="button button-danger px-3 py-1.5 text-xs"
                    >
                      Hủy buổi
                    </button>
                  )}
                </div>
              </div>

              {isPendingReschedule && (
                <div className="mt-3 rounded-xl border border-orange-200 bg-orange-50 px-4 py-3 text-xs text-orange-900">
                  <p className="font-semibold">
                    Đề nghị dời sang: {formatDateTime(lesson.ThoiDiemBatDauDeNghi)}
                  </p>
                  {lesson.LyDoDoiHuy && <p className="mt-1">Lý do: {lesson.LyDoDoiHuy}</p>}
                  {!canApprove && !canReject && (
                    <p className="mt-1 text-orange-800">Đang chờ đối phương xem xét yêu cầu đổi lịch của bạn.</p>
                  )}
                  {canReject && !canApprove && (
                    <p className="mt-1 text-orange-800">
                      Lịch cũ hoặc lịch đề nghị đã quá giờ bắt đầu nên không thể chấp thuận; bạn chỉ có thể từ chối để giữ trạng thái sạch.
                    </p>
                  )}
                </div>
              )}

              {['DaHuyGS', 'DaHuyHV', 'DaHuyHVMuon'].includes(lesson.TrangThaiBuoiHoc) && lesson.LyDoDoiHuy && (
                <div className="mt-3 rounded-xl border border-slate-200 bg-slate-50 px-4 py-2.5 text-xs text-slate-700">
                  Lý do hủy: {lesson.LyDoDoiHuy}
                </div>
              )}

              {lesson.MaBienBan && (
                <div className="mt-4 rounded-xl border border-slate-200 bg-slate-50 p-4 text-sm">
                  <div className="flex flex-wrap items-center justify-between gap-2">
                    <span className="text-xs font-semibold uppercase tracking-wider text-slate-600">
                      Biên bản buổi học ({lesson.MaBienBan})
                    </span>
                    <span className="text-xs text-slate-400">Lập lúc {formatDateTime(lesson.ThoiDiemLapBienBan)}</span>
                  </div>
                  <p className="mt-2 text-slate-800">
                    <strong>Trọng tâm:</strong> {lesson.NoiDungTrongTam}
                  </p>
                  {lesson.NhanXetTienDo && (
                    <p className="mt-1 text-slate-700">
                      <strong>Nhận xét:</strong> {lesson.NhanXetTienDo}
                    </p>
                  )}
                  {lesson.BaiTapCanOnLuyen && (
                    <p className="mt-1 text-slate-700">
                      <strong>Ôn luyện:</strong> {lesson.BaiTapCanOnLuyen}
                    </p>
                  )}
                </div>
              )}
            </article>
          )
        })}
      </div>

      {['publish', 'review', 'decision'].includes(modal?.type) && (
        <ScheduleActionDialog
          action={modal}
          onClose={() => setModal(null)}
          onSuccess={(msg) => {
            setModal(null)
            setNotice(msg)
            setRefresh((v) => v + 1)
          }}
        />
      )}

      {modal?.type === 'reschedule' && (
        <RescheduleDialog
          lesson={modal.lesson}
          availableSlots={state.availableSlotsByLesson
            ? state.availableSlotsByLesson[modal.lesson.MaBuoiHoc] ?? []
            : state.availableSlotsByTutor[modal.lesson.MaGiaSu] ?? []}
          onClose={() => setModal(null)}
          onSuccess={(msg) => {
            setModal(null)
            setNotice(msg)
            setRefresh((v) => v + 1)
          }}
        />
      )}

      {modal?.type === 'cancel' && (
        <CancelDialog
          lesson={modal.lesson}
          activeRole={activeRole}
          onClose={() => setModal(null)}
          onSuccess={(msg) => {
            setModal(null)
            setNotice(msg)
            setRefresh((v) => v + 1)
          }}
        />
      )}
    </div>
  )
}
