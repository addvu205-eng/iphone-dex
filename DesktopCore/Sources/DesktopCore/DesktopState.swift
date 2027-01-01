#if canImport(CoreGraphics)
import CoreGraphics
#endif
import Foundation

public enum WindowKind: String, Codable, Sendable { case web, notes, files, viewer, settings }
public enum WindowPresentation: String, Codable, Sendable { case normal, minimized, maximized, snappedLeft, snappedRight }

public struct DesktopWindow: Codable, Equatable, Identifiable, Sendable {
    public let id: UUID
    public let kind: WindowKind
    public var title: String
    /// URL (`web`) hoặc đường dẫn tương đối trong `Documents`. Không ghi log.
    public var contentRef: String?
    /// Địa chỉ mọi tab của cửa sổ `web`, gồm cả `contentRef`; `nil` khi chỉ có một tab hoặc file do bản cũ ghi.
    public var tabs: [String]?
    public internal(set) var frame: CGRect
    public internal(set) var restoreFrame: CGRect
    public internal(set) var presentation = WindowPresentation.normal
    public internal(set) var preMinimizeState = WindowPresentation.normal
    /// Số trang web cửa sổ này giữ.
    public var pages: Int { kind == .web ? max(1, tabs?.count ?? 1) : 0 }

    /// Đang thu nhỏ thì vẫn nằm dưới Dock, mở lại mới phóng to. Khung lấy theo màn hình ở `setScreen`.
    mutating func maximizeOnce() {
        let isMinimized = presentation == .minimized
        if (isMinimized ? preMinimizeState : presentation) == .normal { restoreFrame = frame }
        if isMinimized { preMinimizeState = .maximized } else { presentation = .maximized }
    }
}

public struct ResizeEdge: OptionSet, Hashable, Sendable {
    public let rawValue: Int
    public init(rawValue: Int) { self.rawValue = rawValue }
    public static let left = Self(rawValue: 1), right = Self(rawValue: 2), top = Self(rawValue: 4), bottom = Self(rawValue: 8)
}

public enum HitTarget: Equatable, Sendable { case desktop, window(UUID), resize(UUID, ResizeEdge) }

/// Trạng thái desktop: cửa sổ, lớp trên dưới, con trỏ, kéo và bám cạnh. Đơn vị là point của màn hình rời.
public struct DesktopState: Equatable, Sendable {
    public private(set) var screenSize = CGSize.zero
    /// Cỡ giao diện người dùng chọn.
    public private(set) var scale = 1.0
    public private(set) var topInset: CGFloat = 0
    public private(set) var bottomInset: CGFloat = 0
    /// Cuối mảng nằm trên cùng.
    public private(set) var windows: [DesktopWindow] = []
    public private(set) var cursor = CGPoint.zero
    public var sensitivity = 1.0 { didSet { sensitivity = sensitivity.clamped(0.4, 2.5) } }

    private struct Drag: Equatable {
        var id: UUID
        var edges: ResizeEdge?  // nil: kéo cả cửa sổ
        var cursor: CGPoint
        var frame: CGRect
        var moved = false
    }
    private var drag: Drag?

    public init(windows: [DesktopWindow] = []) { self.windows = windows }

    /// Mọi số đo giao diện nhân với `unit`: 1 ở màn hình 1440×810. Xét cả chiều cao để màn siêu rộng không bị phóng to quá.
    public var unit: CGFloat { min(screenSize.width / 1440, screenSize.height / 810) * scale }
    public var workArea: CGRect {
        CGRect(x: 0, y: topInset, width: screenSize.width, height: max(0, screenSize.height - topInset - bottomInset))
    }
    /// Chỗ của cửa sổ phóng to: tới tận đáy màn hình, Dock hiện đè lên khi cần.
    public var maximizedArea: CGRect { CGRect(x: 0, y: topInset, width: screenSize.width, height: max(0, screenSize.height - topInset)) }
    public var activeWindowID: UUID? { windows.last { $0.presentation != .minimized }?.id }
    public var isDragging: Bool { drag != nil }

    public func window(_ id: UUID) -> DesktopWindow? { windows.first { $0.id == id } }

    // MARK: Màn hình

    /// Lề tính theo `unit`, nên truyền vào ở dạng chưa nhân.
    public mutating func setScreen(_ size: CGSize, scale: Double = 1, topInset: CGFloat = 0, bottomInset: CGFloat = 0) {
        guard size.width.isFinite, size.height.isFinite, size.width > 0, size.height > 0 else { return }
        let (old, oldUnit) = (screenSize, unit)
        (screenSize, self.scale) = (size, scale)
        guard size != old || unit != oldUnit || topInset * unit != self.topInset || bottomInset * unit != self.bottomInset else { return }
        drag = nil
        self.topInset = topInset * unit
        self.bottomInset = bottomInset * unit
        if size != old || unit != oldUnit {
            let known = old.width > 0, ratio = known ? unit / oldUnit : 1
            let (x, y) = known ? (size.width / old.width, size.height / old.height) : (1, 1)
            cursor = known ? CGPoint(x: cursor.x * x, y: cursor.y * y) : CGPoint(x: size.width / 2, y: size.height / 2)
            // Cỡ theo `unit`, tâm giữ đúng chỗ so với màn hình
            func moved(_ rect: CGRect) -> CGRect {
                let (w, h) = (rect.width * ratio, rect.height * ratio)
                return fitted(CGRect(x: rect.midX * x - w / 2, y: rect.midY * y - h / 2, width: w, height: h))
            }
            for i in windows.indices {
                windows[i].frame = moved(windows[i].frame)
                windows[i].restoreFrame = moved(windows[i].restoreFrame)
            }
        }
        for i in windows.indices { layout(i, as: windows[i].presentation) }
    }

    /// Cỡ màn hình lúc lưu bố cục, để `setScreen` co cửa sổ đúng tỉ lệ.
    mutating func assumeScreen(_ size: CGSize, scale: Double) {
        guard size.width > 0, size.height > 0 else { return }
        (screenSize, self.scale) = (size, scale)
        cursor = CGPoint(x: size.width / 2, y: size.height / 2)
    }

    // MARK: Cửa sổ

    /// `size` ở dạng chưa nhân `unit`.
    @discardableResult
    public mutating func open(_ kind: WindowKind, title: String, contentRef: String? = nil, size: CGSize) -> UUID {
        let step = CGFloat(windows.count % 6) * 28 * unit
        let area = workArea
        let scaled = CGSize(width: size.width * unit, height: size.height * unit)
        let origin = CGPoint(x: area.midX - scaled.width / 2 + step, y: area.midY - scaled.height / 2 + step)
        let frame = fitted(CGRect(origin: origin, size: scaled))
        let window = DesktopWindow(id: UUID(), kind: kind, title: title, contentRef: contentRef, frame: frame, restoreFrame: frame)
        windows.append(window)
        return window.id
    }

    public mutating func update(_ id: UUID, title: String, contentRef: String?, tabs: [String]? = nil) {
        guard let i = index(id) else { return }
        windows[i].title = title
        windows[i].contentRef = contentRef
        windows[i].tabs = tabs
    }

    /// Đưa lên trên cùng; đang thu nhỏ thì mở lại đúng trạng thái trước đó.
    public mutating func focus(_ id: UUID) {
        guard let i = index(id) else { return }
        if windows[i].presentation == .minimized { layout(i, as: windows[i].preMinimizeState) }
        windows.append(windows.remove(at: i))
    }

    public mutating func close(_ id: UUID) {
        if drag?.id == id { drag = nil }
        windows.removeAll { $0.id == id }
    }

    public mutating func minimize(_ id: UUID) {
        guard let i = index(id), windows[i].presentation != .minimized else { return }
        if drag?.id == id { drag = nil }
        windows[i].preMinimizeState = windows[i].presentation
        windows[i].presentation = .minimized
    }

    /// Phóng to hoặc bám nửa màn hình; gọi lại đúng trạng thái đang có thì trở về cỡ cũ.
    public mutating func toggle(_ id: UUID, _ presentation: WindowPresentation) {
        guard presentation != .minimized, index(id) != nil else { return }
        focus(id)
        let last = windows.count - 1
        place(last, as: windows[last].presentation == presentation ? .normal : presentation)
    }

    /// Cửa sổ kế tiếp (⌥Tab).
    public mutating func cycle() {
        if let next = windows.first(where: { $0.presentation != .minimized }) { focus(next.id) }
    }

    // MARK: Con trỏ và kéo

    public mutating func moveCursor(by delta: CGPoint, dt: Double) {
        guard delta.x.isFinite, delta.y.isFinite else { return }
        let seconds = dt.isFinite && dt > 0 ? dt : 1 / 60
        let speed = Double(hypot(delta.x, delta.y)) / seconds
        // Chậm thì chính xác, nhanh thì đi xa: 0,85 dưới 200 pt/giây, 2,4 trên 1200
        let gain = CGFloat((0.85 + 1.55 * ((speed - 200) / 1000).clamped(0, 1)) * sensitivity) * unit
        cursor = CGPoint(
            x: (cursor.x + delta.x * gain).clamped(0, screenSize.width),
            y: (cursor.y + delta.y * gain).clamped(0, screenSize.height))
        applyDrag()
    }

    public func hitTest(_ point: CGPoint) -> HitTarget {
        let (strip, corner) = (4 * unit, 16 * unit)
        for window in windows.reversed() where window.presentation != .minimized {
            let f = window.frame
            if window.presentation == .normal, f.insetBy(dx: -strip, dy: -strip).contains(point) {
                var edges: ResizeEdge = []
                if point.x < f.minX + strip { edges.insert(.left) } else if point.x > f.maxX - strip { edges.insert(.right) }
                if point.y < f.minY + strip { edges.insert(.top) } else if point.y > f.maxY - strip { edges.insert(.bottom) }
                if !edges.isEmpty {
                    if edges.isDisjoint(with: [.left, .right]) {
                        if point.x < f.minX + corner { edges.insert(.left) } else if point.x > f.maxX - corner { edges.insert(.right) }
                    }
                    if edges.isDisjoint(with: [.top, .bottom]) {
                        if point.y < f.minY + corner { edges.insert(.top) } else if point.y > f.maxY - corner { edges.insert(.bottom) }
                    }
                    return .resize(window.id, edges)
                }
            }
            if f.contains(point) { return .window(window.id) }
        }
        return .desktop
    }

    /// `edges` là `nil` khi kéo cả cửa sổ.
    public mutating func beginDrag(_ id: UUID, edges: ResizeEdge? = nil) {
        focus(id)
        guard let window = windows.last, window.id == id else { return }
        drag = Drag(id: id, edges: edges, cursor: cursor, frame: window.frame)
    }

    /// Khung xem trước khi con trỏ chạm mép lúc đang kéo.
    public var snapPreview: CGRect? { snapZone.map(area(for:)) }

    public mutating func endDrag() {
        if let zone = snapZone, let id = drag?.id, let i = index(id) { place(i, as: zone) }
        drag = nil
    }

    /// Bỏ thao tác dở, cửa sổ ở nguyên chỗ hiện tại.
    public mutating func cancelDrag() { drag = nil }

    private var snapZone: WindowPresentation? {
        guard let drag, drag.edges == nil, drag.moved else { return nil }
        if cursor.x <= 10 * unit { return .snappedLeft }
        if cursor.x >= screenSize.width - 10 * unit { return .snappedRight }
        return cursor.y <= topInset ? .maximized : nil
    }

    private mutating func applyDrag() {
        guard var drag, let i = index(drag.id) else { return }
        var (dx, dy) = (cursor.x - drag.cursor.x, cursor.y - drag.cursor.y)
        if let edges = drag.edges {
            let (area, minimum) = (workArea, minimumSize)
            var (left, right, top, bottom) = (drag.frame.minX, drag.frame.maxX, drag.frame.minY, drag.frame.maxY)
            if edges.contains(.left) { left = min(left + dx, right - minimum.width) }
            if edges.contains(.right) { right = max(right + dx, left + minimum.width) }
            if edges.contains(.top) { top = max(area.minY, min(top + dy, bottom - minimum.height)) }
            if edges.contains(.bottom) { bottom = max(bottom + dy, top + minimum.height) }
            windows[i].frame = CGRect(x: left, y: top, width: right - left, height: bottom - top)
            return
        }
        if !drag.moved {
            guard hypot(dx, dy) > (windows[i].presentation == .normal ? 0 : 8 * unit) else { return }
            drag.moved = true
            if windows[i].presentation != .normal {
                // Kéo cửa sổ đang phóng to: về cỡ cũ, con trỏ giữ đúng tỉ lệ trên thanh tiêu đề
                let size = windows[i].restoreFrame.size
                let ratio = (drag.cursor.x - drag.frame.minX) / max(1, drag.frame.width)
                drag.frame = CGRect(origin: CGPoint(x: drag.cursor.x - ratio * size.width, y: drag.frame.minY), size: size)
                windows[i].presentation = .normal
            }
            (dx, dy) = (cursor.x - drag.cursor.x, cursor.y - drag.cursor.y)
            self.drag = drag
        }
        windows[i].frame = reachable(drag.frame.offsetBy(dx: dx, dy: dy))
    }

    // MARK: Hình học

    private func index(_ id: UUID) -> Int? { windows.firstIndex { $0.id == id } }

    private var minimumSize: CGSize {
        CGSize(width: min(320 * unit, workArea.width), height: min(240 * unit, workArea.height))
    }

    private func area(for presentation: WindowPresentation) -> CGRect {
        if presentation == .maximized { return maximizedArea }
        var area = workArea
        area.size.width /= 2
        if presentation == .snappedRight { area.origin.x += area.width }
        return area
    }

    private mutating func place(_ i: Int, as presentation: WindowPresentation) {
        if windows[i].presentation == .normal { windows[i].restoreFrame = windows[i].frame }
        if presentation == .normal { windows[i].frame = windows[i].restoreFrame }
        layout(i, as: presentation)
    }

    /// Đặt khung cho đúng trạng thái, không đụng cỡ đã nhớ.
    private mutating func layout(_ i: Int, as presentation: WindowPresentation) {
        windows[i].presentation = presentation
        switch presentation {
        case .normal: windows[i].frame = reachable(windows[i].frame)
        case .minimized: break
        case .maximized, .snappedLeft, .snappedRight: windows[i].frame = area(for: presentation)
        }
    }

    private func bounded(_ size: CGSize) -> CGSize {
        CGSize(width: size.width.clamped(minimumSize.width, workArea.width), height: size.height.clamped(minimumSize.height, workArea.height))
    }

    /// Nằm trọn trong vùng làm việc.
    private func fitted(_ rect: CGRect) -> CGRect {
        let (size, area) = (bounded(rect.size), workArea)
        return CGRect(
            x: rect.minX.clamped(area.minX, area.maxX - size.width), y: rect.minY.clamped(area.minY, area.maxY - size.height),
            width: size.width, height: size.height)
    }

    /// Kéo ra ngoài một phần được, nhưng thanh tiêu đề luôn với tới.
    private func reachable(_ rect: CGRect) -> CGRect {
        let (size, area, grip) = (bounded(rect.size), workArea, 80 * unit)
        return CGRect(
            x: rect.minX.clamped(area.minX - size.width + grip, area.maxX - grip),
            y: rect.minY.clamped(area.minY, max(area.minY, area.maxY - 52 * unit)),
            width: size.width, height: size.height)
    }
}

extension Comparable {
    func clamped(_ low: Self, _ high: Self) -> Self { max(low, min(self, high)) }
}
