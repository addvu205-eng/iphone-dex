import DesktopCore
import Foundation

/// Bố cục trong máy. File hỏng thì giữ lại thành `.bad.json` và mở desktop trống.
struct DesktopLayoutStore {
    var url = URL.applicationSupportDirectory.appending(path: "desktop-layout.json")

    func load() -> DesktopLayout? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        if let layout = try? DesktopLayout(decoding: data) { return layout }
        let bad = url.deletingPathExtension().appendingPathExtension("bad.json")
        try? FileManager.default.removeItem(at: bad)
        try? FileManager.default.moveItem(at: url, to: bad)
        return nil
    }

    func save(_ layout: DesktopLayout) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        // Địa chỉ trang đang mở là chuyện riêng: khóa máy thì file cũng khóa
        try layout.encoded().write(to: url, options: [.atomic, .completeFileProtectionUnlessOpen])
    }
}
