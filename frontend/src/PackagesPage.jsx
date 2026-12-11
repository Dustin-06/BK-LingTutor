import { cloneElement, useEffect, useId, useRef, useState } from 'react'
import { useAuth } from './context/AuthContext'
import { initialFilters, packageApi, packagePayload, sortOptions, statuses } from './packages.js'

const api = packageApi()
const currency = new Intl.NumberFormat('vi-VN', { style: 'currency', currency: 'VND' })
const emptyLookups = { tutors: [], languages: [] }
const newPackage = {
  name: '', description: '', tutorId: '', languageId: '', lessonCount: '', price: '', validDays: '', status: 'DangMo',
}
const statusColors = {
  DangMo: 'bg-emerald-50 text-emerald-800',
  TamNgung: 'bg-amber-50 text-amber-900',
  NgungBan: 'bg-slate-100 text-slate-700',
}

function Field({ label, children, className = '' }) {
  const id = useId()
  return <div className={`field ${className}`}><label htmlFor={id}>{label}</label>{cloneElement(children, { id })}</div>
}

function Options({ entries }) {
  return Object.entries(entries).map(([value, label]) => <option key={value} value={value}>{label}</option>)
}

function ErrorMessage({ children }) {
  return children && <p role="alert" className="notice-error">{children}</p>
}

function PackageFilters({ filters, onApply, languages }) {
  const [draft, setDraft] = useState(filters)
  const bind = (key) => ({ value: draft[key], onChange: (event) => setDraft({ ...draft, [key]: event.target.value }) })
  return (
    <form className="grid gap-4 rounded-2xl border border-slate-200 bg-white p-5 sm:grid-cols-2 lg:grid-cols-6"
      onSubmit={(event) => { event.preventDefault(); onApply({ ...draft }) }}>
      <Field label="Từ khóa" className="sm:col-span-2">
        <input {...bind('keyword')} type="search" maxLength={150} placeholder="Tìm theo tên hoặc mô tả gói" />
      </Field>
      <Field label="Ngôn ngữ">
        <select {...bind('languageId')}>
          <option value="">Tất cả</option>
          {languages.map(({ id, name }) => <option key={id} value={id}>{name}</option>)}
        </select>
      </Field>
      <Field label="Trạng thái">
        <select {...bind('status')}><option value="">Tất cả</option><Options entries={statuses} /></select>
      </Field>
      <Field label="Giá từ (đ)">
        <input {...bind('minPrice')} type="number" min="0" max="999999999999" step="1" placeholder="0" />
      </Field>
      <Field label="Giá đến (đ)">
        <input {...bind('maxPrice')} type="number" min="0" max="999999999999" step="1" placeholder="Không giới hạn" />
      </Field>
      <Field label="Sắp xếp" className="lg:col-span-2">
        <select {...bind('sort')}><Options entries={sortOptions} /></select>
      </Field>
      <div className="flex flex-wrap items-end gap-2 lg:col-span-4 lg:justify-end">
        <button type="button" className="button button-secondary"
          onClick={() => { setDraft(initialFilters); onApply({ ...initialFilters }) }}>Đặt lại</button>
        <button type="submit" className="button button-primary">Áp dụng bộ lọc</button>
      </div>
    </form>
  )
}

function PackageTable({ packages, currentTutorId, isTutor, isAdmin, onEdit, onRemove, lookupReady }) {
  return (
    <div className="overflow-x-auto">
      <table aria-label="Danh sách gói chào bán" className="w-full min-w-[780px] text-left text-sm">
        <thead className="border-b border-slate-200 bg-slate-50 text-xs font-semibold text-slate-700">
          <tr>{['Gói chào bán', 'Gia sư', 'Ngôn ngữ', 'Số buổi', 'Học phí', 'Trạng thái', 'Thao tác'].map((heading) => (
            <th scope="col" key={heading} className="px-4 py-3 first:pl-5">{heading}</th>
          ))}</tr>
        </thead>
        <tbody className="divide-y divide-slate-100">
          {packages.map((item) => {
            const canManage = Boolean(isAdmin || (isTutor && currentTutorId && item.MaGiaSu === currentTutorId))
            return (
              <tr key={item.MaGoi} className="hover:bg-slate-50">
                <th scope="row" className="px-4 py-4 pl-5 font-semibold text-slate-950">
                  <span className="block">{item.TenGoi}</span>
                  <span className="mt-0.5 block text-xs font-normal text-slate-500">{item.MaGoi}</span>
                </th>
                <td className="px-4 py-4">{item.TenGiaSu}</td>
                <td className="px-4 py-4">{item.TenNgonNgu}</td>
                <td className="whitespace-nowrap px-4 py-4 tabular-nums">{item.SoBuoi}</td>
                <td className="whitespace-nowrap px-4 py-4 font-medium tabular-nums">{currency.format(item.TongHocPhi)}</td>
                <td className="whitespace-nowrap px-4 py-4">
                  <span className={`rounded-full px-2.5 py-1 text-xs font-semibold ${statusColors[item.TrangThaiMoBan] || ''}`}>
                    {statuses[item.TrangThaiMoBan] ?? item.TrangThaiMoBan}
                  </span>
                </td>
                <td className="whitespace-nowrap px-4 py-4">
                  {canManage ? (
                    <>
                      <button type="button" className="row-action text-teal-800" disabled={!lookupReady}
                        aria-label={`Sửa ${item.TenGoi}`} onClick={() => onEdit(item)}>Sửa</button>
                      <button type="button" className="row-action ml-1 text-red-700"
                        aria-label={`Xóa ${item.TenGoi}`} onClick={() => onRemove(item)}>Xóa</button>
                    </>
                  ) : (
                    <span className="text-xs text-slate-400">Chỉ xem</span>
                  )}
                </td>
              </tr>
            )
          })}
        </tbody>
      </table>
    </div>
  )
}

function PackageDialog({ mode, item, lookups, currentTutorId, isAdmin, onDismiss, onSuccess }) {
  const dialog = useRef(null)
  const [form, setForm] = useState(() => mode === 'edit' ? {
    name: item.TenGoi, description: item.MoTa ?? '', tutorId: item.MaGiaSu, languageId: item.MaNgonNgu,
    lessonCount: item.SoBuoi, price: item.TongHocPhi, validDays: item.SoNgaySuDung, status: item.TrangThaiMoBan,
  } : { ...newPackage, tutorId: isAdmin ? newPackage.tutorId : (currentTutorId || newPackage.tutorId) })
  const [error, setError] = useState('')
  const [busy, setBusy] = useState(false)
  const deleting = mode === 'delete'
  const title = { create: 'Thêm gói chào bán', edit: 'Sửa gói chào bán', delete: 'Xóa gói chào bán' }[mode]
  const bind = (key) => ({ value: form[key], onChange: (event) => setForm({ ...form, [key]: event.target.value }) })

  useEffect(() => {
    const modal = dialog.current
    modal.showModal()
    return () => modal.close()
  }, [])

  async function submit(event) {
    event.preventDefault()
    if (busy) return
    setBusy(true)
    setError('')
    try {
      if (deleting) await api.remove(item.MaGoi)
      else await api.save(packagePayload(form), item?.MaGoi)
      onSuccess({ create: 'Đã thêm gói.', edit: 'Đã lưu thay đổi.', delete: 'Đã xóa gói.' }[mode])
    } catch (failure) {
      setError(failure.message)
    } finally {
      setBusy(false)
    }
  }

  return (
    <dialog ref={dialog} aria-labelledby="package-dialog-title"
      onCancel={(event) => { event.preventDefault(); if (!busy) onDismiss() }}
      className="m-auto max-h-[90dvh] w-[calc(100%-2rem)] max-w-xl overflow-auto rounded-2xl border border-slate-200 bg-white p-0 shadow-xl">
      <form noValidate onSubmit={submit}>
        <div className="space-y-4 p-5 sm:p-6">
          <h2 id="package-dialog-title" className="text-xl font-semibold text-slate-950">{title}</h2>
          {deleting ? <p>Bạn muốn xóa gói <strong>{item.TenGoi}</strong> ({item.MaGoi})?</p> : (
            <fieldset disabled={busy} className="grid min-w-0 gap-4 sm:grid-cols-2">
              <Field label="Tên gói" className="sm:col-span-2"><input {...bind('name')} required maxLength={150} /></Field>
              <Field label="Gia sư"><select {...bind('tutorId')} required disabled={Boolean(currentTutorId && !isAdmin)}>
                <option value="">Chọn gia sư</option>
                {lookups.tutors.map(({ id, name }) => <option key={id} value={id}>{name}</option>)}
              </select></Field>
              <Field label="Ngôn ngữ"><select {...bind('languageId')} required>
                <option value="">Chọn ngôn ngữ</option>
                {lookups.languages.map(({ id, name }) => <option key={id} value={id}>{name}</option>)}
              </select></Field>
              <Field label="Số buổi"><input {...bind('lessonCount')} required type="number" min="1" max="100" /></Field>
              <Field label="Học phí (đ)"><input {...bind('price')} required type="number" min="1" max="999999999999" /></Field>
              <Field label="Số ngày sử dụng"><input {...bind('validDays')} required type="number" min="1" max="2147483647" /></Field>
              <Field label="Trạng thái"><select {...bind('status')}><Options entries={statuses} /></select></Field>
              <Field label="Mô tả" className="sm:col-span-2">
                <textarea {...bind('description')} required rows={3} />
              </Field>
            </fieldset>
          )}
          <ErrorMessage>{error}</ErrorMessage>
        </div>
        <div className="flex justify-end gap-2 border-t border-slate-200 bg-slate-50 px-5 py-4 sm:px-6">
          <button type="button" className="button button-secondary" onClick={onDismiss} disabled={busy}>Hủy</button>
          <button type="submit" className={`button ${deleting ? 'button-danger' : 'button-primary'}`} disabled={busy}>
            {busy ? 'Đang xử lý…' : deleting ? 'Xác nhận xóa' : 'Lưu gói'}
          </button>
        </div>
      </form>
    </dialog>
  )
}

export default function PackagesPage() {
  const { user, activeRole } = useAuth()
  const [filters, setFilters] = useState(initialFilters)
  const [list, setList] = useState({ loading: true, rows: [], error: '' })
  const [lookups, setLookups] = useState({ data: emptyLookups, ready: false, error: '' })
  const [refresh, setRefresh] = useState(0)
  const [lookupRetry, setLookupRetry] = useState(0)
  const [dialog, setDialog] = useState(null)
  const [message, setMessage] = useState('')
  const [showAllSystem, setShowAllSystem] = useState(false)

  useEffect(() => {
    const controller = new AbortController()
    setList({ loading: true, rows: [], error: '' })
    api.list(filters, controller.signal).then(
      (rows) => { if (!controller.signal.aborted) setList({ loading: false, rows, error: '' }) },
      (error) => { if (!controller.signal.aborted) setList({ loading: false, rows: [], error: error.message }) },
    )
    return () => controller.abort()
  }, [filters, refresh])

  useEffect(() => {
    const controller = new AbortController()
    setLookups({ data: emptyLookups, ready: false, error: '' })
    api.lookups(controller.signal).then(
      (data) => { if (!controller.signal.aborted) setLookups({ data, ready: true, error: '' }) },
      (error) => { if (!controller.signal.aborted) setLookups({ data: emptyLookups, ready: false, error: error.message }) },
    )
    return () => controller.abort()
  }, [lookupRetry])

  const isAdmin = Boolean(user?.isAdmin)
  const isTutor = Boolean(user?.isTutor)
  const canManagePackages = isAdmin || isTutor
  const currentTutorId = isTutor ? user.userId : ''
  const openDialog = (mode, item) => {
    if (!canManagePackages) return
    if (!isAdmin && (mode === 'edit' || mode === 'delete') && item?.MaGiaSu !== currentTutorId) return
    setMessage('')
    setDialog({ mode, item })
  }
  const isTutorScoped = Boolean(isTutor && !isAdmin && activeRole === 'tutor' && !showAllSystem)
  const visibleRows = isTutorScoped ? list.rows.filter((row) => row.MaGiaSu === user.userId) : list.rows

  return (
    <div className="space-y-5">
      <div className="flex flex-wrap items-end justify-between gap-4">
        <div>
          <h1 className="page-heading">Quản lý gói chào bán</h1>
          {(isAdmin || isTutor) && (
            <p className="mt-1 text-sm text-slate-600">
              {isAdmin
                ? 'Quản trị toàn bộ gói chào bán của các gia sư trên hệ thống.'
                : isTutorScoped
                  ? `Đang hiển thị gói của gia sư ${user.fullName} (${user.userId}).`
                  : 'Đang hiển thị toàn bộ gói trên hệ thống.'}
            </p>
          )}
        </div>
        <div className="flex flex-wrap items-center gap-3">
          {isTutor && !isAdmin && (
            <label className="inline-flex cursor-pointer items-center gap-2 rounded-xl border border-slate-200 bg-white px-3.5 py-2 text-xs font-medium text-slate-700">
              <input
                type="checkbox"
                checked={showAllSystem}
                onChange={(event) => setShowAllSystem(event.target.checked)}
                className="h-4 w-4 accent-blue-700"
              />
              <span>Xem tất cả gói hệ thống</span>
            </label>
          )}
          {canManagePackages && (
            <button type="button" className="button button-primary" disabled={!lookups.ready}
              onClick={() => openDialog('create')}>+ Thêm mới</button>
          )}
        </div>
      </div>
      {lookups.error && <div className="flex flex-wrap items-center gap-3">
        <ErrorMessage>{`Không tải được danh mục. ${lookups.error}`}</ErrorMessage>
        <button type="button" className="button button-secondary" onClick={() => setLookupRetry((value) => value + 1)}>Tải lại danh mục</button>
      </div>}
      <PackageFilters filters={initialFilters} onApply={setFilters} languages={lookups.data.languages} />
      {message && <p role="status" className="rounded-xl bg-emerald-50 px-4 py-3 text-sm font-medium text-emerald-900">{message}</p>}
      <section aria-labelledby="list-heading" aria-busy={list.loading} className="overflow-hidden rounded-2xl border border-slate-200 bg-white">
        <div className="flex flex-wrap items-center justify-between gap-2 border-b border-slate-200 px-5 py-4">
          <h2 id="list-heading" className="font-semibold text-slate-950">Danh sách gói</h2>
          {!list.loading && !list.error && <span role="status" className="text-sm text-slate-600">{visibleRows.length} gói</span>}
        </div>
        {list.loading && <p role="status" className="p-5 text-slate-600">Đang tải danh sách…</p>}
        {list.error && <div className="flex flex-wrap items-center gap-3 p-5">
          <ErrorMessage>{list.error}</ErrorMessage>
          <button type="button" className="button button-secondary" onClick={() => setRefresh((value) => value + 1)}>Tải lại danh sách</button>
        </div>}
        {!list.loading && !list.error && (visibleRows.length ? (
          <PackageTable packages={visibleRows} currentTutorId={currentTutorId} isTutor={isTutor} isAdmin={isAdmin} lookupReady={lookups.ready}
            onEdit={(item) => openDialog('edit', item)} onRemove={(item) => openDialog('delete', item)} />
        ) : <p className="p-7 text-center text-slate-600">Không tìm thấy gói phù hợp với bộ lọc.</p>)}
      </section>
      {dialog && <PackageDialog {...dialog} lookups={lookups.data} currentTutorId={currentTutorId} isAdmin={isAdmin}
        onDismiss={() => setDialog(null)}
        onSuccess={(text) => { setDialog(null); setMessage(text); setRefresh((value) => value + 1) }} />}
    </div>
  )
}
