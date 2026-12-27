import DesktopCore
import Testing
import UIKit
import WebKit
@testable import IphoneDex

/// Một cửa sổ trình duyệt đang mở trang mẫu.
@MainActor private final class Trang {
    let ban: Ban
    let browser: BrowserView
    var web: WebTab { browser.current }

    init() async throws {
        ban = try Ban()
        browser = try #require(ban.desktop.open(.web) as? BrowserView)
        do { try await nap() } catch {
            ban.dong()
            throw error
        }
    }

    private func nap() async throws {
        let url = try #require(Bundle(for: Ban.self).url(forResource: "mau", withExtension: "html"))
        // Không thì app hủy rồi tải mau.test thật, như khi trang tự sang tên miền khác
        web.isAppLoad = true
        web.webView.loadHTMLString(try String(contentsOf: url, encoding: .utf8), baseURL: URL(string: "https://mau.test/"))
        try await waitUntil { [web] in web.host == "mau.test" && !web.webView.isLoading }
        try await waitUntil { try await self.js("!!document.getElementById('khung').contentWindow") as? Bool == true }
        try await Task.sleep(for: .milliseconds(500))
    }

    func js(_ code: String) async throws -> Any? { try await web.webView.evaluateJavaScript(code) }
    func ghi() async throws -> [String] { try await js("layGhi()") as? [String] ?? [] }
    func khung() async throws -> [String: Any] {
        try #require(try await web.webView.callAsyncJavaScript("return await hoiKhung()", contentWorld: .page) as? [String: Any])
    }

    /// Chỗ trên desktop ứng với một điểm CSS trong trang.
    func cho(_ x: Double, _ y: Double) -> CGPoint {
        let zoom = web.webView.pageZoom
        return web.webView.convert(CGPoint(x: x * zoom, y: y * zoom), to: ban.desktop.view)
    }
    func nhap(_ x: Double, _ y: Double, _ button: PointerButton = .left) async throws {
        ban.nhap(cho(x, y), button)
        try await Task.sleep(for: .milliseconds(400))
    }
    func go(_ text: String) async throws {
        ban.go(text)
        try await Task.sleep(for: .milliseconds(600))
    }
}

extension AppTests {
    @Test func nhapVaGoTrongTrang() async throws {
        let trang = try await Trang()
        defer { trang.ban.dong() }
        try await trang.nhap(70, 30)
        var seen = try await trang.ghi()
        for type in ["mousedown:nut", "mouseup:nut", "click:nut"] { #expect(seen.filter { $0 == type }.count == 1, "\(type)") }
        try await trang.nhap(200, 30)
        #expect(try await trang.ghi().filter { $0.hasSuffix(":mo") }.isEmpty)
        // Shadow đóng: chỉ `page.js` với quyền riêng mới vào được
        try await trang.nhap(530, 210)
        seen = try await trang.ghi()
        #expect(seen.contains { $0.hasPrefix("click") })

        try await trang.nhap(100, 75)
        try await waitUntil { trang.web.target == WebTextTarget(kind: .text, host: "mau.test") }
        try await trang.go("Tiếng Việt 👍")
        #expect(try await trang.js("document.getElementById('o').value") as? String == "Tiếng Việt 👍")
        find(UITextView.self, in: trang.ban.desktop.keyboard)?.deleteBackward()
        try await waitUntil { try await trang.js("document.getElementById('o').value") as? String == "Tiếng Việt " }
        try await trang.nhap(400, 75)
        try await waitUntil { trang.web.target?.kind == .password }
        try await trang.go("mk123")
        #expect(try await trang.js("document.getElementById('mk').value") as? String == "mk123")
        #expect(find(UITextView.self, in: trang.ban.desktop.keyboard)?.text == "")
    }

    @Test func khungNhungCuonVaDanhSach() async throws {
        let trang = try await Trang()
        defer { trang.ban.dong() }
        // Khung thu nhỏ một nửa, viền 5, đệm 10: nút ở (20…120, 20…50) trong khung
        try await trang.nhap(10 + (15 + 70) * 0.5, 360 + (15 + 35) * 0.5)
        #expect((try await trang.khung()["ghi"] as? [String])?.contains("click") == true)
        try await trang.nhap(10 + (15 + 70) * 0.5, 360 + (15 + 95) * 0.5)
        try await waitUntil { trang.web.target?.kind == .text }
        try await trang.go("bên trong")
        #expect(try await trang.khung()["chu"] as? String == "bên trong")

        try await trang.nhap(110, 205)
        let row = try trang.ban.nut("Ba")
        trang.ban.nhap(row)
        try await waitUntil { try await trang.js("document.getElementById('chon').value") as? String == "Ba" }

        trang.ban.di(trang.cho(600, 320))
        trang.ban.desktop.send(.scroll(delta: CGPoint(x: 0, y: 200)))
        try await waitUntil { (try await trang.js("scrollY") as? Double ?? 0) > 100 }
    }

    @Test func quaSauTrangThiBao() async throws {
        let ban = try Ban()
        defer { ban.dong() }
        for _ in 0..<3 { ban.desktop.open(.web) }
        let browser = try #require(ban.desktop.open(.web) as? BrowserView)
        browser.newTab()
        #expect(browser.newTab() != nil)
        #expect(WebTab.liveCount == 6 && browser.tabs.count == 3)
        #expect(browser.newTab() == nil)
        #expect(ban.desktop.open(.web) == nil)
        #expect(WebTab.liveCount == 6)
        #expect(find(UILabel.self, in: ban.desktop.view) { $0.text == WebTab.tooMany } != nil)
    }

    @Test func trangHttpBaoLoiRo() async throws {
        let ban = try Ban()
        defer { ban.dong() }
        let browser = try #require(ban.desktop.open(.web, "http://example.invalid/") as? BrowserView)
        try await waitUntil { browser.current.failure != nil }
        #expect(browser.current.failure?.message.contains("http") == true)
        #expect(find(DexControl.self, in: browser) { $0.accessibilityLabel == "Thử lại" && !$0.isHidden } != nil)
    }

    @Test func hopHoiCuaTrangHienTrenIphone() async throws {
        let trang = try await Trang()
        defer { trang.ban.dong() }
        try await waitUntil { Session.phone?.view.window != nil }
        let answer = Task { @MainActor in try await trang.js("confirm('Xóa hết?')") as? Bool }
        try await waitUntil { Session.phone?.presentedViewController is UIAlertController }
        #expect((Session.phone?.presentedViewController as? UIAlertController)?.title == "mau.test hỏi")
        Session.phone?.dismiss(animated: false)
        // Bị đóng mà chưa chọn thì tính là Hủy, trang không treo
        #expect(try await answer.value == false)
    }

    @Test func toanManHinhDoTrangXin() async throws {
        let trang = try await Trang()
        defer { trang.ban.dong() }
        _ = try await trang.js("document.getElementById('nut').onclick = () => document.getElementById('cuon').requestFullscreen(); 0")
        try await trang.nhap(70, 30)
        try await waitUntil { trang.web.isFullscreen }
        #expect(trang.web.webView.convert(trang.web.webView.bounds, to: nil).size == trang.ban.window.bounds.size)
        trang.ban.desktop.keyboard.press(KeyPress(key: .escape))
        #expect(!trang.web.isFullscreen)
        try await waitUntil { try await trang.js("document.fullscreenElement === null") as? Bool == true }
    }
}
