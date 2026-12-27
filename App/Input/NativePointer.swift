import DesktopCore
import UIKit

/// Đưa con trỏ vào view của app trên màn hình rời, nơi hệ thống không gửi chạm.
@MainActor final class NativePointer {
    private weak var hovered: DexControl?
    private weak var pressed: DexControl?
    private weak var text: DesktopTextView?
    /// Đang giữ một nút hoặc bôi đen chữ của app.
    var isBusy: Bool { pressed != nil || text != nil }

    /// `true` khi trúng nút hoặc ô chữ.
    @discardableResult
    func handle(_ event: PointerEvent, in root: UIView) -> Bool {
        let hit = event.phase == .cancel ? nil : root.hitTest(event.point, with: nil)
        let control = hit?.ancestor(DexControl.self).flatMap { $0.isEnabled ? $0 : nil }
        switch event.phase {
        case .move:
            if let pressed {
                pressed.isHighlighted = control === pressed
                pressed.dragged(to: pressed.convert(event.point, from: root))
                return true
            }
            if let text {
                text.select(to: text.convert(event.point, from: root))
                return true
            }
            hover(control)
            return control != nil
        case .down:
            hover(control)
            guard event.button == .left else { return control != nil }
            if let control {
                pressed = control
                control.clicks = event.clickCount
                control.isHighlighted = true
                control.pressed(at: control.convert(event.point, from: root))
                return true
            }
            guard let field = hit?.ancestor(DesktopTextView.self) else { return false }
            text = field
            field.begin(at: field.convert(event.point, from: root), clicks: event.clickCount, extend: event.modifiers.contains(.shift))
            return true
        case .up:
            defer { (pressed, text) = (nil, nil) }
            guard let pressed else { return text != nil }
            pressed.isHighlighted = false
            if control === pressed { pressed.sendActions(for: .touchUpInside) }
            return true
        case .cancel:
            pressed?.isHighlighted = false
            (pressed, text) = (nil, nil)
            hover(nil)
            return false
        }
    }

    private func hover(_ control: DexControl?) {
        guard control !== hovered else { return }
        hovered?.hovered = false
        control?.hovered = true
        hovered = control
    }

    func scroll(by delta: CGPoint, at point: CGPoint, in root: UIView) {
        var view = root.hitTest(point, with: nil)
        while let current = view {
            if let scroll = current as? UIScrollView, scroll.isScrollEnabled {
                let inset = scroll.adjustedContentInset, old = scroll.contentOffset
                let x = max(-inset.left, min(old.x + delta.x, scroll.contentSize.width + inset.right - scroll.bounds.width))
                let y = max(-inset.top, min(old.y + delta.y, scroll.contentSize.height + inset.bottom - scroll.bounds.height))
                let new = CGPoint(
                    x: scroll.contentSize.width > scroll.bounds.width ? x : old.x, y: scroll.contentSize.height > scroll.bounds.height ? y : old.y)
                if new != old {
                    scroll.setContentOffset(new, animated: false)
                    return
                }
            }
            view = current.superview
        }
    }
}
