import DesktopCore
import QuickLookThumbnailing
import UIKit

final class FilesView: UIView, WindowContent {
    var onChange: (() -> Void)?
    var onKeyboardTarget: ((KeyboardTarget?) -> Void)?
    private(set) var folder = Documents.root
    private var selected: URL?

    private let side = UIView(), grid = UIScrollView(), heading = UILabel(), empty = MessageView(), sideLine = UIView(), barLine = UIView()
    private let up = DexButton("chevron.left", name: "Thư mục cha", size: 16)
    private lazy var tools = PillView([up])
    private let places: [(url: URL, button: DexButton)] = [
        (Documents.root, DexButton("internaldrive", "Trên iPhone", name: "Trên iPhone", size: 13, style: .row)),
        (Documents.downloads, DexButton("arrow.down.circle", "Tải về", name: "Tải về", size: 13, style: .row)),
        (Documents.notes, DexButton("note.text", "Ghi chú", name: "Ghi chú", size: 13, style: .row)),
    ]
    private let add = DexButton("square.and.arrow.down", "Lấy từ iPhone…", name: "Lấy file từ iPhone", size: 13, style: .row)
    private var items: [Item] = []

    init(path: String?) {
        super.init(frame: .zero)
        Documents.prepare()
        side.backgroundColor = .deskSidebar
        sideLine.backgroundColor = .deskLine
        barLine.backgroundColor = .deskLine
        grid.contentInsetAdjustmentBehavior = .never
        heading.textColor = .deskText
        [side, grid, empty, heading, tools, sideLine, barLine].forEach(addSubview)
        for place in places {
            side.addSubview(place.button)
            place.button.action = { [weak self] in self?.open(place.url) }
        }
        side.addSubview(add)
        add.action = { [weak self] in self?.importFiles() }
        up.action = { [weak self] in self?.goUp() }
        for name in [Notification.Name.documentMoved, .documentsChanged] {
            NotificationCenter.default.addObserver(self, selector: #selector(reload), name: name, object: nil)
        }
        if let url = Documents.resolve(path), url.hasDirectoryPath { folder = url }
        reload()
    }
    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    var title: String { isRoot ? "Trên iPhone" : folder.lastPathComponent }
    var contentRef: String? { Documents.relative(folder) }
    private var isRoot: Bool { Documents.relative(folder) == nil }
    var names: [String] { items.map(\.url.lastPathComponent) }

    func open(_ url: URL) {
        if url.hasDirectoryPath {
            (folder, selected) = (url, nil)
            grid.setContentOffset(.zero, animated: false)
            reload()
            updateTarget()
        } else {
            Session.desktop.openFile(url)
        }
    }

    private func goUp() { if !isRoot { open(folder.deletingLastPathComponent()) } }

    @objc private func reload() {
        if !FileManager.default.fileExists(atPath: folder.path) { folder = Documents.root }
        items.forEach { $0.removeFromSuperview() }
        items = Documents.contents(of: folder).map { url in
            let item = Item(url)
            item.action = { [weak self, weak item] in
                self?.select(url)
                if (item?.clicks ?? 1) == 2 { self?.open(url) }
            }
            grid.addSubview(item)
            return item
        }
        select(items.contains { $0.url == selected } ? selected : nil)
        empty.isHidden = !items.isEmpty
        empty.show("folder", "Thư mục trống", "File tải từ trang web nằm ở mục Tải về. Muốn lấy file có sẵn thì nhấp “Lấy từ iPhone…”.", nil)
        up.isEnabled = !isRoot
        for place in places { place.button.isSelected = place.url.standardizedFileURL.path == folder.standardizedFileURL.path }
        setNeedsLayout()
        onChange?()
    }

    private func select(_ url: URL?) {
        selected = url
        for item in items { item.isSelected = item.url == url }
    }

    private func importFiles() {
        let target = isRoot ? Documents.downloads : folder
        Documents.importFiles(into: target) { [weak self] in self?.open(target) }
    }

    // MARK: Lệnh

    func pointer(_ event: PointerEvent) {
        let hit = hitTest(event.point, with: nil)?.ancestor(Item.self)
        if event.phase == .down, grid.frame.contains(event.point) { select(hit?.url) }
        Session.desktop.native.handle(event, in: self)
    }

    func menu(at point: CGPoint) -> [MenuItem] {
        guard let url = hitTest(point, with: nil)?.ancestor(Item.self)?.url else {
            return grid.frame.contains(point) ? [MenuItem("Lấy từ iPhone…") { [weak self] in self?.importFiles() }] : []
        }
        let open = MenuItem("Mở") { [weak self] in self?.open(url) }
        if Documents.isFixed(url) { return [open] }
        return [
            open, .line,
            MenuItem("Đổi tên…") { Documents.askRename(url) },
            MenuItem("Xóa…") { Documents.askDelete(url) },
        ]
    }

    private func updateTarget() {
        onKeyboardTarget?(.keys { [weak self] in self?.key($0) })
    }

    private func key(_ press: KeyPress) {
        let index = items.firstIndex { $0.url == selected }
        let step: Int? = switch press.key {
        case .right: 1
        case .left: -1
        case .down: columns
        case .up: -columns
        default: nil
        }
        if let step, !items.isEmpty {
            let next = max(0, min(items.count - 1, (index ?? -step) + step))
            select(items[next].url)
            grid.scrollRectToVisible(items[next].frame, animated: false)
        } else if press.key == .enter, let selected {
            open(selected)
        } else if press.key == .backspace, press.modifiers == .command, let selected {
            Documents.askDelete(selected)
        } else if press.key == .backspace || press.key == .escape {
            goUp()
        }
    }

    func setActive(_ active: Bool) { if active { updateTarget() } }
    func restyle() { reload() }
    func close() { NotificationCenter.default.removeObserver(self) }

    private func gridMetrics(for gridWidth: CGFloat) -> (columns: Int, cellWidth: CGFloat, gap: CGFloat, startX: CGFloat) {
        let pad = gridWidth < 360.u ? 12.u : 24.u
        // Màn siêu rộng giữ lưới tối đa 1280 và căn giữa để không dàn hàng chục cột
        let contentWidth = max(0, min(1280.u, gridWidth - pad * 2))
        let cellWidth = min(124.u, contentWidth)
        let minGap = 12.u
        let count = cellWidth > 0 ? max(1, Int((contentWidth + minGap) / (cellWidth + minGap))) : 1
        let gap: CGFloat = count > 1 ? min(24.u, max(minGap, (contentWidth - CGFloat(count) * cellWidth) / CGFloat(count - 1))) : 0
        let total = CGFloat(count) * cellWidth + CGFloat(count - 1) * gap
        let startX = max(pad, (gridWidth - total) / 2)
        return (count, cellWidth, gap, startX)
    }

    private var columns: Int { gridMetrics(for: grid.bounds.width).columns }

    override func layoutSubviews() {
        super.layoutSubviews()
        let width = min(200.u, bounds.width * 0.36)
        side.frame = CGRect(x: 0, y: 0, width: width, height: bounds.height)
        sideLine.frame = CGRect(x: width, y: 0, width: 1, height: bounds.height)
        for (i, place) in places.enumerated() { place.button.frame = CGRect(x: 10.u, y: 56.u + CGFloat(i) * 34.u, width: width - 20.u, height: 32.u) }
        add.frame = CGRect(x: 10.u, y: bounds.height - 44.u, width: width - 20.u, height: 32.u)
        tools.frame = CGRect(x: width + 14.u, y: 8.u, width: tools.fittingWidth, height: 36.u)
        heading.text = title
        heading.font = .systemFont(ofSize: 15.u, weight: .semibold)
        heading.frame = CGRect(x: tools.frame.maxX + 12.u, y: 0, width: max(0, bounds.width - tools.frame.maxX - 24.u), height: barHeight)
        barLine.frame = CGRect(x: width, y: barHeight - 1, width: max(0, bounds.width - width), height: 1)
        grid.frame = CGRect(x: width, y: barHeight, width: max(0, bounds.width - width), height: max(0, bounds.height - barHeight))
        empty.frame = grid.frame
        let cellHeight = 124.u, vGap = 10.u, topPad = 14.u
        let m = gridMetrics(for: grid.bounds.width)
        for (i, item) in items.enumerated() {
            let col = CGFloat(i % m.columns), row = CGFloat(i / m.columns)
            item.frame = CGRect(x: m.startX + col * (m.cellWidth + m.gap), y: topPad + row * (cellHeight + vGap), width: m.cellWidth, height: cellHeight)
        }
        let rows = (items.count + m.columns - 1) / m.columns
        let contentH: CGFloat = rows == 0 ? 0 : topPad + CGFloat(rows) * cellHeight + CGFloat(max(0, rows - 1)) * vGap + 16.u
        grid.contentSize = CGSize(width: grid.bounds.width, height: contentH)
    }

    private final class Item: DexControl {
        let url: URL
        private let icon = UIImageView(), label = UILabel()
        private var isPicture = false

        init(_ url: URL) {
            self.url = url
            super.init(frame: .zero)
            label.text = url.lastPathComponent
            label.numberOfLines = 2
            label.textAlignment = .center
            label.lineBreakMode = .byTruncatingMiddle
            label.font = .systemFont(ofSize: 12.5.u)
            label.textColor = .deskText
            accessibilityLabel = url.lastPathComponent
            icon.contentMode = .scaleAspectFit
            icon.clipsToBounds = true
            icon.image = url.hasDirectoryPath ? folderImage(url, width: 80.u) : symbol(FileName.kind(of: url.lastPathComponent).symbol, 42, .light)
            icon.tintColor = .deskSecondary
            addSubview(icon)
            addSubview(label)
            guard !url.hasDirectoryPath else { return }
            let request = QLThumbnailGenerator.Request(fileAt: url, size: CGSize(width: 76.u, height: 64.u), scale: 2, representationTypes: .thumbnail)
            Task { [weak self] in
                guard let image = try? await QLThumbnailGenerator.shared.generateBestRepresentation(for: request).uiImage else { return }
                self?.icon.image = image
            }
        }
        override func refresh() {
            backgroundColor = isSelected ? .deskSelection : hovered ? .deskHover : .clear
            icon.alpha = isHighlighted ? 0.6 : 1
        }
        override func layoutSubviews() {
            super.layoutSubviews()
            round(10.u)
            let padX = min(18.u, bounds.width * 0.14)
            icon.frame = CGRect(x: padX, y: 10.u, width: max(0, bounds.width - padX * 2), height: 68.u)
            label.font = .systemFont(ofSize: 12.5.u)
            label.frame = CGRect(x: 6.u, y: 82.u, width: max(0, bounds.width - 12.u), height: 36.u)
        }
    }
}

extension FileKind {
    var symbol: String {
        switch self {
        case .pdf: "doc.richtext"
        case .image: "photo"
        case .video: "play.rectangle"
        case .text: "note.text"
        case .unsupported: "doc"
        }
    }
}

/// Việc với file dùng chung cho cửa sổ File trên desktop và mục File trên iPhone.
@MainActor extension Documents {
    /// Hai thư mục app cần, không cho đổi tên hay xóa.
    static func isFixed(_ url: URL) -> Bool { [notes, downloads].contains { $0.standardizedFileURL.path == url.standardizedFileURL.path } }

    /// Thư mục trước, rồi theo tên.
    static func contents(of folder: URL) -> [URL] {
        let urls = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.isDirectoryKey], options: .skipsHiddenFiles)) ?? []
        return urls.sorted {
            $0.hasDirectoryPath != $1.hasDirectoryPath
                ? $0.hasDirectoryPath : $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending
        }
    }

    static func importFiles(into folder: URL, done: @escaping () -> Void) {
        PhonePrompts.files(multiple: true) { urls in
            for url in urls ?? [] {
                do { try FileManager.default.moveItem(at: url, to: free(url.lastPathComponent, in: folder)) } catch {
                    Session.notify("Không lấy được “\(url.lastPathComponent)”: \(error.localizedDescription)")
                }
            }
            if urls?.isEmpty == false { done() }
        }
    }

    static func askRename(_ url: URL) {
        PhonePrompts.text("Đổi tên", "Tên mới của “\(url.lastPathComponent)”:", value: url.lastPathComponent, button: "Đổi tên") { name in
            if let name, !name.trimmingCharacters(in: .whitespaces).isEmpty { rename(url, to: name) }
        }
    }

    static func askDelete(_ url: URL) {
        guard !isFixed(url) else { return }
        let what = url.hasDirectoryPath ? "Thư mục và mọi thứ bên trong bị" : "File bị"
        PhonePrompts.confirm("Xóa “\(url.lastPathComponent)”?", "\(what) xóa hẳn, không lấy lại được.", button: "Xóa", destructive: true) { yes in
            if yes { remove(url) }
        }
    }
}
