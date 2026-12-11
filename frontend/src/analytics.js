
export function createInitialAnalyticsFilters() {
  const today = new Date()
  const thirtyDaysAgo = new Date(today)
  thirtyDaysAgo.setDate(today.getDate() - 30)

  const toLocalDate = (date) => {
    const year = date.getFullYear()
    const month = String(date.getMonth() + 1).padStart(2, '0')
    const day = String(date.getDate()).padStart(2, '0')
    return `${year}-${month}-${day}`
  }

  return {
    fromDate: toLocalDate(thirtyDaysAgo),
    toDate: toLocalDate(today),
    languageId: '',
    minRevenue: '',
    minPackages: '',
  }
}

export function analyticsApi(fetcher = fetch) {
  async function request(path, options) {
    const response = await fetcher(path, options)
    const body = await response.json().catch(() => null)

    if (!response.ok) {
      const message =
        body?.error?.message ?? body?.message ?? body?.error

      throw new Error(
        typeof message === 'string' && message
          ? message
          : `Yêu cầu thất bại (HTTP ${response.status}).`,
      )
    }

    return body?.data
  }

  return {
    async lookups(signal) {
      const data = await request('/api/lookups', { signal })

      if (!Array.isArray(data?.languages)) {
        throw new Error('Danh mục ngôn ngữ trả về sai định dạng.')
      }

      return data.languages
    },

    async tutorRevenue(filters, signal) {
      if (!filters.fromDate || !filters.toDate) {
        throw new Error('Vui lòng chọn đầy đủ ngày bắt đầu và ngày kết thúc.')
      }

      if (filters.fromDate > filters.toDate) {
        throw new Error('Ngày bắt đầu không được lớn hơn ngày kết thúc.')
      }

      for (const value of [filters.minRevenue, filters.minPackages]) {
        if (value !== '' && (!/^\d+$/.test(String(value)))) {
          throw new Error('Các điều kiện tối thiểu phải là số nguyên không âm.')
        }
      }

     const params = new URLSearchParams({
  fromDate: filters.fromDate,
  toDate: filters.toDate,
})

if (filters.languageId) {
  params.set('languageId', filters.languageId)
}

if (filters.minRevenue !== '') {
  params.set('minRevenue', filters.minRevenue)
}

if (filters.minPackages !== '') {
  params.set('minPackages', filters.minPackages)
}

      const data = await request(
        `/api/analytics/tutor-revenue?${params}`,
        { signal },
      )

      if (!Array.isArray(data)) {
        throw new Error('Dữ liệu thống kê trả về sai định dạng.')
      }

      return data
    },
  }
}
