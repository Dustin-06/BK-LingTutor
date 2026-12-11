export class ApiError extends Error {
  constructor(status, code, message) {
    super(message);
    this.status = status;
    this.code = code;
  }
}

export function badInput(message) {
  throw new ApiError(400, 'INVALID_INPUT', message);
}

const ASCII_ID_RE = /^[\x21-\x7E]{1,20}$/;

export function asciiIdentifier(value, name, optional = false) {
  if (optional && (value === undefined || value === null)) {
    return null;
  }
  if (typeof value !== 'string') {
    badInput(`${name} phải là chuỗi ASCII không khoảng trắng dài từ 1 đến 20 ký tự.`);
  }
  const trimmed = value.trim();
  if (optional && trimmed === '') return null;
  if (!ASCII_ID_RE.test(trimmed)) {
    badInput(`${name} phải là chuỗi ASCII không khoảng trắng dài từ 1 đến 20 ký tự.`);
  }
  return trimmed;
}
