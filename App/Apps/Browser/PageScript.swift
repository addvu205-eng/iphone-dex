import WebKit

enum PageScript {
    /// Chuỗi nhận dạng để nguyên mặc định; kho cookie mặc định nằm trên đĩa nên giữ được đăng nhập (FR-022).
    @MainActor static func makeConfiguration() -> WKWebViewConfiguration {
        let configuration = WKWebViewConfiguration()
        configuration.defaultWebpagePreferences.preferredContentMode = .desktop
        return configuration
    }
}
