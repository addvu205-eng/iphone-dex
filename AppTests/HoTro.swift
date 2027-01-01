import DesktopCore
import Foundation
import Testing
import UIKit
import WebKit
@testable import IphoneDex

/// Mọi test dùng chung `Session` và kho trang web, nên chạy lần lượt.
@Suite(.serialized) @MainActor struct AppTests {}

/// Chờ tối đa 60 giây cho tới khi điều kiện đúng: máy ảo có lúc mất 24 giây mới mở xong tiến trình web.
@MainActor func waitUntil(sourceLocation: SourceLocation = #_sourceLocation, _ condition: () async throws -> Bool) async throws {
    for _ in 0..<600 {
        if try await condition() { return }
        try await Task.sleep(for: .milliseconds(100))
    }
    let done = try await condition()
    try #require(done, "Chờ 60 giây không thấy", sourceLocation: sourceLocation)
}

@MainActor func find<T: UIView>(_ type: T.Type, in view: UIView, where match: (T) -> Bool = { _ in true }) -> T? {
    if let view = view as? T, match(view) { return view }
    for item in view.subviews {
        if let found = find(type, in: item, where: match) { return found }
    }
    return nil
}

/// Chỉ để đo: báo khi luồng chính đứng quá 3 giây, máy build thấy tệp thì chụp trạng thái tiến trình.
nonisolated func canhTreo() {
    Thread.detachNewThread {
        while true {
            let done = DispatchSemaphore(value: 0), start = Date()
            DispatchQueue.main.async { done.signal() }
            while done.wait(timeout: .now() + 3) == .timedOut {
                print("DO luồng chính đứng \(Int(-start.timeIntervalSinceNow)) giây")
                try? Data().write(to: URL(filePath: "/tmp/treo-dex"))
            }
            Thread.sleep(forTimeInterval: 0.5)
        }
    }
}
let canh: Void = canhTreo()
func moc(_ text: String) { print("DO \(Date().formatted(.iso8601)) \(text)") }

/// Desktop 1920×1080 trong một cửa sổ thường, điều khiển đúng bằng đường của touchpad và bàn phím.
@MainActor final class Ban {
    let desktop: DesktopViewController
    let window: UIWindow
    let store: DesktopLayoutStore

    init(_ store: DesktopLayoutStore? = nil, size: CGSize = CGSize(width: 1920, height: 1080)) throws {
        self.store = store ?? DesktopLayoutStore(url: URL.temporaryDirectory.appending(path: UUID().uuidString + ".json"))
        _ = canh
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        desktop = DesktopViewController(store: self.store)
        Session.desktop = desktop
        window = UIWindow(windowScene: scene)
        window.frame = CGRect(origin: .zero, size: size)
        window.rootViewController = desktop
        window.isHidden = false
        window.layoutIfNeeded()
        #expect(desktop.view.bounds.size == size)
    }

    func dong() {
        for item in desktop.state.windows { desktop.close(item.id) }
        window.isHidden = true
        window.rootViewController = nil
    }

    func di(_ point: CGPoint) {
        window.layoutIfNeeded()
        for _ in 0..<3 {
            let now = desktop.state.cursor, gain = 0.85 * desktop.state.sensitivity * desktop.state.unit
            desktop.send(.move(delta: CGPoint(x: (point.x - now.x) / gain, y: (point.y - now.y) / gain), dt: 1000))
        }
    }

    func nhap(_ point: CGPoint, _ button: PointerButton = .left, lan: Int = 1) {
        di(point)
        for _ in 0..<lan {
            desktop.send(.down(button))
            desktop.send(.up(button))
        }
    }

    func nhap(_ view: UIView, _ button: PointerButton = .left, lan: Int = 1) {
        nhap(view.convert(CGPoint(x: view.bounds.midX, y: view.bounds.midY), to: desktop.view), button, lan: lan)
    }

    func nut(_ name: String) throws -> DexControl {
        // Thanh menu và Dock vừa dựng lại thì chưa có khung
        window.layoutIfNeeded()
        return try #require(find(DexControl.self, in: desktop.view) { $0.accessibilityLabel == name && !$0.isHidden })
    }

    func keo(_ from: CGPoint, _ to: CGPoint) {
        di(from)
        desktop.send(.down(.left))
        di(CGPoint(x: (from.x + to.x) / 2, y: (from.y + to.y) / 2))
        di(to)
        desktop.send(.up(.left))
    }

    /// Gõ từng ký tự vào ô ẩn, như bàn phím iPhone.
    func go(_ text: String) {
        let secure = desktop.keyboard.webTarget?.kind == .password
        for character in text {
            if secure { find(UITextField.self, in: desktop.keyboard)?.insertText(String(character)) } else {
                find(UITextView.self, in: desktop.keyboard)?.insertText(String(character))
            }
        }
    }

    func chup(_ name: String, _ other: UIWindow? = nil) throws {
        let window = other ?? self.window
        guard let folder = ProcessInfo.processInfo.environment["ANH_CHUP"] else { return }
        if other == nil, ProcessInfo.processInfo.environment["ANH_CHI_IPHONE"] == "1" { return }
        moc("chụp \(name)")
        defer { moc("xong \(name)") }
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        format.preferredRange = .standard
        let data = UIGraphicsImageRenderer(size: window.bounds.size, format: format).jpegData(withCompressionQuality: 0.78) { _ in
            window.drawHierarchy(in: window.bounds, afterScreenUpdates: true)
        }
        try data.write(to: URL(filePath: folder).appending(path: name + ".jpg"))
    }
}
