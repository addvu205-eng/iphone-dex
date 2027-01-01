import UIKit
import WebKit

@MainActor enum PageScript {
    /// Trang không thấy và không gọi được script của app ở đây.
    static let world: WKContentWorld = {
        let configuration = WKContentWorld.Configuration()
        configuration.jsHandleCreationEnabled = true
        configuration.allowAccessingClosedShadowRoots = true
        return WKContentWorld(configuration: configuration)
    }()
    /// Cỡ màn hình rời tính theo CSS px, báo cho trang qua `site.js`.
    static var screen = CGSize(width: 1440, height: 810)
    private static let router = Router()

    /// Giữ `applicationNameForUserAgent` mặc định để `accounts.google.com` luôn dùng UA gốc (FR-022); `WebTab` đặt UA desktop cho trang khác.
    /// Kho cookie mặc định nằm trên đĩa nên giữ được đăng nhập.
    /// `onPhone`: trang mở riêng trên iPhone, chạm trực tiếp nên dùng bản di động và không chèn gì vào trang.
    static func makeConfiguration(onPhone: Bool = false) -> WKWebViewConfiguration {
        let configuration = WKWebViewConfiguration()
        if onPhone {
            configuration.defaultWebpagePreferences.preferredContentMode = .mobile
            configuration.allowsInlineMediaPlayback = true
            configuration.preferences.isElementFullscreenEnabled = true
            return configuration
        }
        configuration.defaultWebpagePreferences.preferredContentMode = .desktop
        // Không có hai dòng này thì video tự mở trình phát trên iPhone
        configuration.allowsInlineMediaPlayback = true
        configuration.mediaTypesRequiringUserActionForPlayback = []
        let content = configuration.userContentController
        addScripts(to: content, viewport: desktopViewport())
        content.add(router, contentWorld: world, name: "dexFocus")
        content.add(router, contentWorld: world, name: "dexFullscreen")
        return configuration
    }

    /// Chỉ khai hệ số phóng thì WebKit xếp trang rộng đúng bằng cửa sổ chia hệ số, vừa khít ở mọi cỡ cửa sổ.
    /// `pageZoom` thì không: trang vẫn xếp theo cả bề rộng cửa sổ rồi mới phóng, nên tràn mất bên phải.
    /// `zoom`: cỡ trang người dùng chọn. WebKit chỉ cho phóng tới 5.
    static func desktopViewport(zoom: Double = 1) -> String { "initial-scale=\(min(5, Double(Desk.unit) * zoom)), shrink-to-fit=no" }
    static let phoneViewport = "width=device-width"

    /// Script đã nạp không đổi được, nên cỡ giao diện đổi thì nạp lại cho các trang tải sau.
    static func addScripts(to content: WKUserContentController, viewport: String) {
        content.removeAllUserScripts()
        let size = "{ width: \(Int(screen.width)), height: \(Int(screen.height)) }"
        content.addUserScript(WKUserScript(
            source: source("site").replacingOccurrences(of: "__SCREEN__", with: size), injectionTime: .atDocumentStart, forMainFrameOnly: false, in: .page))
        content.addUserScript(WKUserScript(
            source: source("page").replacingOccurrences(of: "__VIEWPORT__", with: viewport), injectionTime: .atDocumentStart, forMainFrameOnly: false, in: world))
    }

    private static func source(_ name: String) -> String {
        // File nằm trong app: thiếu là lỗi build, không phải lỗi lúc chạy
        try! String(contentsOf: Bundle.main.url(forResource: name, withExtension: "js")!, encoding: .utf8)
    }

    /// Cửa sổ bật lên dùng chung cấu hình với trang mẹ, nên tìm đúng trang theo web view gửi tin.
    private final class Router: NSObject, WKScriptMessageHandler {
        func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
            guard let tab = message.webView?.navigationDelegate as? WebTab, let body = message.body as? [String: Any] else { return }
            tab.received(message.name, body, from: message.frameInfo)
        }
    }
}
