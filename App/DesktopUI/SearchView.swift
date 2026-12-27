import DesktopCore
import UIKit

struct SearchResult {
    var title: String
    var detail: String
    var symbol: String
    var open: () -> Void
}

/// Ô tìm nhanh giữa màn hình (FR-029).
final class SearchView: UIView {
    /// Trả kết quả cho chữ đang gõ.
    var find: ((String) -> [SearchResult])?
    var onClose: (() -> Void)?
    let field = DesktopTextView(singleLine: true)
    private let glass = GlassView(), icon = UIImageView(), hint = UILabel()
    private var rows: [Row] = []
    private var selected = 0

    init() {
        super.init(frame: .zero)
        layer.shadowOpacity = 0.3
        icon.contentMode = .center
        icon.tintColor = .deskSecondary
        hint.text = "Tìm app, file, ghi chú hoặc trang web"
        hint.textColor = .deskSecondary
        addSubview(glass)
        [icon, hint, field].forEach(glass.content.addSubview)
    }
    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    var target: KeyboardTarget {
        .native(field, onChange: { [weak self] in self?.update() }) { [weak self] press in
            guard let self else { return true }
            switch press.key {
            case .escape: onClose?()
            case .down, .tab: select(selected + 1)
            case .up: select(selected - 1)
            case .enter: if rows.indices.contains(selected) { rows[selected].action?() }
            default: return false
            }
            return true
        }
    }

    /// Mở lại từ đầu, chưa gõ gì.
    func reset() {
        field.mirror("", NSRange(location: 0, length: 0))
        update()
    }

    private func update() {
        rows.forEach { $0.removeFromSuperview() }
        rows = field.text.isEmpty ? [] : (find?(field.text) ?? []).prefix(8).map { result in
            let row = Row(result)
            row.action = { [weak self] in
                self?.onClose?()
                result.open()
            }
            glass.content.addSubview(row)
            return row
        }
        hint.isHidden = !field.text.isEmpty
        select(0)
        frame.size.height = height
        setNeedsLayout()
    }

    private func select(_ index: Int) {
        guard !rows.isEmpty else { return }
        selected = (index + rows.count) % rows.count
        for (i, row) in rows.enumerated() { row.isSelected = i == selected }
    }

    var height: CGFloat { 56.u + (rows.isEmpty ? 0 : CGFloat(rows.count) * 44.u + 14.u) }

    override func layoutSubviews() {
        super.layoutSubviews()
        layer.shadowRadius = 30.u
        layer.shadowOffset = CGSize(width: 0, height: 14.u)
        glass.frame = bounds
        glass.radius = 28.u
        icon.image = symbol("magnifyingglass", 20, .medium)
        icon.frame = CGRect(x: 14.u, y: 0, width: 32.u, height: 56.u)
        field.font = .systemFont(ofSize: 22.u)
        hint.font = field.font
        let line = field.font!.lineHeight
        field.frame = CGRect(x: 54.u, y: 28.u - line / 2, width: bounds.width - 76.u, height: line)
        hint.frame = field.frame
        for (i, row) in rows.enumerated() { row.frame = CGRect(x: 8.u, y: 60.u + CGFloat(i) * 44.u, width: bounds.width - 16.u, height: 44.u) }
    }

    private final class Row: DexControl {
        private let icon = UIImageView(), title = UILabel(), detail = UILabel()
        init(_ result: SearchResult) {
            super.init(frame: .zero)
            icon.image = symbol(result.symbol, 17)
            icon.contentMode = .center
            title.text = result.title
            title.font = .systemFont(ofSize: 15.u)
            title.lineBreakMode = .byTruncatingMiddle
            detail.text = result.detail
            detail.font = .systemFont(ofSize: 12.u)
            detail.textAlignment = .right
            accessibilityLabel = result.title
            [icon, title, detail].forEach(addSubview)
            refresh()
        }
        override func refresh() {
            backgroundColor = isSelected ? .deskAccent : hovered ? .deskHover : .clear
            title.textColor = isSelected ? .white : .deskText
            detail.textColor = isSelected ? .white : .deskSecondary
            icon.tintColor = isSelected ? .white : .deskAccent
        }
        override func layoutSubviews() {
            super.layoutSubviews()
            round(12.u)
            icon.frame = CGRect(x: 8.u, y: 0, width: 32.u, height: bounds.height)
            let right = min(180.u, detail.intrinsicContentSize.width)
            detail.frame = CGRect(x: bounds.width - right - 14.u, y: 0, width: right, height: bounds.height)
            title.frame = CGRect(x: 48.u, y: 0, width: bounds.width - right - 76.u, height: bounds.height)
        }
    }
}
