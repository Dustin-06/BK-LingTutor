import { useState } from 'react'
import PortalDialog from '../components/PortalDialog'
import { portalApi } from '../lib/api'
import { formatDateTime } from '../lib/format'

export default function ScheduleActionDialog({ action, onClose, onSuccess }) {
  const [date, setDate] = useState('')
  const [score, setScore] = useState(5)
  const [comment, setComment] = useState('')
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState('')
  const isPublish = action.type === 'publish'
  const isDecision = action.type === 'decision'
  const lesson = action.lesson
  const title = isPublish ? 'Công bố giờ rảnh' : isDecision ? 'Duyệt yêu cầu đổi lịch' : 'Đánh giá buổi học'

  async function submit(event) {
    event.preventDefault()
    if (busy) return
    setBusy(true)
    setError('')
    try {
      if (isPublish) {
        const instant = new Date(date)
        if (Number.isNaN(instant.getTime())) throw new Error('Chọn ngày và giờ bắt đầu hợp lệ.')
        await portalApi.publishAvailability(instant.toISOString())
        onSuccess('Đã công bố khung giờ rảnh.')
      } else if (isDecision) {
        const approve = event.nativeEvent.submitter?.value === 'approve'
        await portalApi.reviewReschedule(lesson.MaBuoiHoc, { approve })
        onSuccess(approve ? 'Đã đồng ý đổi lịch.' : 'Đã từ chối yêu cầu đổi lịch.')
      } else {
        await portalApi.reviewLesson(lesson.MaBuoiHoc, { score, comment })
        onSuccess('Đã gửi đánh giá buổi học.')
      }
    } catch (failure) {
      setError(failure.message)
    } finally {
      setBusy(false)
    }
  }

  return (
    <PortalDialog title={title} onClose={onClose} busy={busy}>
      <form onSubmit={submit} className="space-y-4">
        {isPublish ? (
          <label className="field">
            <span>Giờ bắt đầu ({Intl.DateTimeFormat().resolvedOptions().timeZone})</span>
            <input type="datetime-local" required value={date} onChange={(e) => setDate(e.target.value)} disabled={busy} />
            <span className="font-normal">Mỗi khung kéo dài 50 phút. Giờ bắt đầu cần cách ít nhất 2 giờ kể từ lúc công bố.</span>
          </label>
        ) : isDecision ? (
          <div className="space-y-3">
            <div className="grid gap-2 sm:grid-cols-2">
              <div className="card p-3"><div className="text-xs text-slate-600">Giờ hiện tại</div><strong>{formatDateTime(lesson.ThoiDiemBatDau)}</strong></div>
              <div className="rounded-lg bg-blue-50 p-3"><div className="text-xs text-slate-600">Giờ đề nghị</div><strong>{formatDateTime(lesson.ThoiDiemBatDauDeNghi)}</strong></div>
            </div>
            {lesson.LyDoDoiHuy && <p className="text-sm text-slate-600">Lý do: {lesson.LyDoDoiHuy}</p>}
          </div>
        ) : (
          <div className="space-y-3">
            <p className="text-sm text-slate-600">Buổi đã học: {formatDateTime(lesson.ThoiDiemBatDau)}</p>
            <label className="field">
              <span>Điểm đánh giá</span>
              <select value={score} onChange={(e) => setScore(Number(e.target.value))} disabled={busy}>
                {[5, 4, 3, 2, 1].map((n) => <option key={n} value={n}>{n}/5</option>)}
              </select>
            </label>
            <label className="field">
              <span>Nhận xét (tùy chọn)</span>
              <textarea rows={4} maxLength={1000} value={comment} onChange={(e) => setComment(e.target.value)} disabled={busy} />
            </label>
          </div>
        )}
        {error && <div role="alert" className="notice-error">{error}</div>}
        <div className="flex flex-wrap gap-2">
          {isDecision ? (
            <>
              {lesson.CanApproveReschedule && <button className="button button-primary" value="approve" disabled={busy}>Đồng ý đổi lịch</button>}
              {lesson.CanRejectReschedule && <button className="button button-secondary" value="reject" disabled={busy}>Từ chối đổi lịch</button>}
            </>
          ) : (
            <button className="button button-primary" disabled={busy}>
              {busy ? 'Đang lưu…' : isPublish ? 'Lưu giờ rảnh' : 'Gửi đánh giá'}
            </button>
          )}
          <button type="button" className="button button-secondary" onClick={onClose} disabled={busy}>Quay lại</button>
        </div>
      </form>
    </PortalDialog>
  )
}
