import { createContext, useContext, useEffect, useRef, useState } from 'react'
import { authApi } from '../lib/api'

const ROLE_STORAGE_KEY = 'bklingtutor_active_role'
const AuthContext = createContext(null)

function readStoredRole() {
  try {
    return window.localStorage.getItem(ROLE_STORAGE_KEY)
  } catch {
    return null
  }
}

function writeStoredRole(role) {
  try {
    if (!role) window.localStorage.removeItem(ROLE_STORAGE_KEY)
    else window.localStorage.setItem(ROLE_STORAGE_KEY, role)
  } catch {
    // Ignore storage unavailability
  }
}

export function AuthProvider({ children }) {
  const [user, setUser] = useState(null)
  const [activeRole, setActiveRole] = useState('student')
  const [booting, setBooting] = useState(true)
  const authVersionRef = useRef(0)
  const bootAbortRef = useRef(null)

  useEffect(() => {
    const version = authVersionRef.current
    const controller = new AbortController()
    bootAbortRef.current = controller
    const savedRole = readStoredRole()

    authApi
      .me(controller.signal)
      .then((data) => {
        if (controller.signal.aborted || version !== authVersionRef.current) return
        const nextUser = data?.user ?? null
        setUser(nextUser)
        if (nextUser) {
          const validRole = nextUser.roles.includes(savedRole) ? savedRole : nextUser.defaultRole
          setActiveRole(validRole)
          writeStoredRole(validRole)
        }
      })
      .catch(() => {
        if (controller.signal.aborted || version !== authVersionRef.current) return
        writeStoredRole(null)
        setUser(null)
      })
      .finally(() => {
        if (!controller.signal.aborted && version === authVersionRef.current) {
          setBooting(false)
        }
      })

    return () => {
      controller.abort()
    }
  }, [])

  async function login(email, password) {
    authVersionRef.current += 1
    bootAbortRef.current?.abort()
    const requestVersion = authVersionRef.current
    const data = await authApi.login({ email, password })
    if (requestVersion !== authVersionRef.current) return null
    const loggedInUser = data.user
    const nextRole = loggedInUser.defaultRole
    setUser(loggedInUser)
    setActiveRole(nextRole)
    setBooting(false)
    writeStoredRole(nextRole)
    return loggedInUser
  }

  function switchRole(role) {
    if (!user?.roles.includes(role)) return
    setActiveRole(role)
    writeStoredRole(role)
  }

  async function logout() {
    await authApi.logout()
    authVersionRef.current += 1
    bootAbortRef.current?.abort()
    setUser(null)
    setActiveRole('student')
    setBooting(false)
    writeStoredRole(null)
  }

  return (
    <AuthContext.Provider value={{ user, activeRole, booting, login, switchRole, logout }}>
      {children}
    </AuthContext.Provider>
  )
}

export function useAuth() {
  const context = useContext(AuthContext)
  if (!context) {
    throw new Error('useAuth phải được dùng bên trong AuthProvider.')
  }
  return context
}
