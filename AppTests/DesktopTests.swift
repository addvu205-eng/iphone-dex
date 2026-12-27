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
        #expect(item.kind == .files)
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
        try await Task.sleep(for: .seconds(1))
        try ban.chup("1-trong")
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
        ban.di(CGPoint(x: 700, y: 1030))
        try await Task.sleep(for: .seconds(1))
        try ban.chup("5-toi-trinh-duyet")
        ban.desktop.updatePreferences { $0.colorScheme = .light }
        ban.desktop.toggleSearch()
        ban.go("ta")
        try await Task.sleep(for: .seconds(1))
        try ban.chup("6-tim-nhanh")
    }
}
