#if canImport(CoreGraphics)
import CoreGraphics
#endif
import Foundation

/// Đổi chạm trên iPhone thành sự kiện con trỏ. Không hẹn giờ: mọi quyết định nằm ở lúc chạm, di hoặc nhấc.
public struct Touchpad: Sendable {
    // Số khởi điểm, chỉnh theo cảm giác trên máy thật
    static let slop: CGFloat = 6, tapTime = 0.25, dragGap = 0.3

    private enum Mode { case idle, touching, moving, dragging, twoTouching, twoLifting, scrolling, waitingForLift }
    private var mode = Mode.idle
    private var fingers: [Int: CGPoint] = [:]
    private var start = CGPoint.zero
    private var last = CGPoint.zero
    private var startTime = 0.0
    private var lastTime = 0.0
    private var lastTap: Double?
    private var mayDrag = false

    public init() {}

    private var center: CGPoint {
        let n = CGFloat(max(1, fingers.count))
        return CGPoint(x: fingers.values.reduce(0) { $0 + $1.x } / n, y: fingers.values.reduce(0) { $0 + $1.y } / n)
    }

    public mutating func began(id: Int, at point: CGPoint, time: Double) -> [PointerInput] {
        switch mode {
        case .idle:
            fingers = [id: point]
            (mode, start, last, startTime, lastTime) = (.touching, point, point, time, time)
            mayDrag = lastTap.map { time - $0 <= Self.dragGap } ?? false
        case .touching, .moving:
            fingers[id] = point
            mode = mode == .touching ? .twoTouching : .scrolling
            (start, last, lastTime) = (center, center, time)
        default: break  // ngón thứ ba, hoặc ngón thêm vào khi đang kéo: bỏ qua
        }
        return []
    }

    public mutating func moved(_ points: [Int: CGPoint], time: Double) -> [PointerInput] {
        for (id, point) in points where fingers[id] != nil { fingers[id] = point }
        let point = center
        let far = hypot(point.x - start.x, point.y - start.y) > Self.slop
        switch mode {
        case .touching:
            if far, mayDrag {
                mode = .dragging
                return [.down(.left), move(to: point, time)]
            }
            guard far || time - startTime > Self.tapTime, !mayDrag else { return [] }
            mode = .moving
            return [move(to: point, time)]
        case .moving, .dragging:
            return [move(to: point, time)]
        case .twoTouching, .scrolling:
            guard far || mode == .scrolling else { return [] }
            mode = .scrolling
            defer { last = point }
            return [.scroll(delta: CGPoint(x: last.x - point.x, y: last.y - point.y))]
        case .idle, .twoLifting, .waitingForLift: return []
        }
    }

    public mutating func ended(id: Int, time: Double) -> [PointerInput] {
        guard fingers.removeValue(forKey: id) != nil else { return [] }
        let quick = time - startTime <= Self.tapTime
        lastTap = nil
        defer { if fingers.isEmpty { mode = .idle } }
        switch mode {
        case .touching where quick:
            lastTap = time
            return [.down(.left), .up(.left)]
        case .dragging: return [.up(.left)]
        case .twoTouching: mode = quick ? .twoLifting : .waitingForLift
        case .twoLifting where quick: return [.down(.right), .up(.right)]
        case .scrolling: mode = .waitingForLift  // ngón còn lại không được làm con trỏ nhảy
        default: break
        }
        return []
    }

    public mutating func cancelled() -> [PointerInput] {
        if mode == .idle { return [] }
        self = Touchpad()
        return [.cancel]
    }

    private mutating func move(to point: CGPoint, _ time: Double) -> PointerInput {
        defer { (last, lastTime) = (point, time) }
        return .move(delta: CGPoint(x: point.x - last.x, y: point.y - last.y), dt: time - lastTime)
    }
}
