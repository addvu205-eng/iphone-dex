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
    private let side = UIView(), scroll = UIScrollView(), heading = UILabel()
    private var buttons: [DexButton] = []
    private var rows: [(view: UIView, height: CGFloat)] = []

    init() {
        super.init(frame: .zero)
        side.backgroundColor = .deskSidebar
        scroll.contentInsetAdjustmentBehavior = .never
        heading.textColor = .deskText
        [side, scroll, heading].forEach(addSubview)
        buttons = Page.allCases.map { item in
            let button = DexButton(item.symbol, item.rawValue, name: item.rawValue, size: 13, style: .row) { [weak self] in
                self?.page = item
                self?.scroll.setContentOffset(.zero, animated: false)
                self?.restyle()
            }
            side.addSubview(button)
            return button
        }
        restyle()
    }
    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    var title: String { "Cài đặt" }
    var contentRef: String? { nil }

    func restyle() {
        rows.forEach { $0.view.removeFromSuperview() }
        rows = []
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
        let box = UIView()
        var x: CGFloat = 0
        for (i, name) in names.enumerated() {
            let button = button(name) { [weak self] in
                choose(i)
                self?.restyle()
            }
            button.isSelected = i == selected
            button.frame.origin.x = x
            x += button.frame.width + 6.u
            box.addSubview(button)
        }
        box.frame.size = CGSize(width: x - 6.u, height: 28.u)
        return box
    }

    func setActive(_ active: Bool) {
        if active { restyle() }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let width = min(200.u, bounds.width * 0.4)
        side.frame = CGRect(x: 0, y: 0, width: width, height: bounds.height)
        for (i, button) in buttons.enumerated() {
            button.isSelected = Page.allCases[i] == page
            button.frame = CGRect(x: 10.u, y: 56.u + CGFloat(i) * 34.u, width: width - 20.u, height: 32.u)
        }
        heading.text = page.rawValue
        heading.font = .systemFont(ofSize: 15.u, weight: .semibold)
        // Màn rộng thì cột nội dung giữ vừa tầm mắt và nằm giữa
        let column = max(0, min(640.u, bounds.width - width - 48.u)), left = (bounds.width - width - column) / 2
        heading.frame = CGRect(x: width + left, y: 0, width: column, height: barHeight)
        scroll.frame = CGRect(x: width, y: barHeight, width: bounds.width - width, height: max(0, bounds.height - barHeight))
        var y = 8.u
        for row in rows {
            row.view.frame = CGRect(x: left, y: y, width: column, height: row.height.u)
            y += row.height.u + 2.u
        }
        scroll.contentSize = CGSize(width: scroll.bounds.width, height: y + 16.u)
    }
}

private final class SettingRow: UIView {
    private let label: UILabel, control: UIView, line = UIView()
    init(_ name: String, _ control: UIView) {
        label = makeLabel(name, 13)
        self.control = control
        super.init(frame: .zero)
        line.backgroundColor = .deskLine
        [label, control, line].forEach(addSubview)
    }
    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }
    override func layoutSubviews() {
        super.layoutSubviews()
        if control is DexSlider { control.frame.size = CGSize(width: 220.u, height: 30.u) }
        if control is UILabel { control.frame.size = CGSize(width: bounds.width * 0.55, height: 30.u) }
        control.center = CGPoint(x: bounds.width - control.bounds.width / 2, y: bounds.midY)
        label.frame = CGRect(x: 0, y: 0, width: max(0, control.frame.minX - 12.u), height: bounds.height)
        line.frame = CGRect(x: 0, y: bounds.height - 1, width: bounds.width, height: 1)
    }
}

private final class PictureRow: UIView {
    init(_ buttons: [UIView]) {
        super.init(frame: .zero)
        buttons.forEach(addSubview)
    }
    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }
    override func layoutSubviews() {
        super.layoutSubviews()
        let gap = 12.u, count = CGFloat(max(1, subviews.count)), width = (bounds.width - gap * (count - 1)) / count
        for (i, view) in subviews.enumerated() { view.frame = CGRect(x: CGFloat(i) * (width + gap), y: 0, width: width, height: bounds.height) }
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
