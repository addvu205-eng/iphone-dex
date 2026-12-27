import DesktopCore
import Testing
import UIKit
import WebKit
@testable import IphoneDex

/// App dùng ngay trên iPhone khi chưa cắm màn hình (FR-030).
extension AppTests {
    @Test func iphoneCoDuBonMuc() async throws {
        try await waitUntil { Session.phone?.view.window != nil }
        let phone = try #require(Session.phone)
        #expect(!Session.isConnected && !phone.home.view.isHidden)
        #expect(phone.home.viewControllers?.map { $0.tabBarItem.title } == ["Trang chủ", "File", "Ghi chú", "Cài đặt"])
        defer { phone.home.selectedIndex = 0 }
        for i in 1..<4 {
            phone.home.selectedIndex = i
            phone.view.layoutIfNeeded()
            let list = try #require((phone.home.selectedViewController as? UINavigationController)?.topViewController as? UITableViewController)
            #expect(list.view.window != nil)
        }
        // Mục File thấy đúng hai thư mục desktop dùng, và không cho xóa
        let files = try #require((phone.home.viewControllers?[1] as? UINavigationController)?.topViewController as? PhoneFiles)
        #expect(Set(["Ghi chú", "Tải về"]).isSubset(of: files.urls.map(\.lastPathComponent)))
        for (i, url) in files.urls.enumerated() where Documents.isFixed(url) {
            #expect(files.tableView(files.tableView, trailingSwipeActionsConfigurationForRowAt: IndexPath(row: i, section: 0))?.actions.isEmpty == true)
        }
    }

    @Test func ghiChuVietTrenIphoneSangDesktopConNguyen() throws {
        let ban = try Ban()
        defer { ban.dong() }
        let phone = try #require(Session.phone), notes = try #require(phone.home.viewControllers?[2] as? UINavigationController)
        let page = NoteEditor(try Documents.newNote(), isNew: true)
        notes.pushViewController(page, animated: false)
        page.loadViewIfNeeded()
        func go(_ text: String) {
            page.editor.text = text
            page.textViewDidChange(page.editor)
        }
        let name = "Mua sắm \(UUID().uuidString.prefix(6))"
        go(name + "\nsữa")
        page.save()
        let file = page.file
        defer { try? FileManager.default.removeItem(at: file) }
        #expect(file.lastPathComponent == name + ".txt")
        #expect(Documents.noteText(file) == name + "\nsữa")

        // Desktop đang mở sẵn ghi chú đó, rồi iPhone sửa tiếp
        ban.desktop.openFile(file)
        let desk = try #require(find(NotesView.self, in: ban.desktop.view))
        go(name + "\nsữa\ntrứng")
        phone.home.leave()
        #expect(notes.viewControllers.count == 1)
        phone.connectionChanged()
        #expect(desk.text == name + "\nsữa\ntrứng")
        ban.go("!")
        ban.desktop.saveNow()
        let saved = try #require(Documents.noteText(file))
        #expect(saved.contains("trứng") && saved.contains("!"))
    }

    @Test func fileHongTrenIphoneKhongBiGhiDe() throws {
        Documents.prepare()
        let bad = Data([0xff, 0xfe, 0x00, 0xc3, 0x28]), url = Documents.notes.appending(path: "hong-iphone.txt")
        try bad.write(to: url)
        defer { try? FileManager.default.removeItem(at: url) }
        let page = NoteEditor(url)
        page.loadViewIfNeeded()
        #expect(page.editor.isHidden)
        page.save()
        #expect(try Data(contentsOf: url) == bad)
    }

    @Test func doiCaiDatTrenIphoneGiuNguyenCuaSo() throws {
        let ban = try Ban()
        ban.desktop.open(.files)
        ban.desktop.saveNow()
        let frames = ban.desktop.state.windows.map(\.frame)
        // Mở lại app mà chưa cắm màn hình
        let desktop = DesktopViewController(store: ban.store)
        desktop.updatePreferences { $0.dockIconSize = 40 }
        desktop.saveNow()
        #expect(!desktop.isViewLoaded)
        #expect(ban.store.load()?.preferences.dockIconSize == 40)
        #expect(ban.store.load()?.state.windows.map(\.frame) == frames)
        ban.dong()
        // Chưa từng cắm màn hình thì cài đặt vẫn được lưu
        let store = DesktopLayoutStore(url: URL.temporaryDirectory.appending(path: UUID().uuidString + ".json"))
        let first = DesktopViewController(store: store)
        first.updatePreferences { $0.colorScheme = .dark }
        first.saveNow()
        #expect(store.load()?.preferences.colorScheme == .dark)
    }

    @Test func camManHinhThiTrangDangXemSangDesktop() async throws {
        let ban = try Ban()
        let phone = try #require(Session.phone), connected = Session.isConnected
        defer {
            Session.isConnected = connected
            ban.dong()
        }
        Session.isConnected = false
        phone.browse(URL(string: "https://example.com/")!)
        let web = try #require(find(WKWebView.self, in: phone.view))
        #expect(web.configuration.defaultWebpagePreferences.preferredContentMode == .mobile && web.configuration.userContentController.userScripts.isEmpty)
        Session.isConnected = true
        #expect(find(WKWebView.self, in: phone.view) == nil && phone.home.view.isHidden)
        #expect(ban.desktop.state.windows.map(\.kind) == [.web] && WebTab.liveCount == 1)
        try await waitUntil { find(WKWebView.self, in: ban.desktop.view)?.url?.host() == "example.com" }
    }
}
