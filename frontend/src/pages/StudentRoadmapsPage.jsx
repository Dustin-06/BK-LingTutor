import { useEffect, useState } from 'react'
import { useAuth } from '../context/AuthContext'
import { portalApi } from '../lib/api'
import { formatCalendarDate, ITEM_PROGRESS_META, ROADMAP_STATUS_META, TOPIC_LEVEL_LABELS } from '../lib/format'

export default function StudentRoadmapsPage() {
  const { user, activeRole } = useAuth()
  const [state, setState] = useState({ loading: true, rows: [], error: '' })
  const [refresh, setRefresh] = useState(0)
  const isTutorMode = activeRole === 'tutor'

  useEffect(() => {
    if (!user?.userId) return
    const controller = new AbortController()
    setState({ loading: true, rows: [], error: '' })
    portalApi
      .roadmaps({ role: activeRole }, controller.signal)
      .then((rows) => {
        if (!controller.signal.aborted) {
          setState({ loading: false, rows, error: '' })
        }
      })
      .catch((failure) => {
        if (!controller.signal.aborted) {
          setState({ loading: false, rows: [], error: failure.message })
        }
      })
    return () => controller.abort()
  }, [user?.userId, activeRole, refresh])

  return (
    <div className="space-y-6">
      <div>
        <h1 className="page-heading">
          {isTutorMode ? 'Lộ trình học viên phụ trách' : 'Lộ trình học tập của tôi'}
        </h1>
        <p className="mt-1 text-sm text-slate-600">
          Theo dõi danh sách lộ trình, các mục học và tiến độ hoàn thành.
        </p>
      </div>

      {state.loading && <div className="card p-6 text-sm text-slate-600">Đang tải lộ trình…</div>}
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
          Chưa có lộ trình nào gắn với tài khoản {user?.userId} ở vai trò {isTutorMode ? 'Gia sư' : 'Học viên'}.
        </div>
      )}

      <div className="space-y-5">
        {state.rows.map((roadmap) => {
          const statusMeta = ROADMAP_STATUS_META[roadmap.TrangThaiLoTrinh] ?? {
            label: roadmap.TrangThaiLoTrinh,
            badge: 'bg-slate-100 text-slate-700 ring-slate-200',
          }
          const percent =
            roadmap.TongMucHoc > 0 ? Math.round((roadmap.SoMucHoanThanh / roadmap.TongMucHoc) * 100) : 0

          return (
            <section key={roadmap.MaLoTrinh} className="card overflow-hidden">
              <div className="border-b border-slate-200 p-5">
                <div className="flex flex-wrap items-start justify-between gap-4">
                  <div>
                    <div className="flex flex-wrap items-center gap-2">
                      <span className="rounded bg-slate-100 px-2 py-0.5 font-mono text-xs text-slate-700">
                        {roadmap.MaLoTrinh}
                      </span>
                      <span className={`rounded-md px-2.5 py-0.5 text-xs font-semibold ring-1 ${statusMeta.badge}`}>
                        {statusMeta.label}
                      </span>
                      <span className="text-xs font-medium text-blue-700">{roadmap.TenNgonNgu}</span>
                    </div>
                    <h2 className="mt-2 text-lg font-semibold text-slate-950">{roadmap.TenLoTrinh}</h2>
                    <p className="mt-1 text-sm text-slate-600">{roadmap.MucTieu}</p>
                    <p className="mt-2 text-xs text-slate-500">
                      {isTutorMode ? (
                        <>
                          Học viên: <strong className="text-slate-800">{roadmap.HoTenHocVien}</strong>
                        </>
                      ) : (
                        <>
                          Gia sư: <strong className="text-slate-800">{roadmap.HoTenGiaSu}</strong>
                        </>
                      )}
                      {', '}Dự kiến: {formatCalendarDate(roadmap.NgayBatDauDuKien)} → {formatCalendarDate(roadmap.NgayHoanThanhDuKien)}
                    </p>
                  </div>

                  <div className="rounded-xl border border-blue-200 bg-blue-50 px-4 py-3 text-right">
                    <p className="text-[11px] font-semibold uppercase tracking-wider text-blue-700">
                      Đánh giá tiến độ
                    </p>
                    <p className="mt-1 text-sm font-bold text-slate-950">{roadmap.KetQuaDanhGiaTienDo}</p>
                    <p className="mt-0.5 text-xs text-slate-600">
                      Tỷ lệ mục đã hoàn thành: {roadmap.SoMucHoanThanh}/{roadmap.TongMucHoc} mục ({percent}%)
                    </p>
                  </div>
                </div>

                <div className="mt-4 h-2 w-full overflow-hidden rounded-full bg-slate-100">
                  <div className="h-full rounded-full bg-blue-700 transition-all" style={{ width: `${percent}%` }} />
                </div>
              </div>

              {roadmap.MucHoc?.length > 0 && (
                <div className="divide-y divide-slate-100">
                  {roadmap.MucHoc.map((item) => {
                    const itemMeta = ITEM_PROGRESS_META[item.TrangThaiTienDo] ?? ITEM_PROGRESS_META.ChuaBatDau
                    const levelLabel = TOPIC_LEVEL_LABELS[item.MucDo] ?? item.MucDo
                    return (
                      <div key={`${item.MaLoTrinh}-${item.SoThuTuDinhDanh}`} className="flex flex-wrap items-start justify-between gap-3 px-5 py-3.5 text-sm">
                        <div className="min-w-0 flex-1">
                          <div className="flex flex-wrap items-center gap-2">
                            <span className="inline-flex h-6 w-6 items-center justify-center rounded-full bg-slate-100 text-xs font-semibold text-slate-700">
                              {item.SoThuTuDinhDanh}
                            </span>
                            <span className="font-semibold text-slate-950">{item.TenMucHoc}</span>
                            <span className="rounded bg-slate-100 px-2 py-0.5 text-xs text-slate-600">
                              {item.TenChuDe} ({levelLabel})
                            </span>
                          </div>
                          {item.YeuCauCanDat && <p className="mt-1 pl-8 text-xs text-slate-600">Yêu cầu: {item.YeuCauCanDat}</p>}
                          {item.NhanXetCuaGiaSu && (
                            <p className="mt-1 pl-8 text-xs text-blue-800">Nhận xét gia sư: {item.NhanXetCuaGiaSu}</p>
                          )}
                        </div>
                        <div className="shrink-0 text-right">
                          <span className={`inline-block rounded-md px-2.5 py-0.5 text-xs font-semibold ring-1 ${itemMeta.badge}`}>
                            {itemMeta.label}
                          </span>
                          {item.NgayHoanThanhThucTe && (
                            <p className="mt-1 text-[11px] text-slate-400">Xong: {formatCalendarDate(item.NgayHoanThanhThucTe)}</p>
                          )}
                        </div>
                      </div>
                    )
                  })}
                </div>
              )}
            </section>
          )
        })}
      </div>
    </div>
  )
}
