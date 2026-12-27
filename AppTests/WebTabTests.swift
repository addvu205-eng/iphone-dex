import Testing
import WebKit
@testable import IphoneDex

@MainActor private func decide(
    _ url: String, method: String = "GET", main: Bool = true, type: WKNavigationType = .linkActivated, appLoad: Bool = false
) -> WebTab.Decision {
    WebTab.decide(url: URL(string: url), method: method, isMainFrame: main, type: type, from: "mail.google.com", isAppLoad: appLoad)
}

extension AppTests {
    @Test func sangTenMienKhacThiTuTaiDeKhongMoAppKhac() {
        #expect(decide("https://www.youtube.com/watch?v=1") == .load)
        #expect(decide("https://accounts.google.com/", type: .other) == .load)
        #expect(decide("https://mail.google.com/mail/u/0/") == .allow)
        #expect(decide("https://www.youtube.com/", appLoad: true) == .allow)
        #expect(decide("https://www.youtube.com/", type: .backForward) == .allow)
        // Tải lại form sẽ mất nội dung, khung con thì không mở app
        #expect(decide("https://accounts.google.com/", method: "POST", type: .formSubmitted) == .allow)
        #expect(decide("https://www.youtube.com/embed/1", main: false) == .allow)
    }

    @Test(arguments: ["tel:113", "ITMS-SERVICES://?x", "file:///etc/hosts", "youtube://x", "data:text/html,a", "blob:https://a.vn/1"])
    func chanSchemeLa(url: String) {
        #expect(decide(url) == .cancel)
        #expect(decide(url, appLoad: true) == .cancel)
    }

    @Test func khungConDuocDungDataVaSrcdoc() {
        for url in ["data:text/html,a", "blob:https://a.vn/1", "about:srcdoc"] { #expect(decide(url, main: false) == .allow) }
        #expect(decide("tel:113", main: false) == .cancel)
    }

    @Test func cauHinhGiuDangNhapVaKhongGiaChrome() async throws {
        let tab = WebTab()
        defer { tab.close() }
        #expect(tab.webView.configuration.websiteDataStore.isPersistent)
        tab.webView.loadHTMLString("<p>a</p>", baseURL: nil)
        try await waitUntil { !tab.webView.isLoading }
        let agent = try #require(try await tab.webView.evaluateJavaScript("navigator.userAgent") as? String)
        #expect(agent.contains("Macintosh"))
        #expect(!agent.contains("Chrome"))
    }

    /// Nhấp sang tên miền khác: hủy, tải lại đúng một lần, không lặp vô hạn, báo lỗi mạng một lần.
    @Test func nhapLienKetNgoaiKhongLapVoHan() async throws {
        let tab = WebTab()
        defer { tab.close() }
        var failed: [URL?] = []
        tab.onError = { failed.append($1) }
        tab.webView.loadHTMLString("<a id=a href='https://b.invalid/x'>b</a>", baseURL: nil)
        try await waitUntil { !tab.webView.isLoading }
        _ = try await tab.webView.evaluateJavaScript("document.getElementById('a').click()")
        try await waitUntil { !failed.isEmpty }
        try await Task.sleep(for: .seconds(1))
        #expect(failed == [URL(string: "https://b.invalid/x")])
    }
}
