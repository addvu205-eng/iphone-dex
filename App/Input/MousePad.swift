import DesktopCore
import UIKit
import UIKit.UIGestureRecognizerSubclass

/// Nền của màn touchpad, nhận chuột đi qua AssistiveTouch ở mọi chỗ, kể cả trên hàng nút.
/// Không dùng `UIHoverGestureRecognizer`: Apple ghi nó không chạy trên iPhone.
/// shortcut: ở đường này con trỏ iPhone chạm mép màn hình thì con trỏ desktop đứng lại; chỉ GameController cho độ dịch chuyển thô.
final class MousePad: UIView, UIPointerInteractionDelegate {
    var onInput: ((PointerInput) -> Void)?
    private var last: CGPoint?

    override init(frame: CGRect) {
        super.init(frame: frame)
        addInteraction(UIPointerInteraction(delegate: self))
        addGestureRecognizer(MouseClicks(self))
        let wheel = UIPanGestureRecognizer(target: self, action: #selector(wheeled))
        wheel.allowedScrollTypesMask = .all
        wheel.allowedTouchTypes = []
        addGestureRecognizer(wheel)
    }
    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    @objc private func wheeled(_ gesture: UIPanGestureRecognizer) {
        let delta = gesture.translation(in: self)
        gesture.setTranslation(.zero, in: self)
        if delta != .zero { onInput?(.scroll(delta: CGPoint(x: -delta.x, y: -delta.y))) }
    }

    fileprivate func moved(to point: CGPoint) {
        defer { last = point }
        guard let old = last, old != point else { return }
        onInput?(.move(delta: CGPoint(x: point.x - old.x, y: point.y - old.y), dt: 1 / 60))
    }

    func pointerInteraction(_ interaction: UIPointerInteraction, regionFor request: UIPointerRegionRequest, defaultRegion: UIPointerRegion) -> UIPointerRegion? {
        moved(to: request.location)
        return defaultRegion
    }

    /// Người dùng nhìn con trỏ trên màn hình rời, không cần thêm một con trỏ trên iPhone.
    func pointerInteraction(_ interaction: UIPointerInteraction, styleFor region: UIPointerRegion) -> UIPointerStyle? { .hidden() }

    func pointerInteraction(_ interaction: UIPointerInteraction, willExit region: UIPointerRegion, animator: any UIPointerInteractionAnimating) { last = nil }
}

/// Nhấp chuột là của desktop: nhận ngay từ lúc nhấn, để nút trên iPhone nằm dưới con trỏ không bị bấm nhầm.
private final class MouseClicks: UIGestureRecognizer {
    private var button = PointerButton.left
    private var isDown = false
    private weak var pad: MousePad?

    init(_ pad: MousePad) {
        self.pad = pad
        super.init(target: nil, action: nil)
        allowedTouchTypes = [NSNumber(value: UITouch.TouchType.indirectPointer.rawValue)]
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        guard state == .possible, let touch = touches.first else { return }
        state = .began
        button = event.buttonMask.contains(.secondary) ? .right : .left
        isDown = true
        pad?.moved(to: touch.location(in: pad))
        pad?.onInput?(.down(button))
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent) {
        guard let touch = touches.first else { return }
        state = .changed
        pad?.moved(to: touch.location(in: pad))
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) {
        release(.up(button))
        state = .ended
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) {
        release(.cancel)
        state = .cancelled
    }

    private func release(_ input: PointerInput) {
        guard isDown else { return }
        isDown = false
        pad?.onInput?(input)
    }

    /// Bánh xe đang trôi theo quán tính không được nuốt cú nhấp.
    override func canBePrevented(by preventingGestureRecognizer: UIGestureRecognizer) -> Bool { false }

    /// Cử chỉ bị dừng giữa chừng thì không có `touchesEnded`: nhả nút ở đây, không thì kẹt.
    override func reset() {
        super.reset()
        release(.cancel)
    }
}
