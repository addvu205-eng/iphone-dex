import UIKit

struct MenuItem {
    var title: String
    var symbol: String?
    var shortcut: String?
    var isOn = false
    var isEnabled = true
    /// `nil`: vạch ngăn.
    var action: (() -> Void)?

    init(_ title: String, symbol: String? = nil, shortcut: String? = nil, isOn: Bool = false, isEnabled: Bool = true, action: @escaping () -> Void) {
        (self.title, self.symbol, self.shortcut, self.isOn, self.isEnabled, self.action) = (title, symbol, shortcut, isOn, isEnabled, action)
    }
    private init() { title = "" }
    static var line: MenuItem { MenuItem() }
}

/// Menu tự vẽ: `UIMenu` cần chạm thật nên không dùng được trên màn hình rời.
final class MenuView: UIView {
    private let glass = GlassView()
    private let scroll = UIScrollView()

    init(_ items: [MenuItem], within limit: CGSize, choose: @escaping (@escaping () -> Void) -> Void) {
        super.init(frame: .zero)
        layer.shadowOpacity = 0.25
        layer.shadowRadius = 14.u
        layer.shadowOffset = CGSize(width: 0, height: 6.u)
        glass.radius = 12.u
        glass.content.addSubview(scroll)
        scroll.contentInsetAdjustmentBehavior = .never
        addSubview(glass)
        let hasMark = items.contains { $0.isOn || $0.symbol != nil }
        var (y, width) = (6.u, 150.u)
        var rows: [Row] = []
        for item in items {
            guard let action = item.action else {
                let line = UIView(frame: CGRect(x: 14.u, y: y + 4.u, width: 0, height: 1))
                line.backgroundColor = .deskLine
                line.autoresizingMask = .flexibleWidth
                scroll.addSubview(line)
                y += 9.u
                continue
            }
            let row = Row(item, indent: hasMark)
            row.action = { choose(action) }
            width = max(width, row.fittingWidth)
            row.frame = CGRect(x: 6.u, y: y, width: 0, height: 26.u)
            rows.append(row)
            scroll.addSubview(row)
            y += 26.u
        }
        width = min(width, 420.u)
        for row in rows { row.frame.size.width = width }
        for line in scroll.subviews where !(line is Row) { line.frame.size.width = width - 16.u }
        frame.size = CGSize(width: width + 12.u, height: min(y + 6.u, limit.height))
        glass.frame = bounds
        scroll.frame = bounds
        scroll.contentSize = CGSize(width: bounds.width, height: y + 6.u)
    }
    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    private final class Row: DexControl {
        private let mark = UIImageView(), title = UILabel(), shortcut = UILabel()
        private let indent: CGFloat

        init(_ item: MenuItem, indent: Bool) {
            self.indent = indent ? 26.u : 10.u
            super.init(frame: .zero)
            isEnabled = item.isEnabled
            isSelected = item.isOn
            accessibilityLabel = item.title
            title.text = item.title
            shortcut.text = item.shortcut
            title.font = .systemFont(ofSize: 13.u)
            shortcut.font = title.font
            mark.image = (item.isOn ? "checkmark" : item.symbol).flatMap { symbol($0, 11, .medium) }
            mark.contentMode = .center
            [mark, title, shortcut].forEach(addSubview)
            refresh()
        }

        var fittingWidth: CGFloat { indent + title.intrinsicContentSize.width + (shortcut.text == nil ? 0 : 30.u + shortcut.intrinsicContentSize.width) + 12.u }

        override func refresh() {
            let on = hovered && isEnabled
            backgroundColor = on ? .deskAccent : .clear
            title.textColor = on ? .white : isEnabled ? .deskText : .deskSecondary
            shortcut.textColor = on ? .white : .deskSecondary
            mark.tintColor = title.textColor
        }

        override func layoutSubviews() {
            super.layoutSubviews()
            round(6.u)
            mark.frame = CGRect(x: 6.u, y: 0, width: 16.u, height: bounds.height)
            let right = shortcut.intrinsicContentSize.width
            shortcut.frame = CGRect(x: bounds.width - right - 10.u, y: 0, width: right, height: bounds.height)
            title.frame = CGRect(x: indent, y: 0, width: bounds.width - indent - 10.u, height: bounds.height)
        }
    }
}
