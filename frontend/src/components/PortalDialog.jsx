import { useEffect, useId, useRef } from 'react'

export default function PortalDialog({ title, subtitle, onClose, busy, children, wide = false }) {
  const ref = useRef(null)
  const titleId = useId()

  useEffect(() => {
    const dialog = ref.current
    if (dialog && !dialog.open) dialog.showModal()
    return () => { if (dialog?.open) dialog.close() }
  }, [])

  return (
    <dialog
      ref={ref}
      aria-labelledby={titleId}
      className={`card m-auto max-h-[90vh] w-[calc(100%-2rem)] p-0 backdrop:bg-slate-950/35 ${wide ? 'max-w-4xl' : 'max-w-2xl'}`}
      onCancel={(event) => { event.preventDefault(); if (!busy) onClose() }}
    >
      <header className="border-b border-slate-200 px-6 py-5">
        <h2 id={titleId} className="text-2xl font-bold">{title}</h2>
        {subtitle && <p className="mt-1 text-sm text-slate-600">{subtitle}</p>}
      </header>
      <div className="p-6">{children}</div>
    </dialog>
  )
}
