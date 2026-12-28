import Accessibility
import DesktopCore
import GameController
import UIKit

/// Chuột Bluetooth hoặc cắm qua hub. iPhone chỉ nhận chuột khi bật AssistiveTouch, rồi đưa vào bằng hai đường:
/// thẳng qua GameController, và qua con trỏ AssistiveTouch trong `MousePad`.
@MainActor final class MouseInput {
    var onInput: ((PointerInput) -> Void)?
    var onChange: (() -> Void)?
    /// Đã nhận được sự kiện thật, không chỉ thấy tên chuột.
    private(set) var isWorking = false
    private var name: String?
    private var merge = MouseMerge()
    private var pending = CGPoint.zero
    private var lastMove = Date()
    private var isQueued = false

    var status: String { isWorking ? "Đang dùng \(name ?? "chuột")" : name.map { "Đã thấy \($0) nhưng chưa có tín hiệu" } ?? "Chưa thấy chuột" }

    init() {
        // Bật AssistiveTouch ở app Cài đặt xong, quay lại thì tìm chuột lần nữa
        for name in [Notification.Name.GCMouseDidConnect, .GCMouseDidDisconnect, UIApplication.didBecomeActiveNotification] {
            NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.attach() }
            }
        }
        attach()
    }

    func attach(retries: Int = 5) {
        let mice = GCMouse.mice()
        let inputs = mice.compactMap(\.mouseInput)
        name = mice.first.map { $0.vendorName ?? "chuột" }
        if mice.isEmpty {
            // Chuột tắt khi đang giữ nút, dù nút đó tới bằng đường nào
            if merge.isHolding { onInput?(.cancel) }
            (merge, isWorking) = (MouseMerge(), false)
        }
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
            MainActor.assumeIsolated { self?.receive(down ? .down(.left) : .up(.left), isDirect: true) }
        }
        input.rightButton?.pressedChangedHandler = { [weak self] _, _, down in
            MainActor.assumeIsolated { self?.receive(down ? .down(.right) : .up(.right), isDirect: true) }
        }
        input.scroll.valueChangedHandler = { [weak self] _, x, y in
            MainActor.assumeIsolated {
                guard x != 0 || y != 0 else { return }
                self?.receive(.scroll(delta: CGPoint(x: CGFloat(x) * 12, y: CGFloat(-y) * 12)), isDirect: true)
            }
        }
    }

    /// Chuột báo tới 1000 lần mỗi giây: cộng dồn, mỗi lượt main thread di con trỏ một lần.
    private func moved(_ x: Float, _ y: Float) {
        pending = CGPoint(x: pending.x + CGFloat(x), y: pending.y - CGFloat(y))
        guard !isQueued else { return }
        isQueued = true
        DispatchQueue.main.async { [weak self] in
            self?.isQueued = false
            self?.flush()
        }
    }

    private func flush() {
        guard pending != .zero else { return }
        let now = Date(), delta = pending, dt = min(0.05, max(0.001, now.timeIntervalSince(lastMove)))
        (pending, lastMove) = (.zero, now)
        receive(.move(delta: delta, dt: dt), isDirect: true)
    }

    /// Mọi sự kiện chuột của cả hai đường đi qua đây.
    func receive(_ input: PointerInput, isDirect: Bool) {
        flush()  // con trỏ phải tới nơi rồi mới nhấp
        guard merge.accept(input, isDirect: isDirect) else { return }
        if !isWorking {
            isWorking = true
            onChange?()
        }
        onInput?(input)
    }

    // MARK: Hướng dẫn

    static let guide = """
        iPhone chỉ nhận chuột khi bật AssistiveTouch. Ghép chuột trong mục Bluetooth thôi thì chưa đủ.

        1. Bật chuột, giữ nút ghép đôi (thường ở mặt dưới) tới khi đèn nháy.
        2. Bấm “Mở Cài đặt” ở dưới, bật công tắc AssistiveTouch.
        3. Cũng ở trang đó: chạm Thiết bị, Thiết bị Bluetooth, rồi chọn tên chuột.
        4. Thấy chấm tròn chạy theo chuột thì quay lại app này.

        Tự tìm: Cài đặt → Trợ năng → Cảm ứng → AssistiveTouch.
        """

    static func showGuide() {
        PhonePrompts.confirm("Nối chuột Bluetooth", guide, button: "Mở Cài đặt") { yes in
            guard yes else { return }
            Task {
                do { try await AccessibilitySettings.openSettings(for: .assistiveTouch) } catch {
                    PhonePrompts.alert("Chưa mở được Cài đặt", "Hãy tự mở app Cài đặt của iPhone, vào Trợ năng → Cảm ứng → AssistiveTouch.")
                }
            }
        }
    }
}

extension Notification.Name {
    static let mouseChanged = Notification.Name("mouseChanged")
}
