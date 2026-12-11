import { useEffect, useState } from 'react'
import { Link, useParams } from 'react-router-dom'
import InitialsAvatar from '../components/InitialsAvatar'
import VideoPreviewModal from '../components/VideoPreviewModal'
import { portalApi } from '../lib/api'
import { useAuth } from '../context/AuthContext'
import TutorBookingDialog from './TutorBookingDialog'
import { formatCalendarDate, formatDate, formatDateTime, formatVnd, PAYMENT_STATUS_META } from '../lib/format'

export default function StudentTutorDetailPage() {
  const { tutorId } = useParams()
  const { user, activeRole } = useAuth()
  const [booking, setBooking] = useState(null)
  const [state, setState] = useState({ loading: true, data: null, error: '' })
  const [refresh, setRefresh] = useState(0)
  const [videoOpen, setVideoOpen] = useState(false)

  useEffect(() => {
    const controller = new AbortController()
    setState({ loading: true, data: null, error: '' })
    portalApi
      .tutorDetail(tutorId, controller.signal)
      .then((data) => {
        if (!controller.signal.aborted) setState({ loading: false, data, error: '' })
      })
      .catch((failure) => {
        if (!controller.signal.aborted) setState({ loading: false, data: null, error: failure.message })
      })
    return () => controller.abort()
  }, [tutorId, refresh])

  if (state.loading) {
    return <div className="card p-6 text-sm text-slate-600">Đang tải hồ sơ gia sư…</div>
  }

  if (state.error) {
    return (
      <div className="space-y-4">
        <div className="notice-error">{state.error}</div>
        <div className="flex gap-2">
          <button type="button" onClick={() => setRefresh((v) => v + 1)} className="button button-primary">
            Thử lại
          </button>
          <Link to="/tutors" className="button button-secondary">
            Quay lại tìm gia sư
          </Link>
        </div>
      </div>
    )
  }

  const { tutor, certificates, packages, availableSlots, reviews, purchasedPackages } = state.data
  const canBook = activeRole === 'student' && user?.userId !== tutor.MaNguoiDung
  const hasEligiblePackage = purchasedPackages.some((item) =>
    item.TrangThaiThanhToan === 'DaThanhToan' && !item.DaHetHan && item.CoTheDatThem > 0,
  )
  const timeZone = Intl.DateTimeFormat().resolvedOptions().timeZone
  const dayLabel = new Intl.DateTimeFormat('vi-VN', { weekday: 'long', day: '2-digit', month: '2-digit' })
  const timeLabel = new Intl.DateTimeFormat('vi-VN', { hour: '2-digit', minute: '2-digit' })
  const slotsByDate = new Map()
  for (const slot of availableSlots) {
    const date = new Date(slot.ThoiDiemBatDau)
    if (Number.isNaN(date.getTime())) continue
    const key = formatDate(date)
    if (!slotsByDate.has(key)) slotsByDate.set(key, { label: dayLabel.format(date), times: [] })
    slotsByDate.get(key).times.push(timeLabel.format(date))
  }

  return (
    <div className="space-y-6">
      <div className="flex items-center gap-2 text-sm text-slate-600">
        <Link to="/tutors" className="font-medium text-blue-700 hover:underline">
          Tìm gia sư
        </Link>
        <span>/</span>
        <span className="font-medium text-slate-900">{tutor.HoTenGiaSu}</span>
      </div>

      <section className="card p-6">
        <div className="flex flex-col justify-between gap-5 sm:flex-row sm:items-start">
          <div className="flex items-start gap-4">
            <InitialsAvatar name={tutor.HoTenGiaSu} userId={tutor.MaNguoiDung} size="xl" />
            <div>
              <div className="flex flex-wrap items-center gap-2">
                <h1 className="text-2xl font-bold text-slate-950">{tutor.HoTenGiaSu}</h1>
                <span className="rounded-md bg-slate-100 px-2 py-0.5 text-xs font-medium text-slate-600">
                  {tutor.MaNguoiDung}
                </span>
              </div>
              <p className="mt-1 text-sm text-slate-600">
                {tutor.SoDanhGia > 0
                  ? `★ ${tutor.DiemTrungBinh.toLocaleString('vi-VN', { minimumFractionDigits: 1, maximumFractionDigits: 1 })} (${tutor.SoDanhGia} nhận xét)`
                  : 'Chưa có đánh giá'}
                {', '}{tutor.SoNamKinhNghiem} năm kinh nghiệm
              </p>
              <div className="mt-3 flex flex-wrap gap-2">
                {tutor.NgonNguGiangDay.map((lang) => (
                  <span
                    key={lang.MaNgonNgu}
                    className="rounded-lg bg-blue-50 px-2.5 py-1 text-xs font-medium text-blue-700 ring-1 ring-blue-100"
                  >
                    {lang.TenNgonNgu}
                  </span>
                ))}
              </div>
            </div>
          </div>

          {tutor.URLVideoGioiThieu && (
            <button type="button" onClick={() => setVideoOpen(true)} className="button button-secondary shrink-0">
              Xem video giới thiệu
            </button>
          )}
        </div>

        <p className="mt-5 text-sm leading-relaxed text-slate-700">{tutor.GioiThieuChuyenMon}</p>

        {tutor.NgonNguGiangDay.some((l) => l.GioiThieuKinhNghiem) && (
          <div className="mt-4 grid gap-3 sm:grid-cols-2">
            {tutor.NgonNguGiangDay.map((lang) => (
              <div key={lang.MaNgonNgu} className="rounded-xl border border-slate-200 bg-slate-50 p-3 text-sm">
                <p className="font-semibold text-slate-900">{lang.TenNgonNgu}</p>
                <p className="mt-1 text-slate-600">{lang.GioiThieuKinhNghiem || 'Giảng dạy 1-1 theo lộ trình.'}</p>
              </div>
            ))}
          </div>
        )}
      </section>

      <div className="grid gap-6 lg:grid-cols-12">
        <div className="space-y-4 lg:col-span-8">
          <section className="card p-5">
            <h2 className="text-lg font-semibold text-slate-950">Gói chào bán đang mở ({packages.length})</h2>
            {packages.length === 0 ? (
              <p className="mt-3 text-sm text-slate-600">Gia sư hiện chưa có gói đang mở bán.</p>
            ) : (
              <div className="mt-4 space-y-3">
                {packages.map((pkg) => (
                  <div key={pkg.MaGoi} className="rounded-xl border border-slate-200 p-4">
                    <div className="flex flex-wrap items-start justify-between gap-2">
                      <div>
                        <span className="text-xs font-medium text-blue-700">{pkg.TenNgonNgu}</span>
                        <h3 className="text-base font-semibold text-slate-950">{pkg.TenGoi}</h3>
                      </div>
                      <div className="text-right">
                        <p className="text-base font-bold text-slate-950">{formatVnd(pkg.TongHocPhi)}</p>
                        <p className="text-xs text-slate-500">~{formatVnd(pkg.GiaMoiBuoi)} / buổi</p>
                      </div>
                    </div>
                    <p className="mt-2 text-sm text-slate-600">{pkg.MoTa}</p>
                    <p className="mt-2 text-xs font-medium text-slate-500">
                      {pkg.SoBuoi} buổi học (50 phút/buổi), hạn dùng {pkg.SoNgaySuDung} ngày
                    </p>
                    {canBook && (
                      <button className="button button-secondary mt-3" type="button" onClick={() => setBooking({ kind: 'purchase', pkg })}>
                        Mua gói
                      </button>
                    )}
                  </div>
                ))}
              </div>
            )}
          </section>

          <section className="card p-5">
            <h2 className="text-lg font-semibold text-slate-950">Chứng chỉ chuyên môn ({certificates.length})</h2>
            {certificates.length === 0 ? (
              <p className="mt-3 text-sm text-slate-600">Chưa có chứng chỉ được đính kèm.</p>
            ) : (
              <div className="mt-4 space-y-3">
                {certificates.map((cert) => (
                  <div key={cert.MaChungChi} className="flex flex-wrap items-center justify-between gap-2 rounded-xl border border-slate-200 p-3.5 text-sm">
                    <div>
                      <p className="font-semibold text-slate-950">{cert.TenChungChi}</p>
                      <p className="text-xs text-slate-600">
                        {cert.ToChucCap} / Cấp ngày {formatCalendarDate(cert.NgayCap)}
                        {cert.NgayHetHan ? ` / Hết hạn ${formatCalendarDate(cert.NgayHetHan)}` : ' / Không thời hạn'}
                      </p>
                    </div>
                    {cert.DuongDanChungMinh && (
                      <a
                        href={cert.DuongDanChungMinh}
                        target="_blank"
                        rel="noreferrer"
                        className="text-xs font-semibold text-blue-700 hover:underline"
                      >
                        Minh chứng
                      </a>
                    )}
                  </div>
                ))}
              </div>
            )}
          </section>

          <section className="card p-5">
            <h2 className="text-lg font-semibold text-slate-950">Nhận xét từ học viên ({reviews.length})</h2>
            {reviews.length === 0 ? (
              <p className="mt-3 text-sm text-slate-600">Chưa có nhận xét nào.</p>
            ) : (
              <div className="mt-4 space-y-3">
                {reviews.map((rev) => (
                  <div key={rev.MaDanhGia} className="rounded-xl border border-slate-200 p-3.5 text-sm">
                    <div className="flex items-center justify-between gap-2">
                      <span className="font-semibold text-slate-950">{rev.HoTenNguoiViet}</span>
                      <span className="font-semibold text-amber-600">★ {rev.DiemDanhGia}/5</span>
                    </div>
                    <p className="mt-1.5 text-slate-700">{rev.NhanXetTraiNghiem}</p>
                    <p className="mt-1 text-xs text-slate-400">
                      {formatDateTime(rev.ThoiDiemTao)}
                    </p>
                  </div>
                ))}
              </div>
            )}
          </section>
        </div>

        <div className="space-y-4 lg:col-span-4">
          <section className="card p-5">
            <h2 className="text-lg font-bold text-slate-950">Khung giờ trống</h2>
            <p className="mt-1 text-xs text-slate-600">
              {timeZone === 'Asia/Ho_Chi_Minh' || timeZone === 'Asia/Saigon' ? 'Giờ Việt Nam (UTC+7)' : timeZone}, 50 phút mỗi buổi
            </p>
            {slotsByDate.size === 0 ? (
              <p className="mt-3 text-sm text-slate-600">Gia sư chưa có khung giờ trống sắp tới.</p>
            ) : (
              <ul className="mt-3 max-h-96 space-y-2 overflow-y-auto">
                {Array.from(slotsByDate, ([key, { label, times }]) => (
                  <li key={key} className="flex flex-wrap items-center justify-between gap-2 rounded-md bg-slate-50 px-3 py-2 text-xs">
                    <span className="font-semibold capitalize">{label}</span>
                    <span className="font-semibold text-emerald-800">{times.join(', ')}</span>
                  </li>
                ))}
              </ul>
            )}
            {canBook && slotsByDate.size > 0 && (
              <div className="mt-4 flex flex-wrap gap-2">
                <button className="button button-primary" type="button" onClick={() => setBooking({ kind: 'trial' })}>Đặt học thử</button>
                {hasEligiblePackage && (
                  <button className="button button-secondary" type="button" onClick={() => setBooking({ kind: 'official' })}>Đặt buổi chính thức</button>
                )}
              </div>
            )}
          </section>

          {purchasedPackages.length > 0 && (
            <section className="card p-5">
              <div className="flex items-center justify-between gap-2">
                <h2 className="text-base font-semibold text-slate-950">Gói bạn đã mua từ gia sư này</h2>
                <Link to="/student/packages" className="text-xs font-semibold text-blue-700 hover:underline">
                  Quản lý gói
                </Link>
              </div>
              <div className="mt-3 space-y-2.5">
                {purchasedPackages.map((item) => {
                  const meta = PAYMENT_STATUS_META[item.TrangThaiThanhToan] ?? PAYMENT_STATUS_META.ChoThanhToan
                  return (
                    <div key={item.MaGoiDaMua} className="rounded-xl border border-slate-200 p-3 text-sm">
                      <div className="flex flex-wrap items-center justify-between gap-2">
                        <span className="font-semibold text-slate-950">{item.TenGoiDaChot}</span>
                        <div className="flex items-center gap-1.5">
                          <span className={`rounded-md px-2 py-0.5 text-[11px] font-semibold ring-1 ${meta.badge}`}>
                            {meta.label}
                          </span>
                          {item.DaHetHan && (
                            <span className="rounded-md bg-rose-50 px-2 py-0.5 text-[11px] font-semibold text-rose-700 ring-1 ring-rose-200">
                              Đã hết hạn
                            </span>
                          )}
                        </div>
                      </div>
                      <p className="mt-1.5 text-xs text-slate-600">
                        Có thể đặt thêm: <strong className="text-slate-950">{item.CoTheDatThem}</strong> buổi
                        {', '}Chưa tiêu hao: {item.SoBuoiChuaTieuHao}/{item.SoBuoiDaMua}
                        {', '}Đang giữ: {item.SoBuoiDangGiuCho}
                      </p>
                      <p className="mt-0.5 text-xs text-slate-500">
                        Hết hạn: {formatDate(item.ThoiDiemHetHanHienHanh)}
                      </p>
                    </div>
                  )
                })}
              </div>
            </section>
          )}


        </div>
      </div>

      {booking && (
        <TutorBookingDialog
          action={booking}
          tutor={tutor}
          availableSlots={availableSlots}
          purchasedPackages={purchasedPackages}
          onClose={() => { setBooking(null); setRefresh((v) => v + 1) }}
        />
      )}
      <VideoPreviewModal
        open={videoOpen}
        tutorName={tutor.HoTenGiaSu}
        videoUrl={tutor.URLVideoGioiThieu}
        onClose={() => setVideoOpen(false)}
      />
    </div>
  )
}
