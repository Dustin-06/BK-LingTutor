import { StrictMode, useEffect, useRef } from 'react'
import { createRoot } from 'react-dom/client'
import { BrowserRouter, Navigate, Route, Routes, useLocation } from 'react-router-dom'
import AnalyticsPage from './AnalyticsPage'
import PackagesPage from './PackagesPage'
import AppShell from './components/AppShell'
import ErrorBoundary from './components/ErrorBoundary'
import { AuthProvider, useAuth } from './context/AuthContext'
import LoginPage from './pages/LoginPage'
import SchedulePage from './pages/SchedulePage'
import StudentPackagesPage from './pages/StudentPackagesPage'
import StudentRoadmapsPage from './pages/StudentRoadmapsPage'
import StudentTutorDetailPage from './pages/StudentTutorDetailPage'
import StudentTutorsPage from './pages/StudentTutorsPage'
import '@fontsource/be-vietnam-pro/400.css'
import '@fontsource/be-vietnam-pro/500.css'
import '@fontsource/be-vietnam-pro/600.css'
import '@fontsource/be-vietnam-pro/700.css'
import './styles.css'

function homePathForRole(role) {
  if (role === 'admin') return '/analytics'
  if (role === 'tutor') return '/packages'
  return '/tutors'
}

function HomeRedirect() {
  const { user, activeRole, booting } = useAuth()
  if (booting) {
    return (
      <div className="flex min-h-screen items-center justify-center bg-slate-100 text-sm text-slate-600">
        Đang khởi tạo phiên đăng nhập…
      </div>
    )
  }
  if (!user) return <Navigate to="/login" replace />
  return <Navigate to={homePathForRole(activeRole)} replace />
}

function ProtectedLayout({ children, allowedRoles = [] }) {
  const { pathname } = useLocation()
  const { user, activeRole, booting, switchRole } = useAuth()
  const syncedPath = useRef(null)
  const currentAllowed = !allowedRoles.length || allowedRoles.includes(activeRole)
  const fallbackRole = !currentAllowed
    ? (allowedRoles.find((role) => user?.roles.includes(role)) ?? '')
    : ''
  const shouldSwitch = Boolean(fallbackRole && syncedPath.current !== pathname)

  useEffect(() => {
    if (booting || !user || syncedPath.current === pathname) return
    // Sync a deep link once. The header can switch roles while its next route loads.
    syncedPath.current = pathname
    if (fallbackRole && activeRole !== fallbackRole) switchRole(fallbackRole)
  }, [activeRole, booting, fallbackRole, pathname, switchRole, user])

  if (booting || shouldSwitch) {
    return (
      <div className="flex min-h-screen items-center justify-center bg-slate-100 text-sm text-slate-600">
        Đang kiểm tra tài khoản…
      </div>
    )
  }
  if (!user) return <Navigate to="/login" replace />
  if (allowedRoles.length > 0 && !allowedRoles.some((role) => user.roles.includes(role))) {
    return <Navigate to={homePathForRole(user.defaultRole)} replace />
  }
  return (
    <AppShell>
      <ErrorBoundary key={pathname}>{children}</ErrorBoundary>
    </AppShell>
  )
}

createRoot(document.getElementById('root')).render(
  <StrictMode>
    <ErrorBoundary>
      <BrowserRouter>
        <AuthProvider>
          <Routes>
            <Route path="/login" element={<LoginPage />} />
            <Route path="/" element={<HomeRedirect />} />
            <Route path="/tutors" element={<ProtectedLayout allowedRoles={['student', 'tutor']}><StudentTutorsPage /></ProtectedLayout>} />
            <Route path="/tutors/:tutorId" element={<ProtectedLayout allowedRoles={['student', 'tutor']}><StudentTutorDetailPage /></ProtectedLayout>} />
            <Route path="/student/packages" element={<ProtectedLayout allowedRoles={['student']}><StudentPackagesPage /></ProtectedLayout>} />
            <Route path="/schedule" element={<ProtectedLayout allowedRoles={['student', 'tutor']}><SchedulePage /></ProtectedLayout>} />
            <Route path="/roadmaps" element={<ProtectedLayout allowedRoles={['student', 'tutor']}><StudentRoadmapsPage /></ProtectedLayout>} />
            <Route path="/packages" element={<ProtectedLayout allowedRoles={['tutor', 'admin']}><PackagesPage /></ProtectedLayout>} />
            <Route path="/analytics" element={<ProtectedLayout allowedRoles={['tutor', 'admin']}><AnalyticsPage /></ProtectedLayout>} />
            <Route path="*" element={<HomeRedirect />} />
          </Routes>
        </AuthProvider>
      </BrowserRouter>
    </ErrorBoundary>
  </StrictMode>,
)
