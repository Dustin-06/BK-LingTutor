import { useEffect, useState } from 'react'
import { Link } from 'react-router-dom'
import InitialsAvatar from '../components/InitialsAvatar'
import VideoPreviewModal from '../components/VideoPreviewModal'
import { portalApi } from '../lib/api'
import { formatVnd } from '../lib/format'

const SORT_OPTIONS = [
  { value: 'rating', label: 'Đánh giá cao nhất' },
  { value: 'experience', label: 'Kinh nghiệm nhiều nhất' },
  { value: 'price', label: 'Học phí mỗi buổi thấp nhất' },
  { value: 'reviews', label: 'Nhiều nhận xét nhất' },
]

export default function StudentTutorsPage() {
  const [filters, setFilters] = useState({ q: '', languageId: '', sortBy: 'rating' })
  const [draftQ, setDraftQ] = useState('')
  const [languages, setLanguages] = useState([])
  const [lookupsError, setLookupsError] = useState('')
  const [tutors, setTutors] = useState({ loading: true, rows: [], error: '' })
  const [refresh, setRefresh] = useState(0)
  const [videoTutor, setVideoTutor] = useState(null)

  useEffect(() => {
    const controller = new AbortController()
    portalApi
      .lookups(controller.signal)
      .then((data) => {
        if (!controller.signal.aborted) {
          setLanguages(data.languages)
          setLookupsError('')
        }
      })
      .catch((failure) => {
        if (!controller.signal.aborted) {
          setLanguages([])
          setLookupsError(failure.message)
        }
      })
    return () => controller.abort()
  }, [])

  useEffect(() => {
    const controller = new AbortController()
    setTutors((prev) => ({ ...prev, loading: true, error: '' }))
    portalApi
      .tutors(filters, controller.signal)
      .then((rows) => {
        if (!controller.signal.aborted) {
          setTutors({ loading: false, rows, error: '' })
        }
      })
      .catch((failure) => {
        if (!controller.signal.aborted) {
          setTutors({ loading: false, rows: [], error: failure.message })
        }
      })
    return () => controller.abort()
  }, [filters, refresh])

  function applySearch(event) {
    event.preventDefault()
    setFilters((prev) => ({ ...prev, q: draftQ.trim() }))
  }

  return (
    <div className="space-y-6">
      <header className="space-y-2">
        <h1 className="page-heading lg:text-[47px]">Tìm gia sư</h1>
        <p className="text-sm text-slate-600">So sánh học phí, kinh nghiệm và khung giờ trống.</p>
      </header>

      {lookupsError && <div className="notice-error">{lookupsError}</div>}

      <form onSubmit={applySearch} className="card grid gap-3 p-4 sm:grid-cols-12 sm:items-end">
        <label className="field sm:col-span-5">
          <span>Tên gia sư, ngôn ngữ hoặc gói</span>
          <input
            type="search"
            maxLength={150}
            value={draftQ}
            onChange={(event) => setDraftQ(event.target.value)}
            placeholder="Ví dụ: Anh, Nhật, IELTS…"
          />
        </label>

        <label className="field sm:col-span-3">
          <span>Ngôn ngữ</span>
          <select
            value={filters.languageId}
            onChange={(event) => setFilters((prev) => ({ ...prev, languageId: event.target.value }))}
          >
            <option value="">Tất cả ngôn ngữ</option>
            {languages.map((lang) => (
              <option key={lang.id} value={lang.id}>
                {lang.name}
              </option>
            ))}
          </select>
        </label>

        <label className="field sm:col-span-2">
          <span>Sắp xếp</span>
          <select
            value={filters.sortBy}
            onChange={(event) => setFilters((prev) => ({ ...prev, sortBy: event.target.value }))}
          >
            {SORT_OPTIONS.map((opt) => (
              <option key={opt.value} value={opt.value}>
                {opt.label}
              </option>
            ))}
          </select>
        </label>

        <div className="flex gap-2 sm:col-span-2">
          <button type="submit" className="button button-primary flex-1">
            Tìm kiếm
          </button>
          {(filters.q || filters.languageId) && (
            <button
              type="button"
              onClick={() => {
                setDraftQ('')
                setFilters({ q: '', languageId: '', sortBy: 'rating' })
              }}
              className="button button-secondary"
            >
              Xóa lọc
            </button>
          )}
        </div>
      </form>

      {tutors.loading && (
        <div className="card p-6 text-sm text-slate-600">Đang tải danh sách gia sư…</div>
      )}

      {tutors.error && (
        <div className="flex flex-wrap items-center gap-3">
          <div className="notice-error flex-1">{tutors.error}</div>
          <button type="button" onClick={() => setRefresh((v) => v + 1)} className="button button-secondary">
            Tải lại
          </button>
        </div>
      )}

      {!tutors.loading && !tutors.error && tutors.rows.length === 0 && (
        <div className="card p-8 text-center text-sm text-slate-600">
          Không tìm thấy gia sư phù hợp với tiêu chí lọc.
        </div>
      )}

      {!tutors.loading && !tutors.error && tutors.rows.length > 0 && (
        <section aria-label="Gia sư phù hợp" className="space-y-3">
          <div className="flex flex-wrap items-baseline justify-between gap-2">
            <h2 className="text-xl font-bold">{tutors.rows.length} gia sư phù hợp</h2>
            <p className="text-xs text-slate-600">Học phí tính theo buổi 50 phút</p>
          </div>
          {tutors.rows.map((tutor) => (
            <article key={tutor.MaNguoiDung} className="card tutor-result">
              <div className="flex items-start gap-4">
                <InitialsAvatar name={tutor.HoTenGiaSu} userId={tutor.MaNguoiDung} size="lg" />
                <div className="min-w-0 space-y-1.5">
                  <div className="flex flex-wrap items-center gap-2">
                    <h3 className="text-lg font-bold text-slate-950 xl:text-[22px]">{tutor.HoTenGiaSu}</h3>
                    {tutor.NgonNguGiangDay.map((lang) => (
                      <span key={lang.languageId} className="rounded-md bg-slate-50 px-2 py-0.5 text-xs font-semibold text-blue-700">
                        {lang.languageName}
                      </span>
                    ))}
                  </div>
                  <p className="flex flex-wrap gap-x-3 text-sm text-slate-600">
                    <span className="font-semibold text-amber-800">
                      {tutor.SoDanhGia > 0
                        ? `★ ${tutor.DiemTrungBinh.toLocaleString('vi-VN', { minimumFractionDigits: 1, maximumFractionDigits: 1 })} (${tutor.SoDanhGia} nhận xét)`
                        : 'Chưa có đánh giá'}
                    </span>
                    <span>{tutor.SoNamKinhNghiem} năm kinh nghiệm, {tutor.SoChungChi} chứng chỉ</span>
                  </p>
                  <p className="line-clamp-2 text-sm leading-relaxed text-slate-600">{tutor.GioiThieuChuyenMon}</p>
                </div>
              </div>
              <div className="space-y-1.5">
                {tutor.GiaMotBuoiThapNhat != null ? (
                  <p className="flex flex-wrap items-baseline gap-1.5 text-xs text-slate-600">
                    Từ <strong className="text-2xl font-bold text-slate-950">{formatVnd(tutor.GiaMotBuoiThapNhat)}</strong> / buổi
                  </p>
                ) : (
                  <p className="text-sm font-semibold text-slate-700">Chưa có học phí</p>
                )}
                <p className="text-xs text-slate-600">
                  {tutor.SoGoiDangMo} gói đang mở / {tutor.SoKhungGioTrong} khung giờ trống
                </p>
                <div className="flex flex-wrap gap-2">
                  {tutor.URLVideoGioiThieu && (
                    <button type="button" onClick={() => setVideoTutor(tutor)} className="button button-secondary">Xem video</button>
                  )}
                  <Link to={`/tutors/${encodeURIComponent(tutor.MaNguoiDung)}`} className="button button-primary">Xem hồ sơ</Link>
                </div>
              </div>
            </article>
          ))}
        </section>
      )}

      <VideoPreviewModal
        open={Boolean(videoTutor)}
        tutorName={videoTutor?.HoTenGiaSu}
        videoUrl={videoTutor?.URLVideoGioiThieu}
        onClose={() => setVideoTutor(null)}
      />
    </div>
  )
}
