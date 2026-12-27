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

@Test func fileHongThiNemLoi() throws {
    let good = String(decoding: try DesktopLayout(state: DesktopState(), preferences: .init()).encoded(), as: UTF8.self)
    #expect(throws: Never.self) { try DesktopLayout(decoding: Data(good.utf8)) }
    for bad in ["", "{", "[]", good.replacingOccurrences(of: #""schemaVersion":1"#, with: #""schemaVersion":99"#)] {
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
