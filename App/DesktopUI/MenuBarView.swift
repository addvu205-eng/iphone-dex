import UIKit

final class MenuBarView: UIView {
    /// Tên menu và các mục, dựng lại mỗi lần mở.
    var menus: [(title: String, items: () -> [MenuItem])] = [] { didSet { rebuild() } }
    var onOpen: ((_ items: [MenuItem], _ at: CGPoint) -> Void)?
    var onSearch: (() -> Void)?
    private var titles: [Title] = []
    private let glass = UIVisualEffectView(effect: UIBlurEffect(style: .systemUltraThinMaterial))
    private let clock = UILabel(), battery = UIImageView(), percent = UILabel()
    private lazy var search = Title(symbol: "magnifyingglass", name: "Tìm nhanh")
    private var timer: Timer?

    init() {
        super.init(frame: .zero)
        glass.alpha = 0.55
        [glass, percent, battery, clock, search].forEach(addSubview)
        search.action = { [weak self] in self?.onSearch?() }
        UIDevice.current.isBatteryMonitoringEnabled = true
        timer = Timer.scheduledTimer(withTimeInterval: 5, repeats: true) { [weak self] _ in MainActor.assumeIsolated { self?.tick() } }
        tick()
    }
    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    private static let format: DateFormatter = {
        let format = DateFormatter()
        format.locale = Locale(identifier: "vi_VN")
        format.dateFormat = "EEE d 'thg' M  HH:mm"
        return format
    }()

    private func tick() {
        let text = Self.format.string(from: Date()).replacingOccurrences(of: "Th ", with: "T")
        guard text != clock.text || UIDevice.current.batteryLevel != lastLevel || UIDevice.current.batteryState != lastState else { return }
        clock.text = text
        (lastLevel, lastState) = (UIDevice.current.batteryLevel, UIDevice.current.batteryState)
        let charging = lastState == .charging || lastState == .full
        let level = lastLevel < 0 ? 100 : Int((lastLevel * 100).rounded())
        percent.text = lastLevel < 0 ? nil : "\(level)%"
        batteryName = charging ? "battery.100percent.bolt" : level > 87 ? "battery.100percent" : level > 62 ? "battery.75percent" : level > 37 ? "battery.50percent" : level > 12 ? "battery.25percent" : "battery.0percent"
        battery.accessibilityLabel = "Pin \(level) phần trăm"
        battery.isAccessibilityElement = true
        setNeedsLayout()
    }
    private var lastLevel: Float = -2
    private var lastState = UIDevice.BatteryState.unknown
    private var batteryName = "battery.100percent"

    private func rebuild() {
        titles.forEach { $0.removeFromSuperview() }
        titles = menus.enumerated().map { i, menu in
            let title = i == 0 ? Title(symbol: "macwindow.on.rectangle", name: "iPhone DeX") : Title(menu.title, bold: i == 1)
            title.action = { [weak self, weak title] in
                guard let self, let title else { return }
                onOpen?(menu.items(), CGPoint(x: title.frame.minX, y: bounds.maxY + 2.u))
            }
            addSubview(title)
            return title
        }
        setNeedsLayout()
    }

    /// Đang mở một menu mà rê sang tên khác thì mở luôn menu đó, như macOS.
    func hoveredMenu() { titles.first { $0.hovered }?.action?() }
    func isTitle(at point: CGPoint) -> Bool { titles.contains { $0.frame.contains(point) } }

    override func layoutSubviews() {
        super.layoutSubviews()
        glass.frame = bounds
        var x = 10.u
        for title in titles {
            title.frame = CGRect(x: x, y: 2.u, width: title.fittingWidth, height: bounds.height - 4.u)
            x += title.frame.width
        }
        let font = UIFont.systemFont(ofSize: 13.u, weight: .medium)
        for label in [clock, percent] {
            label.font = font
            label.textColor = .white
            label.layer.shadowOpacity = 0.35
            label.layer.shadowRadius = 1.5.u
            label.layer.shadowOffset = .zero
            label.sizeToFit()
        }
        battery.image = symbol(batteryName, 15)
        battery.tintColor = .white
        battery.sizeToFit()
        var right = bounds.width - 16.u
        for (view, gap) in [(clock, 12.u), (search, 6.u), (battery, 5.u), (percent, 0)] as [(UIView, CGFloat)] {
            if view === search { search.frame.size = CGSize(width: 30.u, height: bounds.height - 4.u) }
            view.center = CGPoint(x: right - view.bounds.width / 2, y: bounds.midY)
            right -= view.bounds.width + gap
        }
    }

    private final class Title: DexControl {
        private let label = UILabel(), image = UIImageView()
        private let symbolName: String?, bold: Bool

        init(_ text: String? = nil, symbol: String? = nil, bold: Bool = false, name: String? = nil) {
            (symbolName, self.bold) = (symbol, bold)
            super.init(frame: .zero)
            label.text = text
            label.textAlignment = .center
            image.contentMode = .center
            accessibilityLabel = name ?? text
            for view in [label, image] as [UIView] {
                view.layer.shadowOpacity = 0.35
                view.layer.shadowOffset = .zero
                view.layer.shadowRadius = 2
                addSubview(view)
            }
            label.textColor = .white
            image.tintColor = .white
        }
        var fittingWidth: CGFloat {
            label.font = .systemFont(ofSize: 13.u, weight: bold ? .bold : .medium)
            return symbolName == nil ? label.intrinsicContentSize.width + 20.u : 36.u
        }
        override func refresh() { backgroundColor = hovered || isHighlighted ? UIColor(white: 1, alpha: 0.22) : .clear }
        override func layoutSubviews() {
            super.layoutSubviews()
            round(6.u)
            _ = fittingWidth
            label.frame = bounds
            image.frame = bounds
            image.image = symbolName.flatMap { symbol($0, 13, .semibold) }
        }
    }
}
