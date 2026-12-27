import DesktopCore
import GameController

/// Chuột Bluetooth hoặc cắm qua hub, đọc thẳng qua GameController.
/// iPhone không đưa chuột vào đây thì còn đường AssistiveTouch trong `TouchpadView`.
@MainActor final class MouseInput {
    private static var lastEvent = Date.distantPast
    /// Vừa nhận sự kiện trực tiếp: bỏ đường AssistiveTouch để không di hai lần.
    static var isDirect: Bool { Date().timeIntervalSince(lastEvent) < 0.4 }

    var onInput: ((PointerInput) -> Void)?
    var onChange: (() -> Void)?
    private(set) var status = "Chưa thấy chuột"
    private var pending = CGPoint.zero
    private var lastMove = Date()
    private var isQueued = false

    init() {
        for name in [Notification.Name.GCMouseDidConnect, .GCMouseDidDisconnect] {
            NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.attach() }
            }
        }
        attach()
    }

    private func attach(retries: Int = 5) {
        let mice = GCMouse.mice()
        let inputs = mice.compactMap(\.mouseInput)
        status = mice.isEmpty ? "Chưa thấy chuột" : inputs.isEmpty ? "Đã nối, chờ iPhone cho phép đọc" : "Đang dùng \(mice.first?.vendorName ?? "chuột")"
        onChange?()
        inputs.forEach(listen)
        // Chuột vừa nối có thể chưa có `mouseInput`
        guard inputs.count < mice.count, retries > 0 else { return }
        Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(500))
            self?.attach(retries: retries - 1)
        }
    }

    private func listen(_ input: GCMouseInput) {
        input.mouseMovedHandler = { [weak self] _, x, y in
            MainActor.assumeIsolated { self?.moved(x, y) }
        }
        input.leftButton.pressedChangedHandler = { [weak self] _, _, down in
            MainActor.assumeIsolated { self?.pressed(.left, down) }
        }
        input.rightButton?.pressedChangedHandler = { [weak self] _, _, down in
            MainActor.assumeIsolated { self?.pressed(.right, down) }
        }
        input.scroll.valueChangedHandler = { [weak self] _, x, y in
            MainActor.assumeIsolated {
                guard x != 0 || y != 0 else { return }
                Self.lastEvent = Date()
                self?.onInput?(.scroll(delta: CGPoint(x: CGFloat(x) * 12, y: CGFloat(-y) * 12)))
            }
        }
    }

    /// Chuột báo tới 1000 lần mỗi giây: cộng dồn, mỗi lượt main thread di con trỏ một lần.
    private func moved(_ x: Float, _ y: Float) {
        Self.lastEvent = Date()
        pending = CGPoint(x: pending.x + CGFloat(x), y: pending.y - CGFloat(y))
        guard !isQueued else { return }
        isQueued = true
        DispatchQueue.main.async { [weak self] in self?.flush() }
    }

    private func flush() {
        isQueued = false
        guard pending != .zero else { return }
        let now = Date()
        onInput?(.move(delta: pending, dt: min(0.05, max(0.001, now.timeIntervalSince(lastMove)))))
        (pending, lastMove) = (.zero, now)
    }

    private func pressed(_ button: PointerButton, _ down: Bool) {
        Self.lastEvent = Date()
        flush()
        onInput?(down ? .down(button) : .up(button))
    }
}
