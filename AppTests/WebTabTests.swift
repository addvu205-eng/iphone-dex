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

    @Test func chonChuoiNhanDangTheoTenMienVaCheDo() {
        #expect(WebTab.desktopUserAgent.contains("Safari/605.1.15 DeX/1.0"))
        #expect(!WebTab.desktopUserAgent.contains("Chrome") && !WebTab.desktopUserAgent.lowercased().contains("iphone"))
        #expect(WebTab.userAgent(for: nil, isDesktop: true) == WebTab.desktopUserAgent)
        #expect(WebTab.userAgent(for: URL(string: "https://www.google.com/?hl=vi"), isDesktop: true) == WebTab.desktopUserAgent)
        #expect(WebTab.userAgent(for: URL(string: "https://mail.google.com/"), isDesktop: true) == WebTab.desktopUserAgent)
        #expect(WebTab.userAgent(for: URL(string: "https://accounts.google.com/v3/signin"), isDesktop: true) == nil)
        #expect(WebTab.userAgent(for: URL(string: "https://ACCOUNTS.GOOGLE.COM/"), isDesktop: true) == nil)
        #expect(WebTab.userAgent(for: URL(string: "https://www.google.com/"), isDesktop: false) == nil)
        #expect(WebTab.userAgent(for: URL(string: "https://accounts.google.com/"), isDesktop: false) == nil)
    }

    @Test func cauHinhGiuDangNhapVaKhongGiaChrome() async throws {
        let tab = WebTab()
        defer { tab.close() }
        #expect(tab.webView.configuration.websiteDataStore.isPersistent)
        #expect(!(tab.webView.configuration.applicationNameForUserAgent ?? "").contains("DeX"))
        tab.webView.loadHTMLString("<p>a</p>", baseURL: nil)
        try await waitUntil { !tab.webView.isLoading }
        let agent = try #require(try await tab.webView.evaluateJavaScript("navigator.userAgent") as? String)
        #expect(agent == WebTab.desktopUserAgent)
        #expect(agent.contains("Macintosh"))
        #expect(agent.contains("DeX/1.0"))
        #expect(!agent.contains("Chrome"))
    }

    @Test func accountsGoogleDungChuoiMacDinhConTrangKhacCoTenApp() async throws {
        @MainActor func load(_ tab: WebTab, _ urlString: String) async throws -> String {
            let url = try #require(URL(string: urlString))
            let expectedHost = try #require(url.host())
            tab.isAppLoad = true
            tab.webView.loadHTMLString("<p>a</p>", baseURL: url)
            try await waitUntil { tab.host == expectedHost && !tab.webView.isLoading }
            return try #require(try await tab.webView.evaluateJavaScript("navigator.userAgent") as? String)
        }

        let tab = WebTab()
        defer { tab.close() }
        let google = try await load(tab, "https://www.google.com/")
        #expect(google.contains("Macintosh") && google.contains("DeX/1.0") && !google.contains("Chrome"))

        let login = try await load(tab, "https://accounts.google.com/")
        #expect(tab.webView.customUserAgent?.isEmpty != false)
        #expect(login.contains("Macintosh") && !login.contains("DeX") && !login.contains("Safari/") && !login.contains("Chrome"))

        let backToMail = try await load(tab, "https://mail.google.com/")
        #expect(tab.webView.customUserAgent == WebTab.desktopUserAgent)
        #expect(backToMail.contains("Macintosh") && backToMail.contains("DeX/1.0") && !backToMail.contains("Chrome"))

        // Cửa sổ bật lên thừa hưởng cấu hình desktop vẫn phải giữ UA mặc định khi vào accounts.google.com
        let popup = WebTab(configuration: PageScript.makeConfiguration())
        defer { popup.close() }
        #expect(popup.isPopup && popup.webView.customUserAgent == WebTab.desktopUserAgent)
        let popupLogin = try await load(popup, "https://accounts.google.com/")
        #expect(popup.webView.customUserAgent?.isEmpty != false)
        #expect(popupLogin.contains("Macintosh") && !popupLogin.contains("DeX") && !popupLogin.contains("Chrome"))

        // Trang mở trên iPhone không đụng customUserAgent, vào accounts.google.com vẫn là bản desktop mặc định
        let phone = WebTab(onPhone: true)
        defer { phone.close() }
        let phoneGoogle = try await load(phone, "https://www.google.com/")
        #expect(phone.webView.customUserAgent?.isEmpty != false && phoneGoogle.contains("iPhone") && !phoneGoogle.contains("DeX"))
        let phoneLogin = try await load(phone, "https://accounts.google.com/")
        #expect(phone.webView.customUserAgent?.isEmpty != false && phoneLogin.contains("Macintosh") && !phoneLogin.contains("DeX"))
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
