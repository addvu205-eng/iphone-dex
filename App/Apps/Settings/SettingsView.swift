import DesktopCore
import UIKit
import WebKit

final class SettingsView: UIView, WindowContent {
    var onChange: (() -> Void)?
    var onKeyboardTarget: ((KeyboardTarget?) -> Void)?
    private enum Page: String, CaseIterable {
        case look = "Giao diện", dock = "Dock", pointer = "Con trỏ và chuột", web = "Dữ liệu web", about = "Màn hình và app"
        var symbol: String {
            switch self {
            case .look: "paintpalette"
            case .dock: "dock.rectangle"
            case .pointer: "cursorarrow"
            case .web: "globe"
            case .about: "display"
            }
        }
    }
    private var page = Page.look
    private let side = UIView(), scroll = UIScrollView(), heading = UILabel(), sideLine = UIView(), barLine = UIView()
    private var buttons: [DexButton] = []
    private var rows: [(view: UIView, height: CGFloat)] = []
    private var cards: [UIView] = []

    init() {
        super.init(frame: .zero)
        side.backgroundColor = .deskSidebar
        sideLine.backgroundColor = .deskLine
        barLine.backgroundColor = .deskLine
        scroll.contentInsetAdjustmentBehavior = .never
        heading.textColor = .deskText
        [side, scroll, heading, sideLine, barLine].forEach(addSubview)
        buttons = Page.allCases.map { item in
            let button = DexButton(item.symbol, item.rawValue, name: item.rawValue, size: 13, style: .row) { [weak self] in
                self?.page = item
                self?.scroll.setContentOffset(.zero, animated: false)
                self?.restyle()
            }
            side.addSubview(button)
            return button
        }
        registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (self: Self, _) in self.setNeedsLayout() }
        restyle()
    }
    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    var title: String { "Cài đặt" }
    var contentRef: String? { nil }

    func restyle() {
        rows.forEach { $0.view.removeFromSuperview() }
        rows = []
        cards.forEach { $0.removeFromSuperview() }
        cards = []
        let desktop = Session.desktop, preferences = desktop.preferences
        switch page {
        case .look:
            let names: [(ColorScheme, String)] = [(.light, "Sáng"), (.dark, "Tối"), (.system, "Theo iPhone")]
            add("Chế độ màu", choices(names.map(\.1), selected: names.firstIndex { $0.0 == preferences.colorScheme }) { i in
                desktop.updatePreferences { $0.colorScheme = names[i].0 }
            })
            add("Cỡ giao diện", choices(Self.scales.map(\.1), selected: Self.scales.firstIndex { $0.0 == preferences.scale }) { i in
                desktop.updatePreferences { $0.scale = Self.scales[i].0 }
            })
            note(Self.scaleNote)
            let current = Wallpaper.named(preferences.wallpaperID)
            let pictures = Wallpaper.allCases.map { item in
                let button = PictureButton(item, dark: desktop.traitCollection.userInterfaceStyle == .dark)
                button.isSelected = item == current
                button.action = { [weak self] in
                    desktop.updatePreferences { $0.wallpaperID = item.rawValue }
                    self?.restyle()
                }
                return button
            }
            add(nil, makeLabel("Hình nền", 13), height: 34)
            add(nil, PictureRow(pictures), height: 118)
        case .dock:
            add("Cỡ biểu tượng", DexSlider(name: "Cỡ biểu tượng Dock", range: 32...58, value: preferences.dockIconSize) { value in
                desktop.updatePreferences { $0.dockIconSize = value.rounded() }
            })
            add("Phóng to khi rê qua", toggle("Phóng to khi rê qua", preferences.dockMagnify) { on in desktop.updatePreferences { $0.dockMagnify = on } })
            add("Tự ẩn Dock", toggle("Tự ẩn Dock", preferences.dockAutoHide) { on in desktop.updatePreferences { $0.dockAutoHide = on } })
        case .pointer:
            add("Tốc độ con trỏ", DexSlider(name: "Tốc độ con trỏ", range: 0.4...2.5, value: preferences.cursorSensitivity) { value in
                desktop.updatePreferences { $0.cursorSensitivity = value }
            })
            add("Chuột", trailing(Session.phone?.mouse.status ?? "Chưa thấy chuột"))
            add("Con trỏ không chạy theo chuột", button("Xem cách nối trên iPhone") { MouseInput.showGuide() })
            note("iPhone chỉ nhận chuột khi bật AssistiveTouch. Ghép chuột trong mục Bluetooth thôi thì chưa đủ.")
        case .web:
            add("Đăng nhập, cookie và dữ liệu trang web", button("Xóa dữ liệu web…") { Self.askClear() })
            note("Xóa xong thì mọi trang, gồm cả Google, đều phải đăng nhập lại. Ghi chú và file không bị ảnh hưởng.")
        case .about:
            let size = desktop.state.screenSize
            add("Độ phân giải", trailing("\(Int(size.width)) × \(Int(size.height))"))
            add("Tần số quét", trailing("\(desktop.view.window?.windowScene?.screen.maximumFramesPerSecond ?? 60) Hz"))
            add("Trang web đang mở", trailing("\(WebTab.liveCount) trên tối đa \(DesktopLayout.maxWebPages)"))
            add("Bản app", trailing(Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? ""))
            note("App không gửi dữ liệu dùng máy đi đâu. Địa chỉ các trang đang mở chỉ lưu trong iPhone để lần sau mở lại đúng chỗ.")
        }
        setNeedsLayout()
    }

    static let scales = [(1.2, "Lớn"), (1.0, "Vừa"), (0.85, "Nhỏ"), (0.7, "Nhỏ nhất")]
    static let scaleNote = "Màn 12 đến 14 inch nên chọn Lớn, 15 đến 24 inch chọn Vừa, 27 inch trở lên chọn Nhỏ hoặc Nhỏ nhất để có thêm chỗ."

    static func askClear() {
        PhonePrompts.confirm("Xóa dữ liệu web?", "Mọi trang, gồm cả Google, sẽ phải đăng nhập lại.", button: "Xóa", destructive: true) { yes in
            guard yes else { return }
            Task {
                await WKWebsiteDataStore.default().removeData(ofTypes: WKWebsiteDataStore.allWebsiteDataTypes(), modifiedSince: .distantPast)
                Session.notify("Đã xóa dữ liệu web.")
            }
        }
    }

    // MARK: Dựng hàng

    private func add(_ name: String?, _ control: UIView, height: CGFloat = 44) {
        let row = name.map { SettingRow($0, control) } ?? control
        scroll.addSubview(row)
        rows.append((row, height))
    }

    private func note(_ text: String) {
        let label = makeLabel(text, 12.5, .regular, .deskSecondary)
        label.numberOfLines = 0
        add(nil, label, height: 50)
    }

    private func trailing(_ text: String) -> UILabel {
        let label = makeLabel(text, 13, .regular, .deskSecondary)
        label.textAlignment = .right
        return label
    }

    private func toggle(_ name: String, _ isOn: Bool, _ change: @escaping (Bool) -> Void) -> DexSwitch {
        let control = DexSwitch(name: name, isOn: isOn, onChange: change)
        control.frame.size = CGSize(width: 40.u, height: 24.u)
        return control
    }

    private func button(_ title: String, _ action: @escaping () -> Void) -> DexButton {
        let button = DexButton(nil, title, name: title, size: 13, style: .field, action: action)
        button.frame.size = CGSize(width: button.fittingWidth, height: 28.u)
        return button
    }

    private func choices(_ names: [String], selected: Int?, _ choose: @escaping (Int) -> Void) -> UIView {
        let items = names.enumerated().map { i, name in
            let item = button(name) { [weak self] in
                choose(i)
                self?.restyle()
            }
            item.isSelected = i == selected
            return item
        }
        return ChoiceBar(items)
    }

    func setActive(_ active: Bool) {
        if active { restyle() }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let width = min(210.u, bounds.width * 0.36)
        side.frame = CGRect(x: 0, y: 0, width: width, height: bounds.height)
        sideLine.frame = CGRect(x: width, y: 0, width: 1, height: bounds.height)
        for (i, button) in buttons.enumerated() {
            button.isSelected = Page.allCases[i] == page
            button.frame = CGRect(x: 10.u, y: 56.u + CGFloat(i) * 34.u, width: width - 20.u, height: 32.u)
        }
        let contentW = max(0, bounds.width - width)
        let pad = contentW < 420.u ? 14.u : 24.u
        // Màn rộng thì cột nội dung giữ vừa tầm mắt (tối đa 640) và nằm giữa
        let column = max(0, min(640.u, contentW - pad * 2)), left = (contentW - column) / 2
        heading.text = page.rawValue
        heading.font = .systemFont(ofSize: 15.u, weight: .semibold)
        heading.frame = CGRect(x: width + left, y: 0, width: column, height: barHeight)
        barLine.frame = CGRect(x: width, y: barHeight - 1, width: contentW, height: 1)
        scroll.frame = CGRect(x: width, y: barHeight, width: contentW, height: max(0, bounds.height - barHeight))
        var y = 16.u, cardIndex = 0, i = 0
        while i < rows.count {
            if rows[i].view is SettingRow {
                let top = y
                while i < rows.count, let setting = rows[i].view as? SettingRow {
                    let h = setting.fittingHeight(for: column)
                    let isLast = i + 1 >= rows.count || !(rows[i + 1].view is SettingRow)
                    setting.isLast = isLast
                    setting.frame = CGRect(x: left, y: y, width: column, height: h)
                    y += h
                    i += 1
                }
                let card: UIView
                if cardIndex < cards.count {
                    card = cards[cardIndex]
                } else {
                    card = UIView()
                    card.isUserInteractionEnabled = false
                    card.backgroundColor = .pair(0xf8f8f9, 0x262629)
                    scroll.insertSubview(card, at: 0)
                    cards.append(card)
                }
                card.frame = CGRect(x: left, y: top, width: column, height: y - top)
                card.round(12.u)
                card.layer.borderWidth = 0.5
                card.layer.borderColor = UIColor.deskLine.resolvedColor(with: traitCollection).cgColor
                cardIndex += 1
                y += 10.u
            } else {
                let item = rows[i]
                if let label = item.view as? UILabel, label.numberOfLines == 0 {
                    let textW = max(0, column - 8.u)
                    let h = ceil(label.sizeThatFits(CGSize(width: textW, height: .greatestFiniteMagnitude)).height) + 4.u
                    label.frame = CGRect(x: left + 4.u, y: y, width: textW, height: h)
                    y += h + 14.u
                } else if let pictures = item.view as? PictureRow {
                    let h = pictures.fittingHeight(for: column)
                    pictures.frame = CGRect(x: left, y: y, width: column, height: h)
                    y += h + 14.u
                } else {
                    let h = item.height.u
                    item.view.frame = CGRect(x: left + 4.u, y: y, width: max(0, column - 8.u), height: h)
                    y += h + 2.u
                }
                i += 1
            }
        }
        while cards.count > cardIndex { cards.removeLast().removeFromSuperview() }
        scroll.contentSize = CGSize(width: contentW, height: y + 16.u)
    }
}

private final class SettingRow: UIView {
    private let label: UILabel, control: UIView, line = UIView()
    var isLast = false { didSet { line.isHidden = isLast } }

    init(_ name: String, _ control: UIView) {
        label = makeLabel(name, 13)
        label.numberOfLines = 0
        self.control = control
        super.init(frame: .zero)
        line.backgroundColor = .deskLine
        [label, control, line].forEach(addSubview)
    }
    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    private func controlSize(for inner: CGFloat, stacked: Bool) -> CGSize {
        if control is DexSlider { return CGSize(width: min(220.u, stacked ? inner : inner * 0.52), height: 30.u) }
        if control is DexSwitch { return CGSize(width: min(40.u, inner), height: 24.u) }
        if let bar = control as? ChoiceBar {
            return stacked ? CGSize(width: inner, height: bar.fittingHeight(for: inner)) : CGSize(width: min(bar.singleLineWidth, inner), height: 28.u)
        }
        if let text = control as? UILabel {
            let maxW = stacked ? inner : inner * 0.55
            let fit = text.sizeThatFits(CGSize(width: maxW, height: 30.u)).width
            return CGSize(width: min(maxW, max(fit, 0)), height: 26.u)
        }
        if let button = control as? DexButton { return CGSize(width: min(button.fittingWidth, inner), height: 28.u) }
        return CGSize(width: min(control.bounds.width, inner), height: control.bounds.height)
    }

    private func isStacked(in inner: CGFloat) -> Bool {
        let labelW = label.sizeThatFits(CGSize(width: .greatestFiniteMagnitude, height: 30.u)).width
        return labelW + 12.u + controlSize(for: inner, stacked: false).width > inner
    }

    private func stackedLabelHeight(in inner: CGFloat) -> CGFloat {
        max(20.u, ceil(label.sizeThatFits(CGSize(width: max(1, inner), height: .greatestFiniteMagnitude)).height))
    }

    func fittingHeight(for width: CGFloat) -> CGFloat {
        let inner = max(0, width - 28.u)
        guard isStacked(in: inner) else { return 44.u }
        return 10.u + stackedLabelHeight(in: inner) + 6.u + controlSize(for: inner, stacked: true).height + 10.u
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let pad = 14.u, inner = max(0, bounds.width - pad * 2)
        let stacked = isStacked(in: inner)
        let size = controlSize(for: inner, stacked: stacked)
        if let text = control as? UILabel { text.textAlignment = stacked ? .left : .right }
        if stacked {
            let labelH = stackedLabelHeight(in: inner)
            label.frame = CGRect(x: pad, y: 10.u, width: inner, height: labelH)
            control.frame = CGRect(x: pad, y: 16.u + labelH, width: size.width, height: size.height)
        } else {
            control.frame = CGRect(x: bounds.width - pad - size.width, y: (bounds.height - size.height) / 2, width: size.width, height: size.height)
            label.frame = CGRect(x: pad, y: 0, width: max(0, control.frame.minX - pad - 12.u), height: bounds.height)
        }
        line.frame = CGRect(x: pad, y: bounds.height - 1, width: inner, height: 1)
    }
}

private final class ChoiceBar: UIView {
    private let buttons: [DexButton]

    init(_ buttons: [DexButton]) {
        self.buttons = buttons
        super.init(frame: .zero)
        buttons.forEach(addSubview)
    }
    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    var singleLineWidth: CGFloat {
        buttons.reduce(CGFloat(0)) { $0 + $1.fittingWidth } + CGFloat(max(0, buttons.count - 1)) * 6.u
    }

    private func lines(for width: CGFloat) -> [[(DexButton, CGFloat)]] {
        let gap = 6.u, limit = max(1, width)
        var result: [[(DexButton, CGFloat)]] = [], row: [(DexButton, CGFloat)] = [], x: CGFloat = 0
        for button in buttons {
            let w = min(button.fittingWidth, limit)
            if !row.isEmpty, x + gap + w > limit + 0.5 {
                result.append(row)
                row = []
                x = 0
            }
            row.append((button, w))
            x += (row.count == 1 ? 0 : gap) + w
        }
        if !row.isEmpty { result.append(row) }
        return result
    }

    func fittingHeight(for width: CGFloat) -> CGFloat {
        let count = max(1, lines(for: width).count)
        return CGFloat(count) * 28.u + CGFloat(count - 1) * 6.u
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let gap = 6.u
        var y: CGFloat = 0
        for row in lines(for: bounds.width) {
            var x: CGFloat = 0
            for (button, w) in row {
                button.frame = CGRect(x: x, y: y, width: w, height: 28.u)
                x += w + gap
            }
            y += 34.u
        }
    }
}

private final class PictureRow: UIView {
    init(_ buttons: [UIView]) {
        super.init(frame: .zero)
        buttons.forEach(addSubview)
    }
    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    private func metrics(for width: CGFloat) -> (columns: Int, cellWidth: CGFloat, cellHeight: CGFloat, gap: CGFloat) {
        let count = max(1, subviews.count), columns = width < 380.u ? min(2, count) : count, gap = 12.u
        let cellW = max(0, (width - gap * CGFloat(columns - 1)) / CGFloat(columns))
        let cellH = min(118.u, max(64.u, cellW * 0.625 + 24.u))
        return (columns, cellW, cellH, gap)
    }

    func fittingHeight(for width: CGFloat) -> CGFloat {
        let m = metrics(for: width), rows = (max(1, subviews.count) + m.columns - 1) / m.columns
        return CGFloat(rows) * m.cellHeight + CGFloat(max(0, rows - 1)) * m.gap
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let m = metrics(for: bounds.width)
        for (i, view) in subviews.enumerated() {
            let col = CGFloat(i % m.columns), row = CGFloat(i / m.columns)
            view.frame = CGRect(x: col * (m.cellWidth + m.gap), y: row * (m.cellHeight + m.gap), width: m.cellWidth, height: m.cellHeight)
        }
    }
}

private final class PictureButton: DexControl {
    private let picture = UIImageView(), label = UILabel()
    init(_ wallpaper: Wallpaper, dark: Bool) {
        super.init(frame: .zero)
        picture.image = wallpaper.image(size: CGSize(width: 320, height: 200), dark: dark)
        picture.contentMode = .scaleAspectFill
        picture.clipsToBounds = true
        label.text = wallpaper.name
        label.textAlignment = .center
        label.textColor = .deskText
        accessibilityLabel = "Hình nền \(wallpaper.name)"
        addSubview(picture)
        addSubview(label)
        refresh()
    }
    override func refresh() {
        picture.layer.borderColor = (isSelected ? UIColor.deskAccent : hovered ? .deskSecondary : .deskLine).resolvedColor(with: traitCollection).cgColor
        picture.layer.borderWidth = isSelected ? 3.u : 1
    }
    override func layoutSubviews() {
        super.layoutSubviews()
        picture.frame = CGRect(x: 0, y: 0, width: bounds.width, height: bounds.height - 24.u)
        picture.round(10.u)
        label.font = .systemFont(ofSize: 12.u)
        label.frame = CGRect(x: 0, y: bounds.height - 20.u, width: bounds.width, height: 18.u)
        refresh()
    }
}
