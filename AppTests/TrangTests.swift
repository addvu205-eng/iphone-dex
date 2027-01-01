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

    func nap() async throws {
        let url = try #require(Bundle(for: Ban.self).url(forResource: "mau", withExtension: "html"))
        // Không thì app hủy rồi tải mau.test thật, như khi trang tự sang tên miền khác
        web.isAppLoad = true
        web.webView.loadHTMLString(try String(contentsOf: url, encoding: .utf8), baseURL: URL(string: "https://mau.test/"))
        try await waitUntil { [web] in web.host == "mau.test" && !web.webView.isLoading }
        try await waitUntil { try await self.js("!!document.getElementById('khung').contentWindow") as? Bool == true }
        try await Task.sleep(for: .milliseconds(500))
        tiLe = try await doTiLe()
    }
    func doTiLe() async throws -> Double { web.webView.bounds.width / (try #require(try await js("visualViewport.width") as? Double)) }

    func js(_ code: String) async throws -> Any? { try await web.webView.evaluateJavaScript(code) }
    func ghi() async throws -> [String] { try await js("layGhi()") as? [String] ?? [] }
    func khung() async throws -> [String: Any] {
        try #require(try await web.webView.callAsyncJavaScript("return await hoiKhung()", contentWorld: .page) as? [String: Any])
    }

    /// Số point của desktop ứng với một điểm CSS, đo từ trang nên không phụ thuộc cách WebKit xếp khung.
    private(set) var tiLe = 1.0
    /// Chỗ trên desktop ứng với một điểm CSS trong trang.
    func cho(_ x: Double, _ y: Double) -> CGPoint {
        web.webView.convert(CGPoint(x: x * tiLe, y: y * tiLe), to: ban.desktop.view)
    }
    func nhap(_ x: Double, _ y: Double, _ button: PointerButton = .left) async throws {
        ban.nhap(cho(x, y), button)
        try await Task.sleep(for: .milliseconds(400))
    }
    func go(_ text: String) async throws {
        ban.go(text)
        try await Task.sleep(for: .milliseconds(600))
    }
    /// Máy ảo có lúc đứng cả phút, nên chờ chữ tới nơi rồi mới so; trượt thì in ra chữ đang có.
    func thay(_ expected: String, sourceLocation: SourceLocation = #_sourceLocation, _ read: () async throws -> Any?) async throws {
        var seen: String?
        for _ in 0..<200 {
            seen = try await read() as? String
            if seen == expected { return }
            try await Task.sleep(for: .milliseconds(100))
        }
        #expect(seen == expected, sourceLocation: sourceLocation)
    }
    func o(_ id: String, _ expected: String, sourceLocation: SourceLocation = #_sourceLocation) async throws {
        try await thay(expected, sourceLocation: sourceLocation) { try await self.js("document.getElementById('\(id)').value") }
    }
}

extension AppTests {
    @Test func nhapVaGoTrongTrang() async throws {
        let trang = try await Trang()
        defer { trang.ban.dong() }
        try await trang.nhap(70, 30)
        // Máy ảo có lúc đứng cả phút giữa nhấn và thả. `ghi` đọc xong là xóa nên phải cộng dồn
        var seen: [String] = []
        try await waitUntil {
            seen += try await trang.ghi()
            return seen.contains("click:nut")
        }
        try await Task.sleep(for: .milliseconds(400))
        seen += try await trang.ghi()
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
        try await trang.o("o", "Tiếng Việt 👍")
        find(UITextView.self, in: trang.ban.desktop.keyboard)?.deleteBackward()
        try await trang.o("o", "Tiếng Việt ")
        // Xóa cả một từ thì dấu cách trước nó phải còn
        try await trang.go("a")
        find(UITextView.self, in: trang.ban.desktop.keyboard)?.deleteBackward()
        try await trang.go("ở")
        try await trang.o("o", "Tiếng Việt ở")
        try await trang.nhap(400, 75)
        try await waitUntil { trang.web.target?.kind == .password }
        try await trang.go("mk123")
        try await trang.o("mk", "mk123")
        #expect(find(UITextView.self, in: trang.ban.desktop.keyboard)?.text == "")
    }

    /// Bảng đe dọa M1, M2, M3, M10 ở `areas/kiem-thu-bao-mat.md`.
    @Test func trangKhongDocTromVaKhongChenDuocMa() async throws {
        let trang = try await Trang()
        defer { trang.ban.dong() }
        #expect(try await trang.js("!!(window.webkit?.messageHandlers?.dexFocus) || typeof dex !== 'undefined'") as? Bool == false)
        let bad = "');alert(1)//\\\"`${1}"
        try await trang.nhap(100, 75)
        try await waitUntil { trang.web.target?.kind == .text }
        try await trang.go(bad)
        try await trang.o("o", bad)
        // Gõ trong khung nhúng thì trang chứa nó không thấy phím nào
        try await trang.nhap(10 + (15 + 70) * 0.5, 360 + (15 + 95) * 0.5)
        try await waitUntil { trang.web.target?.kind == .text && trang.web.target?.host != "mau.test" }
        _ = try await trang.js("ghi.length = 0; addEventListener('keydown', () => ghi.push('trộm'), true); 0")
        try await trang.go("bí mật")
        try await trang.thay("bí mật") { try await trang.khung()["chu"] }
        #expect(try await trang.ghi() == [])
        // Trang bấm "Hiện mật khẩu" thì app vẫn che
        try await trang.nhap(400, 75)
        try await waitUntil { trang.web.target?.kind == .password }
        _ = try await trang.js("document.getElementById('mk').type = 'text'; 0")
        try await Task.sleep(for: .milliseconds(500))
        #expect(trang.web.target?.kind == .password)
    }

    /// M9: rê chuột không mở được cửa sổ, một cú nhấp chỉ mở một.
    @Test func chiCuNhapMoiMoDuocCuaSo() async throws {
        let trang = try await Trang()
        defer { trang.ban.dong() }
        _ = try await trang.js("""
            const nut = document.getElementById('nut')
            nut.onmouseenter = () => { window.open('about:blank') }
            nut.onclick = () => { for (let i = 0; i < 3; i++) window.open('about:blank') }
            0
            """)
        trang.ban.di(trang.cho(70, 30))
        try await waitUntil { try await trang.js("ghi.some(x => x.startsWith('mouseenter'))") as? Bool == true }
        try await Task.sleep(for: .milliseconds(300))
        #expect(WebTab.liveCount == 1)
        trang.ban.desktop.send(.down(.left))
        trang.ban.desktop.send(.up(.left))
        try await waitUntil { WebTab.liveCount > 1 }
        try await Task.sleep(for: .milliseconds(500))
        #expect(WebTab.liveCount == 2)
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
        try await trang.thay("bên trong") { try await trang.khung()["chu"] }

        try await trang.nhap(110, 205)
        let row = try trang.ban.nut("Ba")
        trang.ban.nhap(row)
        try await waitUntil { try await trang.js("document.getElementById('chon').value") as? String == "Ba" }

        trang.ban.di(trang.cho(600, 320))
        trang.ban.desktop.send(.scroll(delta: CGPoint(x: 0, y: 200)))
        try await waitUntil { (try await trang.js("scrollY") as? Double ?? 0) > 100 }
    }

    /// Google Maps chỉ nghe `mousewheel`. WebKit tự đổi tên cho sự kiện thật, còn sự kiện app tạo thì không.
    @Test func lanChuotToiTrangChiNgheTenCu() async throws {
        let trang = try await Trang()
        defer { trang.ban.dong() }
        _ = try await trang.js("""
            addEventListener('mousewheel', e => { ghi.push('lăn:' + Math.sign(e.deltaY)); e.preventDefault() }, { passive: false }); 0
            """)
        trang.ban.di(trang.cho(500, 300))
        trang.ban.desktop.send(.scroll(delta: CGPoint(x: 0, y: 200)))
        var seen: [String] = []
        try await waitUntil {
            seen += try await trang.ghi()
            return seen.contains("lăn:1")
        }
        // Trang đã nhận thì app không cuộn thêm
        try await Task.sleep(for: .milliseconds(400))
        #expect(try await trang.js("scrollY") as? Double == 0)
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

    /// Trang khai viewport kiểu gì cũng xếp vừa khít cửa sổ, đúng cỡ giao diện: không khai như Google, `device-width` như YouTube,
    /// số cứng như Wikipedia. Trang xếp rộng hơn chỗ nhìn thấy thì mất bên phải, hẹp hơn thì chữ bị phóng to.
    @Test func trangVuaKhitCuaSo() async throws {
        let trang = try await Trang()
        defer { trang.ban.dong() }
        let id = try #require(trang.ban.desktop.state.activeWindowID), wide = trang.web.webView.bounds.width
        func khit(_ name: String, sourceLocation: SourceLocation = #_sourceLocation) async throws {
            trang.ban.window.layoutIfNeeded()
            let expected = trang.web.webView.bounds.width / Desk.unit
            try await trang.thay("khít", sourceLocation: sourceLocation) {
                try await trang.js("""
                    (() => { const v = visualViewport, w = document.documentElement.clientWidth
                    return Math.abs(v.width - \(expected)) < 2 && Math.abs(w - v.width) < 2 ? 'khít' : JSON.stringify(['\(name)', \(expected), v.width, v.scale, w, innerWidth]) })()
                    """)
            }
        }
        for meta in ["", "width=device-width, initial-scale=1", "width=500", "width=1120", "width=device-width, initial-scale=1, maximum-scale=1"] {
            trang.web.isAppLoad = true
            let tag = meta.isEmpty ? "" : "<meta name=viewport content='\(meta)'>"
            trang.web.webView.loadHTMLString("<!doctype html>\(tag)<title>\(meta)</title><p>Chữ", baseURL: URL(string: "https://mau.test/"))
            try await waitUntil { try await trang.js("document.title === '\(meta)' && document.readyState === 'complete' && !!document.querySelector('p')") as? Bool == true }
            try await khit(meta)
            #expect(try await trang.js("getComputedStyle(document.querySelector('p')).webkitTextSizeAdjust") as? String == "none")
            // Tải xong thì dấu ✕ đổi lại thành nút tải lại
            try await waitUntil { find(DexButton.self, in: trang.browser) { $0.accessibilityLabel == "Tải lại" }?.symbolName == "arrow.clockwise" }
        }
        // Trang tự đổi thẻ sau khi tải xong
        _ = try await trang.js("document.querySelector('meta').content = 'width=700'")
        try await khit("đổi thẻ")
        trang.ban.desktop.toggle(id, .snappedLeft)
        trang.ban.window.layoutIfNeeded()
        #expect(trang.web.webView.bounds.width < wide * 0.6)
        try await khit("nửa màn hình")
        trang.ban.desktop.updatePreferences { $0.scale = 0.85 }
        try await khit("cỡ giao diện nhỏ")
    }

    /// ⌘F: tô và cuộn tới chỗ thấy, Enter đi tiếp, Shift Enter quay lại, chữ gõ vào ô tìm không lọt vào trang.
    @Test func timTrongTrang() async throws {
        let trang = try await Trang()
        defer { trang.ban.dong() }
        _ = try await trang.js("document.body.insertAdjacentHTML('beforeend', '<p id=mot style=top:1300px>Sông Hồng mưa</p><p id=hai style=top:2300px>Sông Hồng nắng</p>'); 0")
        try await trang.nhap(100, 75)
        try await waitUntil { trang.web.target?.kind == .text }
        let keyboard = trang.ban.desktop.keyboard
        func dang(_ expected: String, sourceLocation: SourceLocation = #_sourceLocation) async throws {
            try await trang.thay(expected, sourceLocation: sourceLocation) {
                // Chỗ thấy nằm giữa màn hình, và không thành vùng chọn để iOS khỏi vẽ hai chấm kéo lên trang
                try await trang.js("""
                    (() => { const thay = ['mot', 'hai'].filter(id => { const r = document.getElementById(id).getBoundingClientRect()
                    return r.top > 60 && r.bottom < visualViewport.height }); return thay + '|' + getSelection() })()
                    """)
            }
        }
        keyboard.press(KeyPress(key: .character("f"), modifiers: .command))
        let bar = try #require(find(FindBar.self, in: trang.browser))
        #expect(!bar.isHidden)
        try await trang.go("sông hồng")
        try await dang("mot|")
        keyboard.press(KeyPress(key: .enter))
        try await dang("hai|")
        keyboard.press(KeyPress(key: .enter, modifiers: .shift))
        try await dang("mot|")
        #expect(!bar.isMissing)
        // Nhấp trong ô tìm không được lọt xuống trang nằm dưới
        _ = try await trang.ghi()
        trang.ban.nhap(bar.forward)
        try await dang("hai|")
        #expect(try await trang.ghi().allSatisfy { !$0.hasPrefix("click") && !$0.hasPrefix("mousedown") })
        try await trang.go(" zzz")
        try await waitUntil { bar.isMissing }
        #expect(try await trang.js("document.getElementById('o').value") as? String == "")
        keyboard.press(KeyPress(key: .escape))
        #expect(bar.isHidden)
    }

    /// ⌘+ và ⌘−: trang xếp lại vừa khít cửa sổ ở cỡ mới, nhấp vẫn trúng, tải lại vẫn nhớ.
    @Test func coTungTrang() async throws {
        let trang = try await Trang()
        defer { trang.ban.dong() }
        let keyboard = trang.ban.desktop.keyboard
        func co(_ zoom: Double, sourceLocation: SourceLocation = #_sourceLocation) async throws {
            #expect(trang.ban.desktop.preferences.zoom(for: "mau.test") == zoom, sourceLocation: sourceLocation)
            trang.ban.window.layoutIfNeeded()
            let expected = trang.web.webView.bounds.width / (Desk.unit * zoom)
            try await trang.thay("khít", sourceLocation: sourceLocation) {
                try await trang.js("""
                    (() => { const v = visualViewport.width, w = document.documentElement.clientWidth
                    return Math.abs(v - \(expected)) < 2 && Math.abs(w - v) < 2 ? 'khít' : JSON.stringify([\(expected), v, w, innerWidth]) })()
                    """)
            }
        }
        keyboard.press(KeyPress(key: .character("+"), modifiers: [.command, .shift]))
        try await co(1.1)
        for _ in 0..<9 { keyboard.press(KeyPress(key: .character("="), modifiers: .command)) }
        try await co(2.5)
        for _ in 0..<20 { keyboard.press(KeyPress(key: .character("-"), modifiers: .command)) }
        try await co(0.5)
        keyboard.press(KeyPress(key: .character("0"), modifiers: .command))
        try await co(1)
        for _ in 0..<2 { keyboard.press(KeyPress(key: .character("="), modifiers: .command)) }
        try await co(1.25)
        try await trang.nap()
        try await co(1.25)
        _ = try await trang.ghi()
        try await trang.nhap(70, 30)
        var seen: [String] = []
        try await waitUntil {
            seen += try await trang.ghi()
            return seen.contains("click:nut")
        }
    }

    /// Ngôi sao cạnh địa chỉ: trang vào Dock và trang mới, lưu lại, nhấp phải để bỏ, quá mười thì báo.
    @Test func ghimTrang() async throws {
        let trang = try await Trang()
        defer { trang.ban.dong() }
        let ban = trang.ban, dock = try #require(find(DockView.self, in: ban.desktop.view)), count = PinnedSite.all.count
        _ = try await trang.js("""
            document.head.insertAdjacentHTML('beforeend', `<link rel=icon sizes=32x32 href=/nho.png><link rel=icon sizes=any type=image/svg+xml href=/ve.svg>
            <link rel="shortcut icon" href="http://mau.test/a.ico"><link rel=apple-touch-icon href=/to.png>`); 0
            """)
        ban.nhap(try ban.nut("Ghim trang"))
        #expect(PinnedSite.all.count == count + 1 && PinnedSite.all.last?.name == "mau.test")
        try await waitUntil { PinnedSite.all.last?.icon == "https://mau.test/to.png" }
        #expect(dock.items.contains { $0.name == "mau.test" })
        ban.desktop.saveNow()
        #expect(ban.store.load()?.preferences.pins?.last == Pin(name: "mau.test", url: "https://mau.test/", icon: "https://mau.test/to.png"))
        #expect(find(DexControl.self, in: trang.browser) { $0.accessibilityLabel == "Bỏ ghim trang" } != nil)

        // Lúc ghim chưa biết logo: lần sau trang tải xong thì hỏi lại
        PinnedSite.update { $0[$0.count - 1].icon = nil }
        try await trang.nap()
        try await waitUntil { PinnedSite.all.last?.icon == "https://mau.test/apple-touch-icon.png" }

        trang.browser.newTab()
        ban.window.layoutIfNeeded()
        let site = try #require(find(DexControl.self, in: trang.browser) { $0.accessibilityLabel == "mau.test" && $0.bounds.height > 50.u })
        ban.nhap(site, .right)
        ban.nhap(try ban.nut("Bỏ ghim"))
        #expect(PinnedSite.all.count == count && !dock.items.contains { $0.name == "mau.test" })

        // Đầy Dock: biểu tượng nhỏ lại, vẫn nằm trong màn hình, không ghim thêm được
        PinnedSite.update { pins in while pins.count < PinnedSite.limit { pins.append(Pin(name: "\(pins.count)", url: "https://\(pins.count).test/bai")) } }
        ban.desktop.updatePreferences { ($0.scale, $0.dockIconSize) = (1.2, 58) }
        for _ in 0..<8 { 
            ban.desktop.open(.files)
            ban.desktop.minimize(try #require(ban.desktop.state.activeWindowID))
        }
        ban.window.layoutIfNeeded()
        let icons = dock.subviews.filter { $0 is DexControl }
        #expect(icons.count == 22 && icons.allSatisfy { $0.frame.minX >= 0 && $0.frame.maxX <= dock.bounds.width && $0.frame.width > 20.u })
        PinnedSite.update { $0.removeAll() }
        #expect(PinnedSite.all.isEmpty)
    }

    /// Ba tab, tắt app mở lại: đủ ba tab, đúng tab đang xem, tab khác chọn tới mới tải. Thu nhỏ rồi mới tắt cũng vậy.
    @Test func moLaiDuTab() async throws {
        let ban = try Ban()
        let refs = ["mot", "hai", "ba"].map { "https://\($0).invalid/" }
        let browser = try #require(ban.desktop.open(.web, refs[0]) as? BrowserView)
        for ref in refs.dropFirst() { browser.newTab()?.load(URLRequest(url: try #require(URL(string: ref)))) }
        try await waitUntil { browser.tabs.allSatisfy { $0.failure != nil } }
        #expect(ban.desktop.state.windows[0].tabs == refs && ban.desktop.state.windows[0].contentRef == refs[2])
        ban.desktop.saveNow()
        let again = try Ban(ban.store), other = try #require(find(BrowserView.self, in: again.desktop.view))
        #expect(other.tabRefs == refs && other.index == 2)
        #expect(other.tabs.map { $0.pending == nil } == [false, false, true])
        again.nhap(try again.nut("mot.invalid"))
        #expect(other.index == 0 && other.tabs.map { $0.pending == nil } == [true, false, true])
        again.desktop.minimize(again.desktop.state.windows[0].id)
        again.desktop.saveNow()
        let last = try Ban(ban.store)
        #expect(last.desktop.sleepingPages == 3 && find(BrowserView.self, in: last.desktop.view) == nil)
        last.desktop.focus(last.desktop.state.windows[0].id)
        let third = try #require(find(BrowserView.self, in: last.desktop.view))
        #expect(last.desktop.sleepingPages == 0 && third.tabRefs == refs && third.index == 0)
        for item in [last, again, ban] { item.dong() }
        #expect(WebTab.liveCount == 0)
    }

    /// Trang mở ngay trên iPhone: hết bề ngang, xuống sát đáy, và vẫn vậy sau khi video thoát toàn màn hình.
    @Test func trangTrenIphoneHetManHinh() async throws {
        try await waitUntil { Session.phone?.view.window != nil }
        let phone = try #require(Session.phone), connected = Session.isConnected
        defer {
            phone.closePage()
            Session.isConnected = connected
        }
        Session.isConnected = false
        phone.browse(URL(string: "https://example.com/")!)
        phone.view.layoutIfNeeded()
        let web = try #require(find(WKWebView.self, in: phone.view)), parent = try #require(web.superview)
        func full() -> Bool {
            let frame = web.convert(web.bounds, to: phone.view), screen = phone.view.bounds
            return abs(frame.minX) < 1 && abs(frame.width - screen.width) < 1 && abs(frame.maxY - screen.maxY) < 1 && frame.height > screen.height * 0.7
        }
        #expect(full())
        // Đúng cách WebKit làm khi vào và ra toàn màn hình (WKFullScreenWindowControllerIOS.mm)
        let frame = web.frame
        web.removeFromSuperview()
        phone.view.layoutIfNeeded()
        parent.addSubview(web)
        web.frame = frame
        phone.view.setNeedsLayout()
        phone.view.layoutIfNeeded()
        #expect(full())
        // App giữ màn dọc, còn video toàn màn hình thì được xoay ngang
        #expect(phone.supportedInterfaceOrientations == .portrait)
        let allowed = Bundle.main.object(forInfoDictionaryKey: "UISupportedInterfaceOrientations") as? [String]
        #expect(allowed?.contains("UIInterfaceOrientationLandscapeRight") == true && allowed?.contains("UIInterfaceOrientationLandscapeLeft") == true)
    }

    /// YouTube xin cho cả `<html>`, tự xếp trình phát, và chỉ chịu thoát khi `fullscreenElement` đúng là `<html>`.
    @Test func toanManHinhChoCaTrang() async throws {
        let trang = try await Trang()
        defer { trang.ban.dong() }
        let kieu = "document.documentElement.style.cssText + document.getElementById('cuon').style.cssText"
        let truoc = try await trang.js(kieu) as? String
        _ = try await trang.js("""
            const goc = document.documentElement
            document.getElementById('cuon').className = 'html5-video-player'
            document.getElementById('nut').onclick = () => document.fullscreenElement === goc ? document.exitFullscreen() : goc.requestFullscreen()
            0
            """)
        try await trang.nhap(70, 30)
        try await waitUntil { trang.web.isFullscreen }
        try await waitUntil { try await trang.js("document.fullscreenElement === document.documentElement") as? Bool == true }
        #expect(try await trang.js(kieu) as? String == truoc)
        _ = try await trang.ghi()
        try await trang.nhap(70, 30)
        // Trượt thì in ra sự kiện trang nhận được
        var seen: [String] = []
        try await trang.thay("thoát") {
            seen += try await trang.ghi()
            return trang.web.isFullscreen ? "chưa thoát: \(seen)" : "thoát"
        }
        try await waitUntil { try await trang.js("document.fullscreenElement === null") as? Bool == true }
    }

    @Test func toanManHinhDoTrangXin() async throws {
        let trang = try await Trang()
        defer { trang.ban.dong() }
        _ = try await trang.js("document.getElementById('nut').onclick = () => document.getElementById('cuon').requestFullscreen(); 0")
        try await trang.nhap(70, 30)
        try await waitUntil { trang.web.isFullscreen }
        #expect(trang.web.webView.convert(trang.web.webView.bounds, to: nil).size == trang.ban.window.bounds.size)
        // Phần tử xin phủ kín cả trang, chữ không bị phóng to
        try await trang.thay("kín") {
            try await trang.js("""
                (() => { const r = document.fullscreenElement?.getBoundingClientRect(), v = visualViewport
                if (!r) return 'không có phần tử'
                return Math.abs(r.x) + Math.abs(r.y) + Math.abs(r.width - v.width) + Math.abs(r.height - v.height) < 2 ? 'kín'
                    : JSON.stringify({ r, v: [v.width, v.height, v.offsetLeft, v.offsetTop, v.scale], i: [innerWidth, innerHeight], cuon: [scrollX, scrollY] }) })()
                """)
        }
        #expect(trang.web.webView.scrollView.topEdgeEffect.isHidden)
        try await Task.sleep(for: .seconds(1))
        try trang.ban.chup("39-toan-man-hinh")
        #expect(abs(try await trang.doTiLe() / trang.tiLe - 1) < 0.02)
        trang.ban.desktop.keyboard.press(KeyPress(key: .escape))
        #expect(!trang.web.isFullscreen)
        try await waitUntil { try await trang.js("document.fullscreenElement === null") as? Bool == true }
    }
}
