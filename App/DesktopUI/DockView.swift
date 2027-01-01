import UIKit

struct DockItem {
    var id: String
    var name: String
    var tile: () -> UIView
    var isRunning: Bool
    /// Bắt đầu nhóm mới, có vạch ngăn phía trước.
    var startsGroup = false
    var open: () -> Void
    var menu: () -> [MenuItem]
}

final class DockView: UIView {
    var iconSize = 50.0 { didSet { setNeedsLayout() } }
    var magnifies = true
    var items: [DockItem] = [] { didSet { rebuild() } }
    private let glass = GlassView(), line = UIView(), tip = GlassView(), tipLabel = UILabel()
    private var icons: [Icon] = []
    private var pointer: CGPoint?

    init() {
        super.init(frame: .zero)
        line.backgroundColor = .deskLine
        tip.content.addSubview(tipLabel)
        tip.isHidden = true
        [glass, line, tip].forEach(addSubview)
    }
    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    private func rebuild() {
        icons.forEach { $0.removeFromSuperview() }
        icons = items.map { item in
            let icon = Icon(item)
            insertSubview(icon, belowSubview: tip)
            return icon
        }
        setNeedsLayout()
    }

    override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
        glass.frame.contains(point) || icons.contains { $0.frame.contains(point) }
    }

    private var gaps: CGFloat { 10.u + CGFloat(items.filter(\.startsGroup).count) * 8.u }
    /// Ghim nhiều trang quá thì biểu tượng nhỏ lại cho vừa màn hình.
    private var base: CGFloat { max(8.u, min(iconSize.u, (bounds.width - 20.u - gaps) / CGFloat(max(1, items.count)) - 8.u)) }
    /// Bề rộng khi không phóng, để đặt khung.
    private var fittingWidth: CGFloat { CGFloat(items.count) * (base + 8.u) + gaps }

    func hover(_ point: CGPoint?) {
        guard point != pointer else { return }
        pointer = point
        setNeedsLayout()
        if point == nil { ease(0.15) { self.layoutIfNeeded() } }
    }

    func item(at point: CGPoint) -> (item: DockItem, top: CGPoint)? {
        icons.first { $0.frame.contains(point) }.map { ($0.item, CGPoint(x: $0.frame.minX, y: glass.frame.minY - 6.u)) }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let base = self.base, gap = 8.u, side = 9.u, height = (iconSize + 17).u
        // Vị trí gốc, chưa phóng
        var centers: [CGFloat] = [], x = (bounds.width - fittingWidth) / 2 + side
        for item in items {
            if item.startsGroup { x += gap }
            centers.append(x + base / 2)
            x += base + gap
        }
        let zooms = centers.map { center -> CGFloat in
            guard magnifies, !UIAccessibility.isReduceMotionEnabled, let pointer else { return 1 }
            let distance = abs(pointer.x - center), reach = 120.u
            return distance < reach ? 1 + 0.45 * pow(cos(distance / reach * .pi / 2), 2) : 1
        }
        let extra = zooms.reduce(0) { $0 + ($1 - 1) * base }
        x = (bounds.width - fittingWidth - extra) / 2
        glass.frame = CGRect(x: x, y: bounds.height - height, width: fittingWidth + extra, height: height)
        glass.radius = 20.u
        x += side
        line.isHidden = true
        for (i, icon) in icons.enumerated() {
            if items[i].startsGroup {
                line.isHidden = false
                line.frame = CGRect(x: x, y: glass.frame.minY + 11.u, width: 1, height: height - 22.u)
                x += gap
            }
            let size = base * zooms[i]
            icon.frame = CGRect(x: x, y: bounds.height - 10.u - size, width: size, height: size + 10.u)
            x += size + gap
        }
        let hovered = icons.first { $0.hovered }
        tip.isHidden = hovered == nil
        if let hovered {
            tipLabel.text = hovered.item.name
            tipLabel.font = .systemFont(ofSize: 13.u, weight: .medium)
            tipLabel.textColor = .deskText
            tipLabel.sizeToFit()
            let size = CGSize(width: tipLabel.bounds.width + 24.u, height: 28.u)
            tip.frame = CGRect(x: hovered.frame.midX - size.width / 2, y: hovered.frame.minY - size.height - 10.u, width: size.width, height: size.height)
            tip.radius = 14.u
            tipLabel.center = CGPoint(x: size.width / 2, y: size.height / 2)
        }
    }

    private final class Icon: DexControl {
        let item: DockItem
        private let tile: UIView, dot = UIView()

        init(_ item: DockItem) {
            self.item = item
            tile = item.tile()
            super.init(frame: .zero)
            action = item.open
            accessibilityLabel = item.name
            accessibilityValue = item.isRunning ? "Đang mở" : nil
            tile.isUserInteractionEnabled = false
            dot.isUserInteractionEnabled = false
            dot.backgroundColor = .deskText
            dot.isHidden = !item.isRunning
            addSubview(tile)
            addSubview(dot)
        }
        override func refresh() {
            tile.alpha = isHighlighted ? 0.6 : 1
            superview?.setNeedsLayout()
        }
        override func layoutSubviews() {
            super.layoutSubviews()
            tile.frame = CGRect(x: 0, y: 0, width: bounds.width, height: bounds.width)
            dot.frame = CGRect(x: bounds.midX - 2.u, y: bounds.width + 3.u, width: 4.u, height: 4.u)
            dot.layer.cornerRadius = 2.u
        }
    }
}
