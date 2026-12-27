import WebKit

@MainActor
final class WebTab: NSObject, WKNavigationDelegate, WKUIDelegate {
    enum Decision { case allow, cancel, load }

    let webView = WKWebView(frame: .zero, configuration: PageScript.makeConfiguration())
    /// Tên miền thật của trang đang hiện, lấy từ `webView.url`.
    private(set) var host: String?
    var onChange: (() -> Void)?
    var onError: ((_ message: String, _ url: URL?) -> Void)?
    /// Lần tải do app gọi, gồm cả các chuyển hướng của nó.
    private var isAppLoad = false

    override init() {
        super.init()
        webView.navigationDelegate = self
        webView.uiDelegate = self
    }

    func load(_ request: URLRequest) {
        isAppLoad = true
        webView.load(request)
    }

    /// Trang tự sang tên miền khác thì iOS có thể mở app YouTube hay Gmail thay cho trang.
    /// `load` không làm vậy, nên hủy rồi tải lại bằng `load`.
    static func decide(
        url: URL?, method: String?, isMainFrame: Bool, type: WKNavigationType, from host: String?, isAppLoad: Bool
    ) -> Decision {
        guard let url, let scheme = url.scheme?.lowercased() else { return .cancel }
        switch scheme {
        case "about": return .allow
        case "blob", "data": return isMainFrame ? .cancel : .allow
        case "http", "https": break
        default: return .cancel
        }
        let leavesSite = isMainFrame && method == "GET" && type != .backForward && url.host() != host
        return leavesSite && !isAppLoad ? .load : .allow
    }

    func webView(
        _ webView: WKWebView, decidePolicyFor action: WKNavigationAction,
        decisionHandler: @escaping @MainActor @Sendable (WKNavigationActionPolicy) -> Void
    ) {
        let decision = Self.decide(
            url: action.request.url, method: action.request.httpMethod,
            isMainFrame: action.targetFrame?.isMainFrame ?? true,  // nil: trang xin mở cửa sổ mới
            type: action.navigationType, from: host, isAppLoad: isAppLoad)
        decisionHandler(decision == .allow ? .allow : .cancel)
        if decision == .load { load(action.request) }
    }

    /// shortcut: cửa sổ mới mở ngay trong trang này, mất `window.opener`; làm popup thật ở T026.
    func webView(
        _ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
        for action: WKNavigationAction, windowFeatures: WKWindowFeatures
    ) -> WKWebView? {
        if action.request.url?.host() != nil { load(action.request) }
        return nil
    }

    func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) {
        isAppLoad = false
        host = webView.url?.host()
        onChange?()
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: any Error) {
        let error = error as NSError
        // Do chính app hoặc trang hủy (102: chính sách điều hướng), không phải lỗi
        if error.code == NSURLErrorCancelled || (error.domain == "WebKitErrorDomain" && error.code == 102) { return }
        isAppLoad = false
        onError?(error.localizedDescription, error.userInfo[NSURLErrorFailingURLErrorKey] as? URL)
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        onError?("Trang đã dừng.", webView.url)
    }
}
