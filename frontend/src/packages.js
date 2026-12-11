export const statuses = {
  DangMo: 'Đang mở',
  TamNgung: 'Tạm ngừng',
  NgungBan: 'Ngừng bán',
}

export const sortOptions = {
  TenGoi: 'Tên gói A–Z',
  GiaTang: 'Giá thấp đến cao',
  GiaGiam: 'Giá cao đến thấp',
  SoBuoiTang: 'Số buổi ít đến nhiều',
  SoBuoiGiam: 'Số buổi nhiều đến ít',
}

export const initialFilters = {
  keyword: '', languageId: '', minPrice: '', maxPrice: '', status: '', sort: 'TenGoi',
}

const maxPrice = 999_999_999_999
const maxSqlInt = 2_147_483_647

export function packagePayload(form) {
  const name = form.name.trim()
  const description = form.description?.trim() ?? ''
  const lessonCount = Number(form.lessonCount)
  const price = Number(form.price)
  const validDays = Number(form.validDays)
  if (!form.tutorId || !form.languageId) throw new Error('Chọn gia sư và ngôn ngữ.')
  if (!name || name.length > 150) throw new Error('Tên gói cần từ 1 đến 150 ký tự.')
  if (!description) throw new Error('Vui lòng nhập mô tả gói')
  if (description.length > 500) throw new Error('Mô tả tối đa 500 ký tự.')
  if (!Number.isInteger(lessonCount) || lessonCount < 1 || lessonCount > 100) {
    throw new Error('Số buổi phải là số nguyên từ 1 đến 100.')
  }
  if (!Number.isInteger(price) || price < 1 || price > maxPrice) {
    throw new Error('Học phí phải là số nguyên lớn hơn 0 và có tối đa 12 chữ số.')
  }
  if (!Number.isInteger(validDays) || validDays < lessonCount || validDays > maxSqlInt) {
    throw new Error('Số ngày sử dụng phải là số nguyên, ít nhất bằng số buổi và không vượt 2.147.483.647.')
  }
  if (!Object.hasOwn(statuses, form.status)) throw new Error('Chọn trạng thái mở bán hợp lệ.')
  return {
    tutorId: form.tutorId, languageId: form.languageId, name, description,
    lessonCount, price, validDays, status: form.status,
  }
}

export function packageApi(fetcher = fetch) {
  async function request(path, options) {
    const response = await fetcher(path, options)
    const body = await response.json().catch(() => null)
    if (!response.ok) {
      const message = body?.error?.message ?? body?.message ?? body?.error
      throw new Error(typeof message === 'string' && message ? message : `Yêu cầu thất bại (HTTP ${response.status}).`)
    }
    return body?.data
  }

  return {
    async list(filters, signal) {
      const { minPrice, maxPrice: upperPrice } = filters
      const bounds = [minPrice, upperPrice].filter((value) => value != null && value !== '')
      if (bounds.some((value) => !/^\d+$/.test(value) || Number(value) > maxPrice)) {
        throw new Error('Giá lọc phải là số nguyên không âm và có tối đa 12 chữ số.')
      }
      if (bounds.length === 2 && Number(minPrice) > Number(upperPrice)) {
        throw new Error('Giá từ phải nhỏ hơn hoặc bằng giá đến.')
      }
      const params = new URLSearchParams()
      for (const [key, value] of Object.entries(filters)) {
        if (value != null && String(value).trim() !== '') params.set(key, String(value).trim())
      }
      const data = await request(`/api/packages?${params}`, { signal })
      if (!Array.isArray(data)) throw new Error('Danh sách gói trả về sai định dạng.')
      return data
    },
    async lookups(signal) {
      const data = await request('/api/lookups', { signal })
      if (!Array.isArray(data?.tutors) || !Array.isArray(data?.languages)) {
        throw new Error('Danh mục trả về sai định dạng.')
      }
      return data
    },
    save(body, id) {
      return request(id ? `/api/packages/${encodeURIComponent(id)}` : '/api/packages', {
        method: id ? 'PUT' : 'POST',
        credentials: 'same-origin',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify(body),
      })
    },
    remove(id) {
      return request(`/api/packages/${encodeURIComponent(id)}`, {
        method: 'DELETE',
        credentials: 'same-origin',
      })
    },
  }
}
