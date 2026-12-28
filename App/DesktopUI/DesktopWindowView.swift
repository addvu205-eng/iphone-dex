import DesktopCore
import UIKit

final class DesktopWindowView: UIView {
    let content: any WindowContent
    let lights = LightsView()
    private let body = UIView()

    init(_ content: any WindowContent) {
        self.content = content
        super.init(frame: .zero)
        layer.shadowColor = UIColor.black.cgColor
        body.clipsToBounds = true
        body.backgroundColor = .deskWindow
        addSubview(body)
        body.addSubview(content)
        body.addSubview(lights)
    }
    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    var isActive = false {
        didSet {
            guard isActive != oldValue else { return }
            lights.isActive = isActive
            content.setActive(isActive)
            setNeedsLayout()
        }
    }
    /// Bám cạnh thì góc vuông hơn.
    var isFramed = true { didSet { setNeedsLayout() } }
    /// Phóng to: phủ kín, không bo góc, không viền.
    var isMaximized = false { didSet { setNeedsLayout() } }
    var isFullscreen = false { didSet { setNeedsLayout() } }

    override func layoutSubviews() {
        super.layoutSubviews()
        let isFlush = isFullscreen || isMaximized
        let radius = isFlush ? 0 : isFramed ? 18.u : 10.u
        body.frame = bounds
        body.round(radius)
        body.layer.borderWidth = isFlush ? 0 : 0.5
        body.layer.borderColor = UIColor.deskLine.resolvedColor(with: traitCollection).cgColor
        content.frame = bounds
        lights.isHidden = isFullscreen
        lights.frame = CGRect(x: 19.u - 5.u, y: 14.u, width: 70.u, height: 24.u)
        layer.shadowOpacity = isFlush ? 0 : isActive ? 0.34 : 0.18
        layer.shadowRadius = (isActive ? 24 : 12).u
        layer.shadowOffset = CGSize(width: 0, height: (isActive ? 12 : 6).u)
        layer.shadowPath = UIBezierPath(roundedRect: bounds, cornerRadius: radius).cgPath
    }

    override func traitCollectionDidChange(_ previous: UITraitCollection?) {
        super.traitCollectionDidChange(previous)
        setNeedsLayout()
    }
}

/// Ba nút đóng, thu nhỏ, phóng to. Rê vào cụm nút thì cả ba hiện ký hiệu.
final class LightsView: UIView {
    var onClose: (() -> Void)?
    var onMinimize: (() -> Void)?
    var onZoom: (() -> Void)?
    var isActive = false { didSet { buttons.forEach { $0.isOn = isActive } } }
    private var buttons: [Light] = []

    init() {
        super.init(frame: .zero)
        buttons = [
            Light("Đóng", "xmark", 0xff5f57) { [weak self] in self?.onClose?() },
            Light("Thu nhỏ", "minus", 0xfebc2e) { [weak self] in self?.onMinimize?() },
            Light("Phóng to", "arrow.up.left.and.arrow.down.right", 0x28c840) { [weak self] in self?.onZoom?() },
        ]
        buttons.forEach(addSubview)
        for button in buttons {
            button.onHover = { [weak self] in
                guard let self else { return }
                let any = buttons.contains { $0.hovered }
                buttons.forEach { $0.showsGlyph = any }
            }
        }
    }
    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    override func layoutSubviews() {
        super.layoutSubviews()
        // Tròn 14, cách nhau 9, vùng nhấp cao 24
        for (i, button) in buttons.enumerated() { button.frame = CGRect(x: CGFloat(i) * 23.u, y: 0, width: 24.u, height: 24.u) }
    }

    private final class Light: DexControl {
        var isOn = false { didSet { refresh() } }
        var showsGlyph = false { didSet { refresh() } }
        var onHover: (() -> Void)?
        private let dot = UIView(), glyph = UIImageView()
        private let color: UInt32, name: String

        init(_ label: String, _ name: String, _ color: UInt32, action: @escaping () -> Void) {
            (self.color, self.name) = (color, name)
            super.init(frame: .zero)
            self.action = action
            accessibilityLabel = label
            dot.isUserInteractionEnabled = false
            glyph.contentMode = .center
            glyph.tintColor = UIColor(white: 0, alpha: 0.6)
            addSubview(dot)
            dot.addSubview(glyph)
        }
        override var hovered: Bool { didSet { if hovered != oldValue { onHover?() } } }
        override func refresh() {
            dot.backgroundColor = isOn || showsGlyph ? UIColor(hex: color) : .deskPress
            dot.alpha = isHighlighted ? 0.7 : 1
            glyph.isHidden = !showsGlyph
        }
        override func layoutSubviews() {
            super.layoutSubviews()
            dot.frame = CGRect(x: 5.u, y: 5.u, width: 14.u, height: 14.u)
            dot.layer.cornerRadius = 7.u
            glyph.frame = dot.bounds
            glyph.image = symbol(name, 7.5, .bold)
            refresh()
        }
    }
}
