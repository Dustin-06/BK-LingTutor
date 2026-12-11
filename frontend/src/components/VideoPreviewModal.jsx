import { useEffect, useRef } from 'react'

function toEmbedUrl(rawUrl) {
  if (!rawUrl) return null
  try {
    const parsed = new URL(rawUrl)
    if (parsed.hostname.includes('youtube.com') && parsed.searchParams.get('v')) {
      return `https://www.youtube.com/embed/${parsed.searchParams.get('v')}`
    }
    if (parsed.hostname === 'youtu.be' && parsed.pathname.length > 1) {
      return `https://www.youtube.com/embed/${parsed.pathname.slice(1)}`
    }
  } catch {
    return null
  }
  return null
}

export default function VideoPreviewModal({ open, tutorName, videoUrl, onClose }) {
  const dialogRef = useRef(null)

  useEffect(() => {
    const modal = dialogRef.current
    if (!modal) return
    if (open && !modal.open) modal.showModal()
    if (!open && modal.open) modal.close()
  }, [open])

  if (!open) return null
  const embedUrl = toEmbedUrl(videoUrl)

  return (
    <dialog
      ref={dialogRef}
      aria-labelledby="video-modal-title"
      onCancel={(event) => {
        event.preventDefault()
        onClose()
      }}
      className="m-auto w-[calc(100%-2rem)] max-w-2xl overflow-hidden rounded-2xl border border-slate-700 bg-slate-950 p-0 text-slate-100 shadow-2xl"
    >
      <div className="flex items-center justify-between border-b border-slate-800 px-5 py-4">
        <div>
          <p className="text-xs font-medium uppercase tracking-wider text-slate-400">Video giới thiệu gia sư</p>
          <h2 id="video-modal-title" className="text-base font-semibold text-white">{tutorName}</h2>
        </div>
        <button
          type="button"
          onClick={onClose}
          className="rounded-lg border border-slate-700 bg-slate-900 px-3 py-1.5 text-sm font-medium text-slate-200 hover:bg-slate-800"
        >
          Đóng
        </button>
      </div>
      <div className="p-5">
        {embedUrl ? (
          <div className="aspect-video w-full overflow-hidden rounded-xl bg-black">
            <iframe
              title={`Video giới thiệu ${tutorName}`}
              src={embedUrl}
              className="h-full w-full"
              allowFullScreen
            />
          </div>
        ) : (
          <div className="flex flex-col items-center justify-center rounded-xl border border-slate-800 bg-slate-900/70 px-6 py-10 text-center">
            <div className="mb-3 flex h-12 w-12 items-center justify-center rounded-full bg-blue-600/20 text-blue-400">
              <svg className="h-6 w-6" fill="none" viewBox="0 0 24 24" strokeWidth={1.8} stroke="currentColor">
                <path strokeLinecap="round" strokeLinejoin="round" d="M5.25 5.653c0-.856.917-1.398 1.667-.986l11.54 6.348a1.125 1.125 0 010 1.971l-11.54 6.347a1.125 1.125 0 01-1.667-.985V5.653z" />
              </svg>
            </div>
            <p className="text-sm font-medium text-white">Liên kết video hồ sơ gia sư</p>
            <p className="mt-1 break-all text-xs text-slate-400">{videoUrl || 'Gia sư chưa cập nhật đường dẫn video.'}</p>
            {videoUrl && (
              <a
                href={videoUrl}
                target="_blank"
                rel="noreferrer"
                className="mt-4 inline-flex items-center rounded-lg bg-blue-600 px-4 py-2 text-sm font-medium text-white hover:bg-blue-500"
              >
                Mở video trong tab mới
              </a>
            )}
          </div>
        )}
      </div>
    </dialog>
  )
}
