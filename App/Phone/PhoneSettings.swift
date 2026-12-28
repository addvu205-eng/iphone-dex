import DesktopCore
import UIKit

/// Cùng một bộ cài đặt với cửa sổ Cài đặt trên desktop.
final class PhoneSettings: UITableViewController {
    private var sections: [(title: String, cells: [UITableViewCell], note: String?, tap: (() -> Void)?)] = []

    init() { super.init(style: .insetGrouped) }
    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    override func viewDidLoad() {
        super.viewDidLoad()
        NotificationCenter.default.addObserver(self, selector: #selector(mouseChanged), name: .mouseChanged, object: nil)
    }

    @objc private func mouseChanged() { if viewIfLoaded?.window != nil { rebuild() } }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        rebuild()
    }

    private func rebuild() {
        let preferences = Session.desktop.preferences
        let schemes: [(ColorScheme, String)] = [(.system, "Theo iPhone"), (.light, "Sáng"), (.dark, "Tối")]
        let scheme = picker("Chế độ màu", schemes, preferences.colorScheme) { value in Session.desktop.updatePreferences { $0.colorScheme = value } }
        let scale = picker("Cỡ giao diện", SettingsView.scales, preferences.scale) { value in Session.desktop.updatePreferences { $0.scale = value } }
        let version = UILabel()
        version.text = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String
        version.textColor = .secondaryLabel
        version.sizeToFit()
        sections = [
            ("Chuột Bluetooth", [cell(Session.phone?.mouse.status ?? "Chưa thấy chuột", nil), button("Cách nối chuột", .tintColor)],
             "iPhone chỉ nhận chuột khi bật AssistiveTouch. Ghép chuột trong mục Bluetooth thôi thì chưa đủ.", { MouseInput.showGuide() }),
            ("Desktop trên màn hình rời", [
                cell("Chế độ màu", scheme), cell("Cỡ giao diện", scale), wallpapers(),
                cell("Tốc độ con trỏ", slider("Tốc độ con trỏ", 0.4...2.5, preferences.cursorSensitivity) { value in
                    Session.desktop.updatePreferences { $0.cursorSensitivity = value }
                }),
                cell("Cỡ Dock", slider("Cỡ biểu tượng Dock", 32...58, preferences.dockIconSize) { value in
                    Session.desktop.updatePreferences { $0.dockIconSize = value.rounded() }
                }),
                cell("Phóng to Dock khi rê qua", toggle("Phóng to Dock khi rê qua", preferences.dockMagnify) { on in
                    Session.desktop.updatePreferences { $0.dockMagnify = on }
                }),
                cell("Tự ẩn Dock", toggle("Tự ẩn Dock", preferences.dockAutoHide) { on in Session.desktop.updatePreferences { $0.dockAutoHide = on } }),
            ], SettingsView.scaleNote, nil),
            ("Trang web", [button("Xóa dữ liệu web…", .systemRed)],
             "Xóa xong thì mọi trang, gồm cả Google, đều phải đăng nhập lại. Ghi chú và file không bị ảnh hưởng.", { SettingsView.askClear() }),
            ("App", [cell("Bản app", version)], "App không gửi dữ liệu dùng máy đi đâu.", nil),
        ]
        tableView.reloadData()
    }

    private func cell(_ name: String, _ control: UIView?) -> UITableViewCell {
        let cell = UITableViewCell()
        var content = UIListContentConfiguration.cell()
        content.text = name
        cell.contentConfiguration = content
        cell.accessoryView = control
        cell.selectionStyle = .none
        return cell
    }

    private func button(_ name: String, _ color: UIColor) -> UITableViewCell {
        let cell = cell(name, nil)
        cell.selectionStyle = .default
        cell.accessibilityTraits = .button
        var content = cell.contentConfiguration as? UIListContentConfiguration
        content?.textProperties.color = color
        cell.contentConfiguration = content
        return cell
    }

    private func picker<T: Equatable>(_ name: String, _ choices: [(T, String)], _ current: T, _ change: @escaping (T) -> Void) -> UIButton {
        let button = UIButton(configuration: .plain())
        button.showsMenuAsPrimaryAction = true
        button.changesSelectionAsPrimaryAction = true
        button.menu = UIMenu(children: choices.map { value, title in
            UIAction(title: title, state: value == current ? .on : .off) { _ in change(value) }
        })
        button.accessibilityLabel = name
        button.contentHorizontalAlignment = .trailing
        button.frame.size = CGSize(width: 170, height: 34)
        return button
    }

    private func slider(_ name: String, _ range: ClosedRange<Float>, _ value: Double, _ change: @escaping (Double) -> Void) -> UISlider {
        let slider = UISlider(frame: CGRect(x: 0, y: 0, width: 170, height: 34))
        (slider.minimumValue, slider.maximumValue, slider.value) = (range.lowerBound, range.upperBound, Float(value))
        slider.accessibilityLabel = name
        slider.addAction(UIAction { [weak slider] _ in if let slider { change(Double(slider.value)) } }, for: .valueChanged)
        return slider
    }

    private func toggle(_ name: String, _ isOn: Bool, _ change: @escaping (Bool) -> Void) -> UISwitch {
        let toggle = UISwitch()
        toggle.isOn = isOn
        toggle.accessibilityLabel = name
        toggle.addAction(UIAction { [weak toggle] _ in if let toggle { change(toggle.isOn) } }, for: .valueChanged)
        return toggle
    }

    private func wallpapers() -> UITableViewCell {
        let current = Wallpaper.named(Session.desktop.preferences.wallpaperID), dark = traitCollection.userInterfaceStyle == .dark
        let row = UIStackView(arrangedSubviews: Wallpaper.allCases.map { item in
            let button = UIButton(primaryAction: UIAction { [weak self] _ in
                Session.desktop.updatePreferences { $0.wallpaperID = item.rawValue }
                self?.rebuild()
            })
            button.configuration = nil
            button.setBackgroundImage(item.image(size: CGSize(width: 240, height: 180), dark: dark), for: .normal)
            button.round(12)
            button.clipsToBounds = true
            button.layer.borderWidth = item == current ? 3 : 0
            button.layer.borderColor = UIColor.tintColor.resolvedColor(with: traitCollection).cgColor
            button.accessibilityLabel = "Hình nền \(item.name)"
            button.accessibilityTraits = item == current ? [.button, .selected] : .button
            return button
        })
        row.distribution = .fillEqually
        row.spacing = 10
        row.translatesAutoresizingMaskIntoConstraints = false
        let cell = UITableViewCell()
        cell.selectionStyle = .none
        cell.contentView.addSubview(row)
        NSLayoutConstraint.activate([
            row.topAnchor.constraint(equalTo: cell.contentView.topAnchor, constant: 12),
            row.bottomAnchor.constraint(equalTo: cell.contentView.bottomAnchor, constant: -12),
            row.leadingAnchor.constraint(equalTo: cell.contentView.layoutMarginsGuide.leadingAnchor),
            row.trailingAnchor.constraint(equalTo: cell.contentView.layoutMarginsGuide.trailingAnchor),
            row.heightAnchor.constraint(equalToConstant: 60),
        ])
        return cell
    }

    override func numberOfSections(in tableView: UITableView) -> Int { sections.count }
    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int { sections[section].cells.count }
    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell { sections[indexPath.section].cells[indexPath.row] }
    override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? { sections[section].title }
    override func tableView(_ tableView: UITableView, titleForFooterInSection section: Int) -> String? { sections[section].note }
    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        if sections[indexPath.section].cells[indexPath.row].selectionStyle != .none { sections[indexPath.section].tap?() }
    }
}
