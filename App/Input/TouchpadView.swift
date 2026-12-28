import DesktopCore
import UIKit

final class TouchpadView: UIView {
    var onInput: ((PointerInput) -> Void)?
    private var pad = Touchpad()
    private var ids: [UITouch: Int] = [:]
    private var nextID = 0
    private var velocity = CGPoint.zero
    private var lastScroll = 0.0
    private var link: CADisplayLink?
    private let tap = UIImpactFeedbackGenerator(style: .light)

    override init(frame: CGRect) {
        super.init(frame: frame)
        isMultipleTouchEnabled = true
        isAccessibilityElement = true
        accessibilityLabel = "Touchpad"
        accessibilityHint = "Một ngón di con trỏ, chạm để nhấp. Hai ngón cuộn, chạm hai ngón để nhấp phải."
        accessibilityTraits = .allowsDirectInteraction
        accessibilityCustomActions = [("Nhấp", PointerButton.left), ("Nhấp phải", .right)].map { name, button in
            UIAccessibilityCustomAction(name: name) { [weak self] _ in
                self?.onInput?(.down(button))
                self?.onInput?(.up(button))
                return true
            }
        }
    }
    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        stopGliding()
        // Nhấp chuột do `MousePad` nhận, ở đây chỉ có ngón tay
        for touch in touches where touch.type != .indirectPointer {
            nextID += 1
            ids[touch] = nextID
            send(pad.began(id: nextID, at: touch.location(in: self), time: touch.timestamp), at: touch.timestamp)
        }
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        let points = Dictionary(uniqueKeysWithValues: touches.compactMap { touch in ids[touch].map { ($0, touch.location(in: self)) } })
        guard !points.isEmpty, let time = touches.first?.timestamp else { return }
        send(pad.moved(points, time: time), at: time)
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        for touch in touches {
            guard let id = ids.removeValue(forKey: touch) else { continue }
            let inputs = pad.ended(id: id, time: touch.timestamp)
            if inputs.contains(where: { if case .down = $0 { true } else { false } }) { tap.impactOccurred() }
            send(inputs, at: touch.timestamp)
            if ids.isEmpty, touch.timestamp - lastScroll < 0.06 { glide() }
        }
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard touches.contains(where: { ids[$0] != nil }) else { return }
        ids = [:]
        send(pad.cancelled(), at: 0)
    }

    private func send(_ inputs: [PointerInput], at time: Double) {
        for input in inputs {
            if case .scroll(let delta) = input {
                let dt = max(1 / 120, min(0.1, time - lastScroll))
                velocity = CGPoint(x: velocity.x * 0.4 + delta.x / dt * 0.6, y: velocity.y * 0.4 + delta.y / dt * 0.6)
                lastScroll = time
            }
            onInput?(input)
        }
    }

    // MARK: Quán tính cuộn

    private func glide() {
        guard hypot(velocity.x, velocity.y) > 120, !UIAccessibility.isReduceMotionEnabled else { return }
        link = CADisplayLink(target: self, selector: #selector(step))
        link?.add(to: .main, forMode: .common)
    }

    @objc private func step(_ link: CADisplayLink) {
        let dt = link.targetTimestamp - link.timestamp
        onInput?(.scroll(delta: CGPoint(x: velocity.x * dt, y: velocity.y * dt)))
        let keep = pow(0.05, dt)
        velocity = CGPoint(x: velocity.x * keep, y: velocity.y * keep)
        if hypot(velocity.x, velocity.y) < 20 { stopGliding() }
    }

    func stopGliding() {
        link?.invalidate()
        link = nil
        velocity = .zero
    }

    override func willMove(toWindow newWindow: UIWindow?) {
        super.willMove(toWindow: newWindow)
        if newWindow == nil { stopGliding() }
    }
}
