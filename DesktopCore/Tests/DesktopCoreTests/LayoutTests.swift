@testable import DesktopCore
import Foundation
import Testing

@Test func luuRoiMoLaiNhuCu() throws {
    var state = DesktopState()
    let screen = CGSize(width: 1920, height: 1080)
    state.setScreen(screen, topInset: 29, bottomInset: 85)
    let web = state.open(.web, title: "Báo", contentRef: "https://vnexpress.net/", size: CGSize(width: 900, height: 500))
    state.open(.notes, title: "Ghi chú", contentRef: "a.txt", size: CGSize(width: 600, height: 400))
    state.toggle(web, .snappedRight)
    state.minimize(web)
    var preferences = DesktopPreferences()
    preferences.wallpaperID = "bien"
    preferences.colorScheme = .dark

    let layout = try DesktopLayout(decoding: DesktopLayout(state: state, preferences: preferences).encoded())
    #expect(layout.preferences == preferences)
    var restored = layout.state
    restored.setScreen(screen, topInset: 29, bottomInset: 85)
    #expect(restored.windows == state.windows)
    restored.focus(web)
    #expect(restored.windows.last?.presentation == .snappedRight)
}

@Test func coGiaoDienDuocNhoVaDocDuocFileBanCu() throws {
    var state = DesktopState(), preferences = DesktopPreferences()
    preferences.scale = 0.85
    state.setScreen(CGSize(width: 1920, height: 1080), scale: 0.85, topInset: 29, bottomInset: 85)
    state.open(.files, title: "File", size: CGSize(width: 800, height: 500))
    let data = try DesktopLayout(state: state, preferences: preferences).encoded()
    var restored = try DesktopLayout(decoding: data).state
    restored.setScreen(CGSize(width: 1920, height: 1080), scale: 0.85, topInset: 29, bottomInset: 85)
    #expect(restored.windows == state.windows)
    let old = String(decoding: data, as: UTF8.self).replacing(/"uiScale":[0-9.]+,?/, with: "").replacing(",}", with: "}")
    #expect(!old.contains("uiScale"))
    #expect(try DesktopLayout(decoding: Data(old.utf8)).preferences.scale == 1)
    preferences.scale = 9
    #expect(preferences.scale == 1.2)
}

/// File do bản 36 ghi: mọi cửa sổ phóng to đúng một lần, khung cũ còn để thu lại, nội dung giữ nguyên.
@Test func fileBanCuThiPhongToMotLan() throws {
    let screen = CGSize(width: 1920, height: 1080)
    // Khung đi qua phép co theo màn hình nên có sai số làm tròn
    func near(_ a: CGRect?, _ b: CGRect) -> Bool {
        guard let a else { return false }
        return abs(a.minX - b.minX) + abs(a.minY - b.minY) + abs(a.width - b.width) + abs(a.height - b.height) < 0.01
    }
    func onScreen(_ data: Data) throws -> DesktopState {
        var state = try DesktopLayout(decoding: data).state
        state.setScreen(screen, topInset: 29, bottomInset: 80)
        return state
    }
    var before = DesktopState()
    before.setScreen(screen, topInset: 29, bottomInset: 80)
    let web = before.open(.web, title: "YouTube", contentRef: "https://www.youtube.com/", size: CGSize(width: 1040, height: 680))
    let note = before.open(.notes, title: "Việc", contentRef: "Ghi chú/Việc.txt", size: CGSize(width: 960, height: 560))
    let half = before.open(.files, title: "File", size: CGSize(width: 800, height: 510))
    let small = [web, note, half].map { before.window($0)!.frame }
    before.toggle(half, .snappedLeft)
    before.minimize(note)
    let new = String(decoding: try DesktopLayout(state: before, preferences: .init()).encoded(), as: UTF8.self)
    let old = new.replacingOccurrences(of: #""schemaVersion":2"#, with: #""schemaVersion":1"#)
    #expect(old != new)

    var state = try onScreen(Data(old.utf8))
    #expect(state.windows.map(\.id) == before.windows.map(\.id) && state.windows.map(\.contentRef) == before.windows.map(\.contentRef))
    #expect(state.windows.map(\.title) == before.windows.map(\.title))
    #expect(state.window(note)?.presentation == .minimized)
    state.focus(note)
    for (id, frame) in zip([web, note, half], small) {
        #expect(state.window(id)?.presentation == .maximized && state.window(id)?.frame == state.maximizedArea)
        state.toggle(id, .maximized)
        #expect(state.window(id)?.presentation == .normal && near(state.window(id)?.frame, frame))
    }

    // Người dùng đã tự thu lại: lần sau mở vẫn nhỏ, bấm trên Dock chỉ đưa lên trước
    var again = try onScreen(DesktopLayout(state: state, preferences: .init()).encoded())
    #expect(again.windows.map(\.id) == state.windows.map(\.id) && again.windows.allSatisfy { $0.presentation == .normal })
    again.focus(web)
    #expect(again.activeWindowID == web && near(again.window(web)?.frame, small[0]))
}

/// Cửa sổ nhiều tab mở lại đủ tab; quá số trang cho phép thì bớt tab của cửa sổ dưới, không bỏ tab đang xem.
@Test func nhoMoiTab() throws {
    var state = DesktopState()
    state.setScreen(CGSize(width: 1440, height: 900))
    let refs = (1...4).map { "https://trang\($0).vn/" }, size = CGSize(width: 500, height: 400)
    let low = state.open(.web, title: "dưới", size: size), high = state.open(.web, title: "trên", size: size)
    for id in [low, high] { state.update(id, title: "x", contentRef: refs[3], tabs: refs) }
    #expect(state.window(low)?.pages == 4)
    let data = try DesktopLayout(state: state, preferences: .init()).encoded()
    let windows = try DesktopLayout(decoding: data).windows
    #expect(windows.map(\.tabs) == [[refs[0], refs[3]], refs])
    #expect(windows.map(\.contentRef) == [refs[3], refs[3]])
}

@Test func coTrangTheoTenMien() throws {
    var preferences = DesktopPreferences()
    #expect(preferences.zoom(for: "a.vn") == 1 && preferences.zoom(for: nil) == 1)
    preferences.zoom("a.vn", step: 1)
    #expect(preferences.zoom(for: "a.vn") == 1.1 && preferences.zoom(for: "b.vn") == 1)
    for _ in 0..<20 { preferences.zoom("a.vn", step: 1) }
    #expect(preferences.zoom(for: "a.vn") == 2.5)
    for _ in 0..<20 { preferences.zoom("a.vn", step: -1) }
    #expect(preferences.zoom(for: "a.vn") == 0.5)
    preferences.pins = [Pin(name: "Báo", url: "https://a.vn/")]
    let layout = try DesktopLayout(decoding: DesktopLayout(state: DesktopState(), preferences: preferences).encoded())
    #expect(layout.preferences == preferences)
    preferences.zoom("a.vn", step: 0)
    #expect(preferences.zooms == [:])
    preferences.zooms = ["a.vn": 99]
    #expect(try DesktopLayout(decoding: DesktopLayout(state: DesktopState(), preferences: preferences).encoded()).preferences.zoom(for: "a.vn") == 2.5)
}

@Test func fileHongThiNemLoi() throws {
    let good = String(decoding: try DesktopLayout(state: DesktopState(), preferences: .init()).encoded(), as: UTF8.self)
    #expect(throws: Never.self) { try DesktopLayout(decoding: Data(good.utf8)) }
    for bad in ["", "{", "[]", good.replacingOccurrences(of: #""schemaVersion":2"#, with: #""schemaVersion":99"#)] {
        #expect(throws: (any Error).self) { try DesktopLayout(decoding: Data(bad.utf8)) }
    }
}

@Test func quaSauTrangWebThiGiuSauTrangTrenCung() throws {
    var state = DesktopState()
    state.setScreen(CGSize(width: 1440, height: 900))
    for i in 0..<8 { state.open(.web, title: "\(i)", size: CGSize(width: 500, height: 400)) }
    state.open(.notes, title: "n", size: CGSize(width: 500, height: 400))
    var preferences = DesktopPreferences()
    preferences.dockIconSize = 1000
    let layout = try DesktopLayout(decoding: DesktopLayout(state: state, preferences: preferences).encoded())
    #expect(layout.windows.map(\.title) == ["2", "3", "4", "5", "6", "7", "n"])
    #expect(layout.preferences.dockIconSize == 58)
}
