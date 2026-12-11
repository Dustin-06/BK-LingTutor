import { useEffect, useRef, useState } from 'react'
import { useNavigate } from 'react-router-dom'
import InitialsAvatar from '../components/InitialsAvatar'
import { BRAND } from '../config/brand'
import { useAuth } from '../context/AuthContext'
import { authApi } from '../lib/api'

const FEATURED_IDS = ['ADMIN', 'ND001', 'ND002', 'ND006']

function homePathForRole(role) {
  if (role === 'admin') return '/analytics'
  if (role === 'tutor') return '/packages'
  return '/tutors'
}

function roleSummary(account) {
  if (account.isAdmin) return 'Quản trị viên'
  if (account.isStudent && account.isTutor) return 'Học viên & Gia sư'
  if (account.isTutor) return 'Gia sư'
  if (account.isStudent) return 'Học viên'
  return 'Chưa phân vai trò'
}

export default function LoginPage() {
  const { user, activeRole, booting, login } = useAuth()
  const navigate = useNavigate()
  const [accounts, setAccounts] = useState([])
  const [loadingAccounts, setLoadingAccounts] = useState(true)
  const [accountsError, setAccountsError] = useState('')
  const [email, setEmail] = useState('')
  const [password, setPassword] = useState('')
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState('')
  const emailTouchedRef = useRef(false)

  useEffect(() => {
    if (user) {
      navigate(homePathForRole(activeRole), { replace: true })
    }
  }, [user, activeRole, navigate])

  useEffect(() => {
    const controller = new AbortController()
    authApi
      .demoAccounts(controller.signal)
      .then((list) => {
        if (controller.signal.aborted) return
        setAccounts(list)
        setAccountsError('')
        const firstActive = list.find((item) => item.userId === 'ND001') ?? list[0]
        if (!emailTouchedRef.current && firstActive?.email) {
          setEmail((prev) => (prev ? prev : firstActive.email))
        }
      })
      .catch((failure) => {
        if (!controller.signal.aborted) {
          setAccounts([])
          setAccountsError(failure.message)
        }
      })
      .finally(() => {
        if (!controller.signal.aborted) setLoadingAccounts(false)
      })
    return () => controller.abort()
  }, [])

  async function submitCredentials(targetEmail, targetPassword) {
    if (booting || busy) return
    setBusy(true)
    setError('')
    try {
      const signedIn = await login(targetEmail, targetPassword)
      if (signedIn) {
        navigate(homePathForRole(signedIn.defaultRole), { replace: true })
      }
    } catch (failure) {
      setError(failure.message)
    } finally {
      setBusy(false)
    }
  }

  function handleFormSubmit(event) {
    event.preventDefault()
    submitCredentials(email, password)
  }

  function handleQuickAccount(account) {
    emailTouchedRef.current = true
    setEmail(account.email)
    submitCredentials(account.email, password)
  }

  const featuredAccounts = FEATURED_IDS.map((id) => accounts.find((acc) => acc.userId === id)).filter(Boolean)
  const formDisabled = booting || busy

  return (
    <div className="min-h-screen bg-slate-100 px-4 py-8 sm:px-6 lg:py-12">
      <div className="mx-auto grid max-w-[1104px] gap-6 lg:grid-cols-12 lg:items-start">
        <section className="card p-6 sm:p-8 lg:col-span-6">
          <div className="flex items-center gap-3">
            <span aria-hidden="true" className="brand-mark">BK</span>
            <div>
              <h1 className="page-heading">{BRAND.appName}</h1>
              <p className="text-xs text-slate-500">{BRAND.subtitle}</p>
            </div>
          </div>

          <p className="mt-4 text-sm leading-relaxed text-slate-600">
            Đăng nhập demo bằng email tài khoản của bạn. Mỗi người dùng có thể đảm nhiệm vai trò Học viên, Gia sư hoặc cả hai.
          </p>

          <form onSubmit={handleFormSubmit} className="mt-6 space-y-4">
            <label className="field">
              <span>Email đăng nhập</span>
              <input
                type="email"
                required
                value={email}
                onChange={(event) => {
                  emailTouchedRef.current = true
                  setEmail(event.target.value)
                }}
                placeholder="ten@example.com"
                disabled={formDisabled}
              />
            </label>

            <label className="field">
              <span>Mật khẩu demo hệ thống</span>
              <input
                type="password"
                required
                value={password}
                onChange={(event) => setPassword(event.target.value)}
                disabled={formDisabled}
              />
              <p className="text-xs text-slate-500">
                Dùng mật khẩu bạn đặt trong <code>DEMO_LOGIN_PASSWORD</code>.
              </p>
            </label>

            {error && (
              <div role="alert" className="notice-error">
                {error}
              </div>
            )}

            <button type="submit" disabled={formDisabled} className="button button-primary w-full py-2.5">
              {booting ? 'Đang kiểm tra phiên đăng nhập…' : busy ? 'Đang xác thực…' : 'Đăng nhập'}
            </button>
          </form>
        </section>

        <section className="card space-y-5 p-6 sm:p-8 lg:col-span-6">
          <div>
            <h2 className="text-lg font-semibold text-slate-950">Đăng nhập nhanh theo tài khoản mẫu</h2>
            <p className="mt-1 text-sm text-slate-600">
              Chọn nhanh tài khoản Quản trị viên, Học viên hoặc Gia sư.
            </p>
          </div>

          {loadingAccounts && <p className="text-sm text-slate-500">Đang tải danh sách tài khoản…</p>}

          {accountsError && <div className="notice-error">{accountsError}</div>}

          {!loadingAccounts && !accountsError && accounts.length === 0 && (
            <p className="text-sm text-slate-500">Không có tài khoản mẫu nào khả dụng.</p>
          )}

          {!loadingAccounts && !accountsError && accounts.length > 0 && (
            <>
              <div className="grid gap-3 sm:grid-cols-2">
                {featuredAccounts.map((acc) => (
                    <button
                      key={acc.userId}
                      type="button"
                      disabled={formDisabled}
                      onClick={() => handleQuickAccount(acc)}
                      className="flex items-start gap-3 rounded-lg border border-slate-200 bg-white p-3 text-left transition hover:border-blue-300 hover:bg-blue-50/40"
                    >
                      <InitialsAvatar name={acc.fullName} userId={acc.userId} size="sm" />
                      <div className="min-w-0 flex-1">
                        <div className="flex items-center justify-between gap-1">
                          <span className="truncate text-sm font-semibold text-slate-950">{acc.fullName}</span>
                          <span className="shrink-0 rounded bg-slate-100 px-1.5 py-0.5 text-[11px] font-medium text-slate-600">
                            {acc.userId}
                          </span>
                        </div>
                        <p className="mt-0.5 truncate text-xs text-slate-500">{acc.email}</p>
                        <span className="mt-1.5 inline-block rounded-md bg-blue-50 px-2 py-0.5 text-[11px] font-medium text-blue-700">
                          {roleSummary(acc)}
                        </span>
                      </div>
                    </button>
                ))}
              </div>

              <label className="field pt-2">
                <span>Hoặc chọn tài khoản khác ({accounts.length} tài khoản)</span>
                <select
                  value={accounts.some((acc) => acc.email === email) ? email : ''}
                  disabled={formDisabled}
                  onChange={(event) => {
                    emailTouchedRef.current = true
                    setEmail(event.target.value)
                    setError('')
                  }}
                >
                  <option value="">-- Chọn tài khoản --</option>
                  {accounts.map((acc) => (
                    <option key={acc.userId} value={acc.email}>
                      {acc.userId} — {acc.fullName} ({roleSummary(acc)})
                    </option>
                  ))}
                </select>
              </label>
            </>
          )}
        </section>
      </div>
    </div>
  )
}
