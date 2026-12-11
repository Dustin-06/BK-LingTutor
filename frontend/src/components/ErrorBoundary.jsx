import { Component } from 'react'

export default class ErrorBoundary extends Component {
  constructor(props) {
    super(props)
    this.state = { error: null }
  }

  static getDerivedStateFromError(error) {
    return { error }
  }

  render() {
    if (this.state.error) {
      return (
        <div className="mx-auto my-8 max-w-xl rounded-2xl border border-rose-200 bg-white p-6 shadow-xs">
          <h2 className="text-lg font-semibold text-rose-800">Không thể hiển thị nội dung trang này</h2>
          <p className="mt-2 text-sm text-slate-600">
            {this.state.error?.message || 'Đã xảy ra lỗi ngoài ý muốn khi xử lý dữ liệu từ máy chủ.'}
          </p>
          <div className="mt-4 flex flex-wrap gap-2">
            <button
              type="button"
              onClick={() => this.setState({ error: null })}
              className="button button-primary"
            >
              Thử lại
            </button>
            <button
              type="button"
              onClick={() => window.location.assign('/')}
              className="button button-secondary"
            >
              Về trang chính
            </button>
          </div>
        </div>
      )
    }

    return this.props.children
  }
}
