export function avatarPalette() {
  return 'bg-[#ebe8e2] text-slate-950 ring-slate-200'
}

export function initialsFromName(fullName = '') {
  const parts = String(fullName).trim().split(/\s+/).filter(Boolean)
  if (!parts.length) return 'U'
  if (parts.length === 1) return parts[0].slice(0, 2).toUpperCase()
  return `${parts[0][0]}${parts[parts.length - 1][0]}`.toUpperCase()
}

export function formatVnd(value) {
  const amount = Number(value ?? 0)
  if (!Number.isFinite(amount)) return '0 đ'
  return `${Math.round(amount).toLocaleString('vi-VN')} đ`
}

export function formatDateTime(value) {
  if (!value) return '—'
  const date = new Date(value)
  if (Number.isNaN(date.getTime())) return String(value)
  return date.toLocaleString('vi-VN', {
    day: '2-digit',
    month: '2-digit',
    year: 'numeric',
    hour: '2-digit',
    minute: '2-digit',
  })
}

export function formatDate(value) {
  if (!value) return '—'
  const date = new Date(value)
  if (Number.isNaN(date.getTime())) return String(value)
  return date.toLocaleDateString('vi-VN', {
    day: '2-digit',
    month: '2-digit',
    year: 'numeric',
  })
}

export function formatCalendarDate(value) {
  if (!value) return '—'
  const match = /^\d{4}-\d{2}-\d{2}(?=$|T)/.exec(String(value))
  if (!match) return String(value)
  const [year, month, day] = match[0].split('-')
  return `${day}/${month}/${year}`
}

export function createDraftId(prefix) {
  const bytes = globalThis.crypto.getRandomValues(new Uint8Array(9))
  return prefix + Array.from(bytes, (byte) => byte.toString(16).padStart(2, '0')).join('').toUpperCase()
}

export const createPaymentDraftId = () => createDraftId('GD')

export const PAYMENT_STATUS_META = {
  DaThanhToan: { label: 'Đã thanh toán', badge: 'bg-emerald-50 text-emerald-700 ring-emerald-200' },
  ChoThanhToan: { label: 'Chờ thanh toán', badge: 'bg-amber-50 text-amber-800 ring-amber-200' },
  Huy: { label: 'Đã hủy', badge: 'bg-rose-50 text-rose-700 ring-rose-200' },
}

export const TX_STATUS_META = {
  ThanhCong: { label: 'Thành công', badge: 'bg-emerald-50 text-emerald-700 ring-emerald-200' },
  DangXuLy: { label: 'Đang xử lý', badge: 'bg-amber-50 text-amber-800 ring-amber-200' },
  ThatBai: { label: 'Thất bại', badge: 'bg-rose-50 text-rose-700 ring-rose-200' },
}

export const PAYMENT_METHOD_LABELS = {
  ChuyenKhoan: 'Chuyển khoản ngân hàng',
  TheQuocTe: 'Thẻ quốc tế',
  ViMoMo: 'Ví MoMo',
  VNPay: 'VNPay',
  ZaloPay: 'ZaloPay',
}

export const LESSON_STATUS_META = {
  DaDat: { label: 'Đã đặt', badge: 'bg-blue-50 text-blue-700 ring-blue-200' },
  DangDienRa: { label: 'Đang diễn ra', badge: 'bg-indigo-50 text-indigo-700 ring-indigo-200' },
  ChoXacNhan: { label: 'Chờ xác nhận', badge: 'bg-amber-50 text-amber-800 ring-amber-200' },
  YeuCauDoiLich: { label: 'Yêu cầu đổi lịch', badge: 'bg-orange-50 text-orange-800 ring-orange-200' },
  HoanThanh: { label: 'Hoàn thành', badge: 'bg-emerald-50 text-emerald-700 ring-emerald-200' },
  DaHuyGS: { label: 'Gia sư đã hủy', badge: 'bg-slate-100 text-slate-600 ring-slate-200' },
  DaHuyHV: { label: 'Học viên đã hủy', badge: 'bg-slate-100 text-slate-600 ring-slate-200' },
  DaHuyHVMuon: { label: 'Hủy muộn (<24h)', badge: 'bg-rose-50 text-rose-700 ring-rose-200' },
  GiaSuVangMat: { label: 'Gia sư vắng mặt', badge: 'bg-rose-50 text-rose-700 ring-rose-200' },
  HocVienVangMat: { label: 'Học viên vắng mặt', badge: 'bg-rose-50 text-rose-700 ring-rose-200' },
}

export const LESSON_TYPE_LABELS = {
  HocThu: 'Học thử (miễn phí)',
  HocChinhThuc: 'Chính thức (theo gói)',
}

export const ROADMAP_STATUS_META = {
  DangThucHien: { label: 'Đang thực hiện', badge: 'bg-blue-50 text-blue-700 ring-blue-200' },
  DaHoanThanh: { label: 'Đã hoàn thành', badge: 'bg-emerald-50 text-emerald-700 ring-emerald-200' },
  TamDung: { label: 'Tạm dừng', badge: 'bg-amber-50 text-amber-800 ring-amber-200' },
}

export const ITEM_PROGRESS_META = {
  HoanThanh: { label: 'Hoàn thành', badge: 'bg-emerald-50 text-emerald-700 ring-emerald-200' },
  DangHoc: { label: 'Đang học', badge: 'bg-blue-50 text-blue-700 ring-blue-200' },
  ChuaBatDau: { label: 'Chưa bắt đầu', badge: 'bg-slate-100 text-slate-600 ring-slate-200' },
}

export const TOPIC_LEVEL_LABELS = {
  CoBan: 'Cơ bản',
  TrungCap: 'Trung cấp',
  NangCao: 'Nâng cao',
}
