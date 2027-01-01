import DesktopCore
import Testing
import UIKit
@testable import IphoneDex

extension AppTests {
    @Test func cuaSoMoKeoBamCanhThuNhoDong() throws {
        let ban = try Ban()
        defer { ban.dong() }
        let desktop = ban.desktop
        ban.nhap(try ban.nut("File"))
        let id = try #require(desktop.state.activeWindowID)
        var item: DesktopWindow { desktop.state.window(id)! }
        // App mở ra là phủ hết màn hình, nhấp đúp thanh tiêu đề thì thu lại
        #expect(item.kind == .files && item.presentation == .maximized && item.frame == desktop.state.maximizedArea)
        ban.nhap(CGPoint(x: item.frame.maxX - 60, y: item.frame.minY + 12), lan: 2)
        #expect(item.presentation == .normal && item.frame.width < desktop.state.workArea.width)
        let old = item.frame
        ban.keo(CGPoint(x: old.maxX - 60, y: old.minY + 12), CGPoint(x: old.maxX + 40, y: old.minY + 62))
        #expect(abs(item.frame.minX - old.minX - 100) < 1 && abs(item.frame.minY - old.minY - 50) < 1)
        // Kéo sát mép trái thì chiếm nửa màn hình
        ban.keo(CGPoint(x: item.frame.maxX - 60, y: item.frame.minY + 12), CGPoint(x: 0, y: 400))
        #expect(item.presentation == .snappedLeft && item.frame.width == 960)
        // Nhấp đúp thanh tiêu đề
        ban.nhap(CGPoint(x: item.frame.maxX - 60, y: item.frame.minY + 12), lan: 2)
        #expect(item.presentation == .maximized)
        ban.nhap(try ban.nut("Thu nhỏ"))
        #expect(item.presentation == .minimized && desktop.state.activeWindowID == nil)
        ban.nhap(try ban.nut("File"))
        #expect(item.presentation == .maximized)
        ban.nhap(try ban.nut("Đóng"))
        #expect(desktop.state.windows.isEmpty)
    }

    /// Bấm YouTube trên Dock: cửa sổ phủ hết màn hình, Dock tự ẩn và hiện đè lên, nút xanh thu lại rồi phóng to được.
    @Test func bamYoutubeThiHetManHinh() throws {
        for size in [CGSize(width: 1920, height: 1080), CGSize(width: 2560, height: 1080)] {
            let ban = try Ban(size: size)
            defer { ban.dong() }
            ban.nhap(try ban.nut("YouTube"))
            let area = ban.desktop.state.maximizedArea, window = { ban.desktop.state.windows[0] }
            #expect(window().kind == .web && window().contentRef?.contains("youtube.com") == true)
            #expect(window().frame == area && area.width == size.width && abs(area.maxY - size.height) < 0.01)
            ban.window.layoutIfNeeded()
            let web = try #require(find(BrowserView.self, in: ban.desktop.view)?.current.webView)
            let shown = web.convert(web.bounds, to: ban.desktop.view)
            #expect(abs(shown.width - size.width) < 1 && abs(shown.maxY - size.height) < 1)
            // Dock ẩn khi rời đi, hiện lại khi chạm đáy, trang không đổi cỡ
            let dock = try #require(find(DockView.self, in: ban.desktop.view)), middle = CGPoint(x: size.width / 2, y: size.height / 2)
            ban.di(middle)
            #expect(dock.isHidden)
            ban.di(CGPoint(x: size.width / 2, y: size.height))
            #expect(!dock.isHidden)
            ban.window.layoutIfNeeded()
            #expect(web.convert(web.bounds, to: ban.desktop.view) == shown)
            ban.di(middle)
            #expect(dock.isHidden && !ban.desktop.preferences.dockAutoHide)
            ban.nhap(try ban.nut("Phóng to"))
            #expect(window().presentation == .normal && window().frame.width < area.width * 0.8 && !dock.isHidden)
            ban.nhap(try ban.nut("Phóng to"))
            #expect(window().frame == area && dock.isHidden)
            // Kéo chỗ trống trên thanh tiêu đề: về cỡ vừa và đi theo con trỏ
            ban.keo(CGPoint(x: area.maxX - 200.u, y: area.minY + 26.u), CGPoint(x: size.width * 0.6, y: size.height * 0.4))
            #expect(window().presentation == .normal && window().frame.contains(ban.desktop.state.cursor))
            ban.desktop.toggle(window().id, .maximized)
            ban.desktop.minimize(window().id)
            #expect(!dock.isHidden)
        }
    }

    @Test func menuVaPhimTat() throws {
        let ban = try Ban()
        defer { ban.dong() }
        ban.desktop.open(.files)
        ban.desktop.open(.settings)
        ban.nhap(try ban.nut("Cửa sổ"))
        ban.nhap(try ban.nut("Nửa phải"))
        #expect(ban.desktop.state.windows.last?.presentation == .snappedRight)
        ban.desktop.keyboard.press(KeyPress(key: .tab, modifiers: .option))
        #expect(ban.desktop.state.windows.last?.kind == .files)
        ban.desktop.keyboard.press(KeyPress(key: .character("w"), modifiers: .command))
        #expect(ban.desktop.state.windows.map(\.kind) == [.settings])
    }

    @Test func timNhanhKhongDau() throws {
        let ban = try Ban()
        defer { ban.dong() }
        ban.desktop.toggleSearch()
        ban.go("ghi chu")
        #expect(find(DesktopTextView.self, in: ban.desktop.view) { $0.text == "ghi chu" } != nil)
        ban.desktop.keyboard.press(KeyPress(key: .enter))
        #expect(ban.desktop.state.windows.map(\.kind) == [.notes])
    }

    @Test func ghiChuTuLuuVaDatTen() throws {
        let ban = try Ban()
        defer { ban.dong() }
        let notes = try #require(ban.desktop.open(.notes) as? NotesView)
        notes.create()
        ban.go("Đi chợ \(UUID().uuidString.prefix(6))\nmua cà phê")
        let text = notes.text
        #expect(text.hasSuffix("\nmua cà phê"))
        ban.desktop.saveNow()
        let file = try #require(notes.file)
        defer { try? FileManager.default.removeItem(at: file) }
        #expect(file.lastPathComponent.hasPrefix("Đi chợ"))
        #expect(try String(contentsOf: file, encoding: .utf8) == text)
        // Đổi tên bên ngoài thì ghi tiếp vào tên mới, không tạo lại file cũ
        #expect(Documents.rename(file, to: file.deletingPathExtension().lastPathComponent + " nhé"))
        ban.go("!")
        ban.desktop.saveNow()
        let moved = try #require(notes.file)
        #expect(moved != file && !FileManager.default.fileExists(atPath: file.path))
        #expect(try String(contentsOf: moved, encoding: .utf8).contains("!"))
        // Xóa rồi thì không sống lại
        Documents.remove(moved)
        ban.desktop.saveNow()
        #expect(!FileManager.default.fileExists(atPath: moved.path))
    }

    @Test func ghiChuHongKhongBiGhiDe() throws {
        let ban = try Ban()
        defer { ban.dong() }
        Documents.prepare()
        let bad = Data([0xff, 0xfe, 0x00, 0xc3, 0x28]), url = Documents.notes.appending(path: "hong.txt")
        try bad.write(to: url)
        defer { try? FileManager.default.removeItem(at: url) }
        ban.desktop.openFile(url)
        ban.go("abc")
        ban.desktop.saveNow()
        #expect(try Data(contentsOf: url) == bad)
    }

    @Test func boCucNhoVaFileHongDuocGiuLai() throws {
        let ban = try Ban()
        ban.desktop.open(.files)
        ban.desktop.updatePreferences { $0.colorScheme = .dark }
        ban.desktop.saveNow()
        let frame = ban.desktop.state.windows[0].frame
        let again = try Ban(ban.store)
        #expect(again.desktop.state.windows.map(\.frame) == [frame])
        #expect(again.desktop.preferences.colorScheme == .dark)
        again.dong()
        ban.dong()
        try Data("{hỏng".utf8).write(to: ban.store.url)
        #expect(ban.store.load() == nil)
        #expect(FileManager.default.fileExists(atPath: ban.store.url.deletingPathExtension().appendingPathExtension("bad.json").path))
    }

    @Test func rutCapKhongMatCuaSo() throws {
        let ban = try Ban()
        defer { ban.dong() }
        ban.desktop.open(.files)
        let frame = ban.desktop.state.windows[0].frame
        ban.di(CGPoint(x: frame.maxX - 60, y: frame.minY + 12))
        ban.desktop.send(.down(.left))
        ban.desktop.disconnected()
        #expect(!ban.desktop.state.isDragging)
        #expect(ban.desktop.state.windows[0].frame == frame)
    }

    @Test func khoaIphoneThiCheDesktop() throws {
        let ban = try Ban()
        defer { ban.dong() }
        ban.desktop.isLocked = true
        let cursor = ban.desktop.state.cursor
        ban.desktop.send(.move(delta: CGPoint(x: 50, y: 50), dt: 0.1))
        #expect(ban.desktop.state.cursor == cursor)
        ban.desktop.isLocked = false
    }

    @Test func fileNgoaiDocumentsBiTuChoi() throws {
        Documents.prepare()
        #expect(Documents.resolve("../Library/Preferences") == nil)
        #expect(Documents.resolve("Ghi chú")?.lastPathComponent == "Ghi chú")
        #expect(Documents.free("../../a.pdf", in: Documents.downloads).deletingLastPathComponent().lastPathComponent == "Tải về")
    }

    /// Nhấp tải hai lần liền: file đầu chưa kịp có trên đĩa thì file sau vẫn phải lấy tên khác.
    @Test func taiHaiFileCungTenKhongChungCho() {
        let name = "\(UUID().uuidString).pdf", first = Documents.free(name, in: Documents.downloads)
        let second = Documents.free(name, in: Documents.downloads, taken: [first])
        #expect(first.lastPathComponent == name && second != first)
        #expect(Documents.free(name, in: Documents.downloads, taken: [first, second]) != second)
    }

    @Test func thuMucTrenDesktopMoBangNhapDup() throws {
        let ban = try Ban()
        defer { ban.dong() }
        let folder = try ban.nut("Tải về")
        ban.nhap(folder)
        #expect(folder.isSelected && ban.desktop.state.windows.isEmpty)
        ban.nhap(CGPoint(x: 900, y: 500))
        #expect(!folder.isSelected)
        ban.nhap(folder, lan: 2)
        #expect(ban.desktop.state.windows.map(\.contentRef) == ["Tải về"])
        #expect(find(FilesView.self, in: ban.desktop.view)?.folder.lastPathComponent == "Tải về")
    }

    @Test func bieuTuongDuHinh() {
        for kind in WindowKind.apps + [.viewer] { #expect(UIImage(named: "icon-\(kind.rawValue)") != nil, "\(kind)") }
        for site in PinnedSite.all {
            #expect(UIImage(systemName: site.symbol) != nil, "\(site.name)")
            #expect(site.icon.hasPrefix("https://") && !site.host.isEmpty)
        }
    }

    @Test func lichXepDungThu() {
        // 1/12/2026 là thứ Ba; 1/2/2027 là thứ Hai, vừa khít bốn tuần
        #expect(CalendarView.days(of: Date(timeIntervalSince1970: 1_798_286_400)).prefix(2) == [nil, 1])
        #expect(CalendarView.days(of: Date(timeIntervalSince1970: 1_802_174_400)) == (1...28).map { Optional($0) })
    }

    /// Chữ thanh menu luôn trắng, nên dải trên của mọi hình nền phải đủ sẫm.
    @Test func chuTrangDocDuocTrenMoiHinhNen() throws {
        for wallpaper in Wallpaper.allCases {
            for dark in [false, true] {
                let image = try #require(wallpaper.image(size: CGSize(width: 1440, height: 810), dark: dark).cgImage?.cropping(to: CGRect(x: 0, y: 0, width: 1440, height: 29)))
                var bytes = [UInt8](repeating: 0, count: 1440 * 29 * 4)
                let space = try #require(CGColorSpace(name: CGColorSpace.sRGB))
                let drawn = bytes.withUnsafeMutableBytes { buffer in
                    let context = CGContext(
                        data: buffer.baseAddress, width: 1440, height: 29, bitsPerComponent: 8, bytesPerRow: 1440 * 4, space: space,
                        bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
                    context?.draw(image, in: CGRect(x: 0, y: 0, width: 1440, height: 29))
                    return context != nil
                }
                #expect(drawn)
                func linear(_ byte: UInt8) -> Double {
                    let value = Double(byte) / 255
                    return value <= 0.03928 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
                }
                let brightest = stride(from: 0, to: bytes.count, by: 4).map {
                    0.2126 * linear(bytes[$0]) + 0.7152 * linear(bytes[$0 + 1]) + 0.0722 * linear(bytes[$0 + 2])
                }.max() ?? 1
                #expect(1.05 / (brightest + 0.05) >= 4.5, "\(wallpaper) tối: \(dark)")
            }
        }
    }

    /// Màn 14 inch 16:10, 27 inch 2K và 34 inch siêu rộng; ảnh để người xem.
    @Test func desktopVuaCacCoManHinh() async throws {
        for (width, height, scale, name) in [(1920.0, 1200.0, 1.2, "20-man-14-inch"), (2560, 1440, 0.85, "21-man-27-inch"), (2560, 1080, 0.85, "22-man-34-sieu-rong"), (3440, 1440, 0.85, "23-man-34-sieu-rong-2k")] {
            let ban = try Ban(size: CGSize(width: width, height: height))
            defer { ban.dong() }
            ban.desktop.open(.settings)
            ban.nhap(try ban.nut(try #require(SettingsView.scales.first { $0.0 == scale }?.1)))
            #expect(ban.desktop.preferences.scale == scale)
            #expect(abs(Desk.unit - min(width / 1440, height / 810) * scale) < 0.001)
            // Đổi cỡ xong vẫn bấm trúng: nút nằm đúng chỗ con trỏ thấy
            ban.nhap(try ban.nut("Đóng"))
            #expect(ban.desktop.state.windows.isEmpty)
            ban.desktop.open(.files)
            ban.desktop.open(.settings)
            for window in ban.desktop.state.windows { #expect(window.frame == ban.desktop.state.maximizedArea) }
            // Màn rộng mấy thì cột nội dung Cài đặt cũng vừa tầm mắt, nằm giữa phần bên phải
            ban.window.layoutIfNeeded()
            let row = try #require(find(DexControl.self, in: ban.desktop.view) { $0.accessibilityLabel?.hasPrefix("Hình nền") == true }?.superview)
            let side = try #require(row.superview)
            #expect(row.bounds.width <= 640.u + 1 && abs(row.frame.midX - side.bounds.width / 2) < 1)
            try await Task.sleep(for: .seconds(1))
            try ban.chup(name)
        }
    }

    /// Từng app lúc vừa bấm trên Dock, rồi YouTube ở cỡ thường, có Dock, toàn màn hình và trên iPhone.
    /// Ảnh để người xem: không có mạng thì ảnh trống chứ test không trượt.
    @Test func chupAppVuaBamMo() async throws {
        let ban = try Ban()
        defer { ban.dong() }
        let dock = try #require(find(DockView.self, in: ban.desktop.view))
        func bam(_ name: String) throws {
            ban.window.layoutIfNeeded()
            ban.nhap(try #require(find(DexControl.self, in: dock) { $0.accessibilityLabel == name }))
            #expect(ban.desktop.state.windows.last?.frame == ban.desktop.state.maximizedArea, "\(name)")
            ban.di(CGPoint(x: 960, y: 700))
        }
        func cho(_ seconds: Int, _ done: () async -> Bool) async {
            for _ in 0..<seconds * 2 {
                if await done() { return }
                try? await Task.sleep(for: .milliseconds(500))
            }
        }
        for site in PinnedSite.all { _ = await SiteIcons.load(site) }
        for (name, file) in [("File", "30-bam-file"), ("Ghi chú", "31-bam-ghi-chu"), ("Cài đặt", "32-bam-cai-dat"), ("Trình duyệt", "33-bam-trinh-duyet")] {
            try bam(name)
            try await Task.sleep(for: .seconds(1))
            try ban.chup(file)
            for item in ban.desktop.state.windows { ban.desktop.close(item.id) }
        }
        try bam("YouTube")
        let tab = try #require(find(BrowserView.self, in: ban.desktop.view)?.current)
        func hoi(_ code: String) async -> Any? { try? await tab.webView.evaluateJavaScript(code) }
        try await Task.sleep(for: .seconds(1))
        await cho(15) { await hoi("!!document.querySelector('ytd-app #contents, ytd-app ytd-rich-grid-renderer')") as? Bool == true }
        await cho(30) { !tab.webView.isLoading }
        try await Task.sleep(for: .seconds(2))
        try ban.chup("34-youtube-vua-bam")
        ban.di(CGPoint(x: 960, y: 1080))
        try await Task.sleep(for: .seconds(1))
        try ban.chup("35-youtube-dock-hien")
        ban.di(CGPoint(x: 700, y: 500))
        tab.load(URLRequest(url: URL(string: "https://www.youtube.com/watch?v=aqz-KE-bpKQ")!))
        await cho(15) { await hoi("!!document.querySelector('#movie_player .ytp-fullscreen-button')") as? Bool == true }
        await cho(30) { !tab.webView.isLoading }
        try await Task.sleep(for: .seconds(4))
        try ban.chup("36-youtube-video")
        let nut = await hoi("""
            (() => { const r = document.querySelector('#movie_player .ytp-fullscreen-button')?.getBoundingClientRect()
            return r && r.width ? [(r.x + r.width / 2) / visualViewport.width, (r.y + r.height / 2) / visualViewport.height] : [] })()
            """) as? [Double] ?? []
        if nut.count == 2 {
            let web = tab.webView
            ban.nhap(web.convert(CGPoint(x: nut[0] * web.bounds.width, y: nut[1] * web.bounds.height), to: ban.desktop.view))
            await cho(5) { tab.isFullscreen }
            try await Task.sleep(for: .seconds(2))
        }
        try ban.chup("37-youtube-toan-man-hinh")
        tab.exitFullscreen()
        tab.load(URLRequest(url: URL(string: "https://www.google.com/")!))
        await cho(30) { tab.host == "www.google.com" && !tab.webView.isLoading }
        try await Task.sleep(for: .seconds(2))
        try ban.chup("48-google")
        let phone = try #require(Session.phone), window = try #require(phone.view.window), connected = Session.isConnected
        defer {
            phone.closePage()
            Session.isConnected = connected
        }
        Session.isConnected = false
        phone.browse(URL(string: "https://www.youtube.com/")!)
        try await Task.sleep(for: .seconds(8))
        try ban.chup("38-iphone-youtube", window)
    }

    /// Nhiều tab, tìm trong trang, phóng to trang, menu Trang và trang ghim; ảnh để người xem.
    @Test func chupTinhNangTrinhDuyet() async throws {
        if ProcessInfo.processInfo.environment["ANH_CHI_IPHONE"] == "1" { return }
        let ban = try Ban()
        defer { ban.dong() }
        for site in PinnedSite.all { _ = await SiteIcons.load(site) }
        let browser = try #require(ban.desktop.open(.web, "https://vi.wikipedia.org/wiki/H%C3%A0_N%E1%BB%99i") as? BrowserView)
        func xong() async throws {
            for _ in 0..<60 where browser.current.webView.isLoading || browser.current.host == nil { try await Task.sleep(for: .milliseconds(500)) }
            try await Task.sleep(for: .seconds(2))
        }
        try await xong()
        moc("wiki xong, tải \(browser.current.webView.isLoading)")
        browser.newTab()
        moc("tab mới xong")
        browser.load(URL(string: "https://vnexpress.net/")!)
        moc("gọi tải báo xong")
        try await xong()
        moc("báo xong, tải \(browser.current.webView.isLoading)")
        browser.togglePin()
        for _ in 0..<20 { try await Task.sleep(for: .milliseconds(500)); moc("logo \(PinnedSite.all.last?.icon ?? "không có")") }
        try await Task.sleep(for: .seconds(3))
        try ban.chup("49-ghim-trang")
        let first = try #require(browser.tabs.first)
        ban.nhap(try ban.nut(first.title))
        browser.openFind()
        ban.go("hồ gươm")
        try await Task.sleep(for: .seconds(2))
        try ban.chup("50-tim-trong-trang")
        ban.desktop.keyboard.press(KeyPress(key: .escape))
        for _ in 0..<3 { browser.zoom(1) }
        try await Task.sleep(for: .seconds(2))
        ban.nhap(try ban.nut("Trang"))
        try await Task.sleep(for: .seconds(1))
        try ban.chup("51-phong-to-menu-trang")
        ban.nhap(CGPoint(x: 1000, y: 900))
        browser.newTab()
        ban.di(CGPoint(x: 960, y: 1080))
        try await Task.sleep(for: .seconds(5))
        try ban.chup("52-trang-moi-co-ghim")
        // Trang chủ iPhone có cả trang vừa ghim
        let phone = try #require(Session.phone), window = try #require(phone.view.window), connected = Session.isConnected
        defer { Session.isConnected = connected }
        Session.isConnected = false
        phone.home.selectedIndex = 0
        #expect(find(UIControl.self, in: phone.view) { $0.accessibilityLabel == "vnexpress.net" } != nil)
        try await Task.sleep(for: .seconds(1))
        try ban.chup("53-iphone-trang-ghim", window)
    }

    /// Chụp để người xem so với macOS; không so điểm ảnh.
    @Test func chupGiaoDien() async throws {
        let ban = try Ban()
        defer { ban.dong() }
        Documents.prepare()
        let note = Documents.notes.appending(path: "Việc tuần này.txt"), pdf = Documents.downloads.appending(path: "Hợp đồng.pdf")
        try Data("Việc tuần này\n\nMua hub USB-C có HDMI\nGọi cho bên giao hàng\nXem lại bản kế hoạch".utf8).write(to: note)
        try UIGraphicsPDFRenderer(bounds: CGRect(x: 0, y: 0, width: 420, height: 594)).pdfData { context in
            context.beginPage()
            ("Hợp đồng mẫu" as NSString).draw(at: CGPoint(x: 40, y: 40), withAttributes: [.font: UIFont.boldSystemFont(ofSize: 24)])
        }.write(to: pdf)
        defer { for url in [note, pdf] { try? FileManager.default.removeItem(at: url) } }
        // Có mạng thì ảnh có logo thật; không có thì vẫn chụp hình tạm
        for site in PinnedSite.all { _ = await SiteIcons.load(site) }
        try await Task.sleep(for: .seconds(1))
        try ban.chup("1-trong")
        ban.desktop.open(.files)
        // Chạm đáy để gọi Dock
        ban.di(CGPoint(x: 900, y: 1080))
        ban.di(CGPoint(x: 900, y: 1020))
        try await Task.sleep(for: .seconds(1))
        try ban.chup("7-file")
        ban.nhap(try ban.nut("Tệp"))
        ban.di(CGPoint(x: 190, y: 100))
        try await Task.sleep(for: .seconds(1))
        try ban.chup("8-menu")
        ban.nhap(CGPoint(x: 1700, y: 700))
        ban.desktop.open(.files, "Tải về")
        ban.desktop.openFile(note)
        try await Task.sleep(for: .seconds(1))
        try ban.chup("2-ghi-chu")
        ban.desktop.openFile(pdf)
        try await Task.sleep(for: .seconds(1))
        try ban.chup("3-pdf")
        ban.desktop.open(.settings)
        ban.nhap(try ban.nut("Cửa sổ"))
        try await Task.sleep(for: .seconds(1))
        try ban.chup("4-cai-dat-menu")
        ban.nhap(CGPoint(x: 1700, y: 700))
        ban.desktop.updatePreferences { $0.colorScheme = .dark }
        ban.desktop.open(.web)
        ban.di(CGPoint(x: 700, y: 1080))
        ban.di(CGPoint(x: 700, y: 1030))
        try await Task.sleep(for: .seconds(1))
        try ban.chup("5-toi-trinh-duyet")
        ban.desktop.updatePreferences { $0.colorScheme = .light }
        ban.desktop.toggleSearch()
        ban.go("ta")
        try await Task.sleep(for: .seconds(1))
        try ban.chup("6-tim-nhanh")
        ban.desktop.toggleSearch()
        for item in ban.desktop.state.windows { ban.desktop.close(item.id) }
        ban.desktop.open(.web, "https://vi.wikipedia.org/")
        let wiki = try #require(find(BrowserView.self, in: ban.desktop.view)?.current.webView)
        for _ in 0..<60 where wiki.isLoading || wiki.estimatedProgress < 1 { try await Task.sleep(for: .milliseconds(500)) }
        try await Task.sleep(for: .seconds(2))
        try ban.chup("9-trang-web")
        let phone = try #require(Session.phone?.view.window), connected = Session.isConnected
        defer { Session.isConnected = connected }
        let screen = try #require(Session.phone)
        Session.isConnected = false
        for (i, name) in ["10-iphone-trang-chu", "12-iphone-file", "13-iphone-ghi-chu", "14-iphone-cai-dat"].enumerated() {
            screen.home.selectedIndex = i
            try await Task.sleep(for: .seconds(1))
            try ban.chup(name, phone)
        }
        let notes = try #require(screen.home.viewControllers?[2] as? UINavigationController)
        screen.home.selectedIndex = 2
        notes.pushViewController(NoteEditor(note), animated: false)
        try await Task.sleep(for: .seconds(1))
        try ban.chup("15-iphone-viet", phone)
        screen.home.selectedIndex = 0
        screen.browse(URL(string: "https://vi.wikipedia.org/")!)
        try await Task.sleep(for: .seconds(8))
        try ban.chup("16-iphone-trang-web", phone)
        screen.closePage()
        Session.isConnected = true
        try await Task.sleep(for: .seconds(1))
        try ban.chup("11-iphone-touchpad", phone)
        // Đủ năm nút, nút nào cũng bấm được, kể cả trên iPhone SE và mini (rộng 375, trừ lề 24)
        let row = try #require(find(UIButton.self, in: phone) { $0.accessibilityLabel == "Mở trên iPhone" }?.superview)
        #expect(row.subviews.count == 5 && row.subviews.allSatisfy { $0.bounds.width >= 44 })
        #expect(row.systemLayoutSizeFitting(UIView.layoutFittingCompressedSize).width <= 351)
    }
}
