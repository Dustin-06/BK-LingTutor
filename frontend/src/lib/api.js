function isPlainObject(value) {
  return Boolean(value) && typeof value === 'object' && !Array.isArray(value)
}

function assertArray(value, label) {
  if (!Array.isArray(value)) {
    throw new Error(`${label} trả về sai định dạng.`)
  }
  return value
}

function assertObject(value, label) {
  if (!isPlainObject(value)) {
    throw new Error(`${label} trả về sai định dạng.`)
  }
  return value
}

export async function requestJson(path, options) {
  const response = await fetch(path, {
    credentials: 'same-origin',
    ...options,
    headers: {
      ...(options?.body ? { 'Content-Type': 'application/json' } : {}),
      ...options?.headers,
    },
  })

  let body
  try {
    body = await response.json()
  } catch {
    body = null
  }

  if (!response.ok) {
    const message = body?.error?.message ?? body?.message ?? body?.error
    const error = new Error(
      typeof message === 'string' && message ? message : `Yêu cầu thất bại (HTTP ${response.status}).`,
    )
    error.status = response.status
    error.code = body?.error?.code ?? 'HTTP_ERROR'
    throw error
  }

  if (!isPlainObject(body) || !Object.hasOwn(body, 'data')) {
    throw new Error('Phản hồi từ máy chủ không đúng định dạng JSON.')
  }

  return body.data
}

export const authApi = {
  async demoAccounts(signal) {
    const data = await requestJson('/api/auth/demo-accounts', { signal })
    return assertArray(data, 'Danh sách tài khoản mẫu')
  },
  async login(credentials) {
    const data = assertObject(
      await requestJson('/api/auth/login', {
        method: 'POST',
        body: JSON.stringify(credentials),
      }),
      'Thông tin đăng nhập',
    )
    assertObject(data.user, 'Thông tin người dùng')
    return data
  },
  async logout() {
    return requestJson('/api/auth/logout', { method: 'POST' })
  },
  async me(signal) {
    const data = assertObject(await requestJson('/api/auth/me', { signal }), 'Phiên đăng nhập')
    assertObject(data.user, 'Thông tin người dùng')
    return data
  },
}

export const portalApi = {
  async lookups(signal) {
    const data = assertObject(await requestJson('/api/lookups', { signal }), 'Danh mục hệ thống')
    assertArray(data.tutors, 'Danh sách gia sư')
    assertArray(data.languages, 'Danh sách ngôn ngữ')
    return data
  },
  async tutors(filters = {}, signal) {
    const params = new URLSearchParams()
    if (filters.q) params.set('q', filters.q)
    if (filters.languageId) params.set('languageId', filters.languageId)
    if (filters.sortBy) params.set('sortBy', filters.sortBy)
    const qs = params.toString()
    const data = await requestJson(`/api/tutors${qs ? `?${qs}` : ''}`, { signal })
    return assertArray(data, 'Danh sách gia sư')
  },
  async tutorDetail(tutorId, signal) {
    const data = assertObject(
      await requestJson(`/api/tutors/${encodeURIComponent(tutorId)}`, { signal }),
      'Hồ sơ gia sư',
    )
    assertObject(data.tutor, 'Thông tin gia sư')
    assertArray(data.tutor.NgonNguGiangDay, 'Ngôn ngữ giảng dạy')
    assertArray(data.certificates, 'Chứng chỉ')
    assertArray(data.packages, 'Gói chào bán')
    assertArray(data.availableSlots, 'Khung giờ trống')
    assertArray(data.reviews, 'Nhận xét')
    assertArray(data.purchasedPackages ?? [], 'Gói đã mua')
    return data
  },
  async studentPackages(signal) {
    const data = await requestJson('/api/student/packages', { signal })
    return assertArray(data, 'Danh sách gói đã mua')
  },
  confirmPayment(payload) {
    return requestJson('/api/payments/confirm', {
      method: 'POST',
      body: JSON.stringify(payload),
    })
  },
  async schedule({ role = 'all', status = '' }, signal) {
    const params = new URLSearchParams({ role })
    if (status) params.set('status', status)
    const data = assertObject(await requestJson(`/api/schedule?${params}`, { signal }), 'Dữ liệu lịch học')
    assertArray(data.lessons, 'Danh sách buổi học')
    assertObject(data.availableSlotsByTutor ?? {}, 'Khung giờ trống theo gia sư')
    return data
  },
  buyPackage(packageId, requestId) {
    return requestJson('/api/student/packages', {
      method: 'POST',
      body: JSON.stringify({ packageId, requestId }),
    })
  },
  bookLesson(payload) {
    return requestJson('/api/schedule/book', { method: 'POST', body: JSON.stringify(payload) })
  },
  publishAvailability(startsAt) {
    return requestJson('/api/schedule/availability', {
      method: 'POST',
      body: JSON.stringify({ startsAt }),
    })
  },
  reviewLesson(lessonId, payload) {
    return requestJson(`/api/schedule/${encodeURIComponent(lessonId)}/review`, {
      method: 'POST',
      body: JSON.stringify(payload),
    })
  },
  requestReschedule(lessonId, payload) {
    return requestJson(`/api/schedule/${encodeURIComponent(lessonId)}/reschedule`, {
      method: 'POST',
      body: JSON.stringify(payload),
    })
  },
  reviewReschedule(lessonId, payload) {
    return requestJson(`/api/schedule/${encodeURIComponent(lessonId)}/reschedule-review`, {
      method: 'POST',
      body: JSON.stringify(payload),
    })
  },
  cancelLesson(lessonId, payload) {
    return requestJson(`/api/schedule/${encodeURIComponent(lessonId)}/cancel`, {
      method: 'POST',
      body: JSON.stringify(payload),
    })
  },
  async roadmaps({ role = '' }, signal) {
    const params = new URLSearchParams()
    if (role) params.set('role', role)
    const qs = params.toString()
    const data = await requestJson(`/api/student/roadmaps${qs ? `?${qs}` : ''}`, { signal })
    return assertArray(data, 'Danh sách lộ trình')
  },
}
