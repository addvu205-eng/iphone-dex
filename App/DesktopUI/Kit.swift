import DesktopCore
import UIKit

/// Mọi số đo trên màn hình rời nhân với `unit`: 1 ở màn hình 1440×810 (contracts/ui.md).
@MainActor enum Desk { static var unit: CGFloat = 1 }
extension BinaryInteger { @MainActor var u: CGFloat { CGFloat(self) * Desk.unit } }
extension BinaryFloatingPoint { @MainActor var u: CGFloat { CGFloat(self) * Desk.unit } }

extension UIColor {
    convenience init(hex: UInt32, alpha: CGFloat = 1) {
        self.init(
            red: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255, blue: CGFloat(hex & 255) / 255, alpha: alpha)
    }
    static func pair(_ light: UInt32, _ dark: UInt32) -> UIColor {
        UIColor { UIColor(hex: $0.userInterfaceStyle == .dark ? dark : light) }
    }
    static let deskText = pair(0x1d1d1f, 0xececee)
    static let deskSecondary = pair(0x6b6b6b, 0x9a9a9f)
    static let deskWindow = pair(0xffffff, 0x1f1f21)
    static let deskSidebar = pair(0xededec, 0x2b2b2e)
    static let deskSelection = pair(0xd7d6d5, 0x47474b)
    static let deskAccent = pair(0x0070f5, 0x0a7bff)
    static let deskPill = pair(0xffffff, 0x363639)
    static let deskField = pair(0xf2f2f3, 0x323236)
    static let deskLine = UIColor { UIColor(white: $0.userInterfaceStyle == .dark ? 1 : 0, alpha: 0.12) }
    static let deskHover = UIColor { UIColor(white: $0.userInterfaceStyle == .dark ? 1 : 0, alpha: 0.08) }
    static let deskPress = UIColor { UIColor(white: $0.userInterfaceStyle == .dark ? 1 : 0, alpha: 0.16) }
}

extension UIView {
    func ancestor<T: UIView>(_ type: T.Type) -> T? {
        var view: UIView? = self
        while let current = view {
            if let found = current as? T { return found }
            view = current.superview
        }
        return nil
    }
    func round(_ radius: CGFloat) {
        layer.cornerRadius = radius
        layer.cornerCurve = .continuous
    }
}

@MainActor func makeLabel(_ text: String = "", _ size: CGFloat, _ weight: UIFont.Weight = .regular, _ color: UIColor = .deskText) -> UILabel {
    let label = UILabel()
    label.text = text
    label.font = .systemFont(ofSize: size.u, weight: weight)
    label.textColor = color
    return label
}

@MainActor func symbol(_ name: String, _ size: CGFloat, _ weight: UIImage.SymbolWeight = .regular) -> UIImage? {
    UIImage(systemName: name, withConfiguration: UIImage.SymbolConfiguration(pointSize: size.u, weight: weight))
}

@MainActor func ease(_ duration: Double = 0.2, _ changes: @escaping () -> Void, done: (() -> Void)? = nil) {
    guard !UIAccessibility.isReduceMotionEnabled else {
        changes()
        done?()
        return
    }
    UIView.animate(withDuration: duration, delay: 0, options: [.curveEaseOut, .allowUserInteraction, .beginFromCurrentState], animations: changes) { _ in done?() }
}

// MARK: Nút

/// Màn hình rời không có chạm, nên `NativePointer` đưa con trỏ vào các hàm này.
class DexControl: UIControl {
    var action: (() -> Void)?
    /// Số lần nhấp liên tiếp ở lần nhấp vừa rồi.
    var clicks = 1
    var hovered = false { didSet { if hovered != oldValue { refresh() } } }
    override var isHighlighted: Bool { didSet { refresh() } }
    override var isSelected: Bool { didSet { refresh() } }
    override var isEnabled: Bool { didSet { refresh() } }

    override init(frame: CGRect) {
        super.init(frame: frame)
        isAccessibilityElement = true
        accessibilityTraits = .button
        addTarget(self, action: #selector(fire), for: .touchUpInside)
    }
    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    @objc private func fire() { action?() }
    func refresh() {}
    func pressed(at point: CGPoint) {}
    func dragged(to point: CGPoint) {}
}

final class DexButton: DexControl {
    enum Style { case plain, field, prominent, row }
    let icon = UIImageView()
    let label = UILabel()
    var tint = UIColor.deskText { didSet { refresh() } }
    var symbolName: String? { didSet { setNeedsLayout() } }
    private let style: Style
    private let size: CGFloat
    private let weight: UIFont.Weight

    init(_ symbolName: String?, _ title: String? = nil, name: String, size: CGFloat = 15, weight: UIFont.Weight = .regular, style: Style = .plain, action: (() -> Void)? = nil) {
        (self.symbolName, self.size, self.weight, self.style) = (symbolName, size, weight, style)
        super.init(frame: .zero)
        self.action = action
        accessibilityLabel = name
        label.text = title
        label.lineBreakMode = .byTruncatingTail
        icon.contentMode = .center
        addSubview(icon)
        addSubview(label)
        refresh()
    }

    override func refresh() {
        let color = !isEnabled ? UIColor.deskSecondary.withAlphaComponent(0.5) : style == .prominent ? .white : tint
        icon.tintColor = style == .row && isEnabled ? (isSelected ? .deskAccent : tint == .deskText ? .deskAccent : tint) : color
        label.textColor = color
        backgroundColor = switch style {
        case .prominent: UIColor.deskAccent.withAlphaComponent(isEnabled ? (isHighlighted ? 0.75 : 1) : 0.4)
        case .field: isHighlighted ? .deskPress : isSelected ? .deskSelection : hovered ? .deskHover : .deskField
        default: isSelected ? .deskSelection : isHighlighted ? .deskPress : hovered && isEnabled ? .deskHover : .clear
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        round(min(bounds.height / 2, style == .plain ? 18.u : 8.u))
        label.font = .systemFont(ofSize: size.u, weight: weight)
        icon.image = symbolName.flatMap { symbol($0, size + 1, .medium) }
        let gap = 7.u, hasText = label.text?.isEmpty == false
        guard hasText else {
            icon.frame = bounds
            return
        }
        let text = min(label.intrinsicContentSize.width, max(0, bounds.width - (symbolName == nil ? 16.u : 48.u)))
        let image = symbolName == nil ? 0 : 22.u
        let total = text + (symbolName == nil ? 0 : image + gap)
        let x = style == .row ? 9.u : (bounds.width - total) / 2
        icon.frame = CGRect(x: x, y: 0, width: image, height: bounds.height)
        label.frame = CGRect(x: x + (symbolName == nil ? 0 : image + gap), y: 0, width: text, height: bounds.height)
    }

    var fittingWidth: CGFloat {
        label.font = .systemFont(ofSize: size.u, weight: weight)
        return label.intrinsicContentSize.width + (symbolName == nil ? 24.u : 53.u)
    }
}

final class DexSlider: DexControl {
    var range: ClosedRange<Double> = 0...1
    var value = 0.0 { didSet { setNeedsLayout() } }
    var onChange: ((Double) -> Void)?
    private let track = UIView(), fill = UIView(), knob = UIView()

    init(name: String, range: ClosedRange<Double>, value: Double, onChange: ((Double) -> Void)? = nil) {
        super.init(frame: .zero)
        (self.range, self.value, self.onChange) = (range, value, onChange)
        accessibilityLabel = name
        accessibilityTraits = .adjustable
        track.backgroundColor = .deskPress
        fill.backgroundColor = .deskAccent
        knob.backgroundColor = .white
        knob.layer.shadowOpacity = 0.25
        for view in [track, fill, knob] {
            view.isUserInteractionEnabled = false
            addSubview(view)
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let knobSize = 18.u, thick = 4.u, y = bounds.midY - thick / 2
        let part = CGFloat((value - range.lowerBound) / (range.upperBound - range.lowerBound))
        let x = part.isFinite ? max(0, min(1, part)) * (bounds.width - knobSize) : 0
        track.frame = CGRect(x: 0, y: y, width: bounds.width, height: thick)
        fill.frame = CGRect(x: 0, y: y, width: x + knobSize / 2, height: thick)
        knob.frame = CGRect(x: x, y: bounds.midY - knobSize / 2, width: knobSize, height: knobSize)
        for view in [track, fill, knob] { view.layer.cornerRadius = view.bounds.height / 2 }
        knob.layer.shadowRadius = 2.u
        knob.layer.shadowOffset = CGSize(width: 0, height: 1.u)
    }

    override func pressed(at point: CGPoint) { dragged(to: point) }
    override func dragged(to point: CGPoint) {
        let part = Double(max(0, min(1, (point.x - 9.u) / max(1, bounds.width - 18.u))))
        value = range.lowerBound + part * (range.upperBound - range.lowerBound)
        onChange?(value)
    }
}

final class DexSwitch: DexControl {
    var isOn: Bool { didSet { ease(0.15, layoutIfChanged) } }
    private let knob = UIView()

    init(name: String, isOn: Bool, onChange: @escaping (Bool) -> Void) {
        self.isOn = isOn
        super.init(frame: .zero)
        accessibilityLabel = name
        knob.backgroundColor = .white
        knob.isUserInteractionEnabled = false
        addSubview(knob)
        action = { [weak self] in
            guard let self else { return }
            self.isOn.toggle()
            onChange(self.isOn)
        }
    }

    private func layoutIfChanged() {
        setNeedsLayout()
        layoutIfNeeded()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        accessibilityValue = isOn ? "Bật" : "Tắt"
        let inset = 2.u, size = bounds.height - inset * 2
        backgroundColor = isOn ? .deskAccent : .deskPress
        layer.cornerRadius = bounds.height / 2
        knob.frame = CGRect(x: isOn ? bounds.width - size - inset : inset, y: inset, width: size, height: size)
        knob.layer.cornerRadius = size / 2
    }
}

/// Nhóm nút trên thanh cửa sổ: viên bo tròn cao 36, như macOS.
final class PillView: UIView {
    private let buttons: [DexButton]

    init(_ buttons: [DexButton]) {
        self.buttons = buttons
        super.init(frame: .zero)
        backgroundColor = .deskPill
        layer.shadowOpacity = 0.1
        buttons.forEach(addSubview)
    }
    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    var fittingWidth: CGFloat { CGFloat(buttons.count) * 38.u }

    override func layoutSubviews() {
        super.layoutSubviews()
        layer.cornerRadius = bounds.height / 2
        layer.borderWidth = 0.5
        layer.borderColor = UIColor.deskLine.resolvedColor(with: traitCollection).cgColor
        layer.shadowRadius = 4.u
        layer.shadowOffset = CGSize(width: 0, height: 1.u)
        for (i, button) in buttons.enumerated() { button.frame = CGRect(x: CGFloat(i) * 38.u, y: 0, width: 38.u, height: bounds.height) }
    }
}

// MARK: Kính

/// Kính của iOS 27. "Giảm độ trong suốt" bật thì dùng nền đặc.
final class GlassView: UIView {
    private let effect: UIVisualEffectView?
    let content: UIView

    init() {
        if UIAccessibility.isReduceTransparencyEnabled {
            effect = nil
            content = UIView()
            content.backgroundColor = .deskSidebar
        } else {
            let view = UIVisualEffectView(effect: UIGlassEffect(style: .regular))
            effect = view
            content = view.contentView
        }
        super.init(frame: .zero)
        addSubview(effect ?? content)
    }
    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    var radius: CGFloat = 0 { didSet { setNeedsLayout() } }

    override func layoutSubviews() {
        super.layoutSubviews()
        let view = effect ?? content
        view.frame = bounds
        view.round(radius)
        view.clipsToBounds = true
    }
}

// MARK: Biểu tượng

/// Biểu tượng bo góc: hình tự vẽ của app (nguồn ở `docs/bieu-tuong`), hoặc logo của trang trên nền trắng.
final class TileView: UIView {
    private let face = UIView(), image = UIImageView(), gradient = CAGradientLayer()
    private let rim = CAGradientLayer(), rimShape = CAShapeLayer()
    private var isLogo = false

    init(_ kind: WindowKind) {
        super.init(frame: .zero)
        build(UIImage(named: "icon-\(kind.rawValue)"))
    }

    init(_ site: PinnedSite) {
        super.init(frame: .zero)
        isLogo = true
        gradient.colors = [UIColor.white.cgColor, UIColor(hex: 0xe6eaf0).cgColor]
        face.layer.addSublayer(gradient)
        let logo = SiteIcons.cached(site)
        build(logo ?? UIImage(systemName: site.symbol))
        image.tintColor = UIColor(hex: site.color)
        guard logo == nil else { return }
        Task { [weak self] in
            if let logo = await SiteIcons.load(site) { self?.image.image = logo }
        }
    }
    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    private func build(_ picture: UIImage?) {
        isUserInteractionEnabled = false
        layer.shadowColor = UIColor.black.cgColor
        layer.shadowOpacity = 0.28
        face.clipsToBounds = true
        image.image = picture
        image.contentMode = .scaleAspectFit
        image.layer.minificationFilter = .trilinear  // hình 512 thu còn khoảng 60 vẫn mịn
        face.addSubview(image)
        // Viền sáng như mép kính
        let low: CGFloat = isLogo ? 0 : 1, edge: [(CGFloat, CGFloat)] = [(1, 0.8), (1, 0.12), (low, 0.1), (low, isLogo ? 0.14 : 0.42)]
        rim.colors = edge.map { UIColor(white: $0.0, alpha: $0.1).cgColor }
        rim.locations = [0, 0.35, 0.65, 1]
        rimShape.fillColor = nil
        rimShape.strokeColor = UIColor.black.cgColor
        rim.mask = rimShape
        face.layer.addSublayer(rim)
        addSubview(face)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let width = bounds.width
        face.frame = bounds
        face.round(width * 0.225)
        // Lớp vẽ tự chạy hiệu ứng khi đổi cỡ, chậm hơn hình lúc Dock phóng to
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        for layer in [gradient, rim, rimShape] { layer.frame = bounds }
        rimShape.lineWidth = width * 0.045  // nửa ngoài bị cắt theo góc bo
        rimShape.path = UIBezierPath(roundedRect: bounds, cornerRadius: width * 0.225).cgPath
        CATransaction.commit()
        image.frame = isLogo ? bounds.insetBy(dx: width * 0.17, dy: width * 0.17) : bounds
        layer.shadowPath = UIBezierPath(roundedRect: bounds, cornerRadius: width * 0.225).cgPath
        layer.shadowRadius = width * 0.05
        layer.shadowOffset = CGSize(width: 0, height: width * 0.03)
    }
}
