import { useState } from 'react'
import { Link, NavLink, useNavigate } from 'react-router-dom'
import { BRAND } from '../config/brand'
import { useAuth } from '../context/AuthContext'
import InitialsAvatar from './InitialsAvatar'

const STUDENT_NAV = [
  { to: '/tutors', label: 'Tìm gia sư' },
  { to: '/student/packages', label: 'Gói đã mua' },
  { to: '/schedule', label: 'Lịch học' },
  { to: '/roadmaps', label: 'Lộ trình' },
]

const TUTOR_NAV = [
  { to: '/packages', label: 'Gói chào bán' },
  { to: '/schedule', label: 'Lịch dạy' },
  { to: '/roadmaps', label: 'Học viên & Lộ trình' },
  { to: '/analytics', label: 'Thu nhập & Tiến độ' },
]

const ADMIN_NAV = [
  { to: '/analytics', label: 'Thống kê' },
  { to: '/packages', label: 'Gói chào bán' },
]

export default function AppShell({ children }) {
  const { user, activeRole, switchRole, logout } = useAuth()
  const navigate = useNavigate()
  const [loggingOut, setLoggingOut] = useState(false)
  const [logoutError, setLogoutError] = useState('')
  const isAdmin = activeRole === 'admin'
  const isTutor = activeRole === 'tutor'
  const nav = isAdmin ? ADMIN_NAV : (isTutor ? TUTOR_NAV : STUDENT_NAV)
  const roleLabel = isAdmin ? 'Quản trị viên' : (isTutor ? 'Gia sư' : 'Học viên')

  function switchActiveRole(event) {
    const nextRole = event.target.value
    switchRole(nextRole)
    navigate(nextRole === 'admin' ? '/analytics' : (nextRole === 'tutor' ? '/packages' : '/tutors'))
  }

  async function handleLogout() {
    setLoggingOut(true)
    setLogoutError('')
    try {
      await logout()
      navigate('/login', { replace: true })
    } catch {
      setLogoutError('Chưa xác nhận được việc đăng xuất. Vui lòng thử lại.')
    } finally {
      setLoggingOut(false)
    }
  }

  return (
    <div className="min-h-screen">
      <header className="border-b border-slate-200 bg-white">
        <div className="app-shell-header">
          <Link className="flex items-center gap-2.5 font-bold text-slate-950" to={nav[0].to}>
            <span className="brand-mark" aria-hidden="true">BK</span>
            <span>{BRAND.appName}</span>
          </Link>
          <nav aria-label="Điều hướng chính" className="app-shell-nav">
            {nav.map(({ to, label }) => (
              <NavLink key={to} to={to} className={({ isActive }) => isActive ? 'nav-link nav-link-active' : 'nav-link'}>
                {label}
              </NavLink>
            ))}
          </nav>
          <div className="flex items-center gap-3 justify-self-end">
            {user.roles.length > 1 ? (
              <select aria-label="Vai trò làm việc" className="role-select" value={activeRole} onChange={switchActiveRole}>
                <option value="student">Học viên</option>
                <option value="tutor">Gia sư</option>
              </select>
            ) : (
              <span className="text-xs font-medium text-slate-600">{roleLabel}</span>
            )}
            <InitialsAvatar name={user.fullName} userId={user.userId} size="sm" />
            <button className="row-action whitespace-nowrap" type="button" disabled={loggingOut} onClick={handleLogout}>
              {loggingOut ? 'Đang đăng xuất…' : 'Đăng xuất'}
            </button>
          </div>
        </div>
      </header>
      <main className="app-shell-content">
        {logoutError && <div role="alert" className="notice-error mb-4">{logoutError}</div>}
        {children}
      </main>
    </div>
  )
}
