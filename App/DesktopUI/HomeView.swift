import DesktopCore
import UIKit

/// Lớp ngay trên hình nền: lịch tháng và các thư mục hay dùng. Nằm dưới mọi cửa sổ.
final class HomeView: UIView {
    var onOpen: ((URL) -> Void)?
    private let calendar = CalendarView()
    private var icons: [Icon] = []

    init() {
        super.init(frame: .zero)
        Documents.prepare()
        icons = [Documents.downloads, Documents.notes].map { url in
            let icon = Icon(url)
            icon.action = { [weak self, weak icon] in if icon?.clicks == 2 { self?.onOpen?(url) } }
            return icon
        }
        addSubview(calendar)
        icons.forEach(addSubview)
    }
    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    func pointer(_ event: PointerEvent) {
        if event.phase == .down { for icon in icons { icon.isSelected = icon.frame.contains(event.point) } }
        Session.desktop.native.handle(event, in: self)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        calendar.frame = CGRect(x: 16.u, y: 45.u, width: 164.u, height: 164.u)
        calendar.setNeedsDisplay()
        for (i, icon) in icons.enumerated() { icon.frame = CGRect(x: bounds.width - 112.u, y: 45.u + CGFloat(i) * 98.u, width: 96.u, height: 90.u) }
    }

    private final class Icon: DexControl {
        private let picture = UIImageView(), label = UILabel(), url: URL

        init(_ url: URL) {
            self.url = url
            super.init(frame: .zero)
            label.text = url.lastPathComponent
            label.textAlignment = .center
            label.textColor = .white
            label.layer.shadowOpacity = 0.7
            label.layer.shadowOffset = .zero
            accessibilityLabel = url.lastPathComponent
            accessibilityHint = "Nhấp đúp để mở"
            addSubview(picture)
            addSubview(label)
        }
        override func refresh() {
            backgroundColor = isSelected ? UIColor(white: 1, alpha: 0.22) : .clear
            picture.alpha = isHighlighted ? 0.7 : 1
        }
        override func layoutSubviews() {
            super.layoutSubviews()
            round(10.u)
            picture.image = folderImage(url, width: 64.u)
            picture.frame = CGRect(x: bounds.midX - 32.u, y: 6.u, width: 64.u, height: 51.u)
            label.font = .systemFont(ofSize: 12.u, weight: .medium)
            label.layer.shadowRadius = 2.u
            label.frame = CGRect(x: 0, y: 64.u, width: bounds.width, height: 18.u)
        }
    }
}

/// Lịch tháng này, ngày hôm nay có vòng đỏ.
final class CalendarView: UIView {
    static let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.firstWeekday = 2
        return calendar
    }()

    init() {
        super.init(frame: .zero)
        backgroundColor = .pair(0xffffff, 0x262628)
        clipsToBounds = true
        isAccessibilityElement = true
        NotificationCenter.default.addObserver(forName: .NSCalendarDayChanged, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.setNeedsDisplay() }
        }
    }
    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    /// Các ô từ thứ Hai; `nil` là ô trống trước ngày 1.
    static func days(of date: Date) -> [Int?] {
        guard let range = calendar.range(of: .day, in: .month, for: date), let first = calendar.dateInterval(of: .month, for: date)?.start else { return [] }
        let blanks = (calendar.component(.weekday, from: first) - calendar.firstWeekday + 7) % 7
        return Array(repeating: nil, count: blanks) + range.map { $0 }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        round(24.u)
    }

    override func draw(_ rect: CGRect) {
        let now = Date(), today = Self.calendar.component(.day, from: now), month = Self.calendar.component(.month, from: now), days = Self.days(of: now)
        accessibilityLabel = "Lịch, hôm nay ngày \(today) tháng \(month)"
        let each = 19.4.u, left = 14.u, step = days.count > 35 ? 16.5.u : 19.u
        func write(_ text: String, _ size: CGFloat, _ weight: UIFont.Weight, _ color: UIColor, center: CGPoint? = nil) {
            let font = UIFont.systemFont(ofSize: size.u, weight: weight)
            let line = NSAttributedString(string: text, attributes: [.font: font, .foregroundColor: color]), box = line.size()
            line.draw(at: center.map { CGPoint(x: $0.x - box.width / 2, y: $0.y - box.height / 2) } ?? CGPoint(x: left + 4.u, y: 17.u))
        }
        write("THÁNG \(month)", 11, .bold, .systemRed)
        for (i, name) in ["T2", "T3", "T4", "T5", "T6", "T7", "CN"].enumerated() {
            write(name, 10, .semibold, i > 4 ? .deskSecondary : .deskText, center: CGPoint(x: left + (CGFloat(i) + 0.5) * each, y: 43.u))
        }
        for (i, day) in days.enumerated() {
            guard let day else { continue }
            let center = CGPoint(x: left + (CGFloat(i % 7) + 0.5) * each, y: 43.u + CGFloat(i / 7 + 1) * step)
            if day == today {
                UIColor.systemRed.setFill()
                UIBezierPath(ovalIn: CGRect(x: center.x - 9.u, y: center.y - 9.u, width: 18.u, height: 18.u)).fill()
            }
            write("\(day)", 10.5, .semibold, day == today ? .white : i % 7 > 4 ? .deskSecondary : .deskText, center: center)
        }
    }
}

/// Thư mục xanh tự vẽ, có ký hiệu riêng cho hai thư mục của app.
@MainActor func folderImage(_ url: URL, width w: CGFloat) -> UIImage {
    let h = w * 0.8
    let glyph: String? = switch url.standardizedFileURL.path {
    case Documents.downloads.standardizedFileURL.path: "arrow.down.circle"
    case Documents.notes.standardizedFileURL.path: "note.text"
    default: nil
    }
    return UIGraphicsImageRenderer(size: CGSize(width: w, height: h)).image { context in
        func box(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat, _ radius: CGFloat) -> UIBezierPath {
            UIBezierPath(roundedRect: CGRect(x: x * w, y: y * h, width: width * w, height: height * h), cornerRadius: radius * w)
        }
        UIColor(hex: 0x4eb2e2).setFill()
        box(0, 0, 0.4, 0.4, 0.055).fill()
        box(0, 0.1, 1, 0.85, 0.06).fill()
        let slope = UIBezierPath()
        slope.move(to: CGPoint(x: 0.36 * w, y: 0))
        slope.addLine(to: CGPoint(x: 0.47 * w, y: 0.1 * h))
        slope.addLine(to: CGPoint(x: 0.36 * w, y: 0.12 * h))
        slope.fill()
        UIColor.white.setFill()
        box(0.035, 0.155, 0.93, 0.3, 0.035).fill()
        context.cgContext.saveGState()
        box(0, 0.23, 1, 0.77, 0.06).addClip()
        let colors = [UIColor(hex: 0x80d3f8).cgColor, UIColor(hex: 0x46aee0).cgColor] as CFArray
        if let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: nil) {
            context.cgContext.drawLinearGradient(gradient, start: CGPoint(x: 0, y: 0.23 * h), end: CGPoint(x: 0, y: h), options: [])
        }
        context.cgContext.restoreGState()
        guard let glyph, let mark = UIImage(systemName: glyph, withConfiguration: UIImage.SymbolConfiguration(pointSize: w * 0.3))?
            .withTintColor(UIColor(hex: 0x2b8fc4), renderingMode: .alwaysOriginal) else { return }
        mark.draw(at: CGPoint(x: (w - mark.size.width) / 2, y: 0.615 * h - mark.size.height / 2))
    }
}
