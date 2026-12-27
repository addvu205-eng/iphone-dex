import DesktopCore
import UIKit

/// Danh sách file có đổi tên, xóa bằng vuốt hoặc giữ tay.
class PhoneList: UITableViewController {
    private(set) var urls: [URL] = []

    init() { super.init(style: .insetGrouped) }
    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    func load() -> [URL] { [] }
    func open(_ url: URL) {}
    var emptyText: (symbol: String, title: String, detail: String) { ("folder", "", "") }

    override func viewDidLoad() {
        super.viewDidLoad()
        for name in [Notification.Name.documentMoved, .documentsChanged] {
            NotificationCenter.default.addObserver(self, selector: #selector(reload), name: name, object: nil)
        }
    }
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        reload()
    }

    @objc func reload() {
        urls = load()
        tableView.reloadData()
        var empty = UIContentUnavailableConfiguration.empty()
        empty.image = UIImage(systemName: emptyText.symbol)
        empty.text = emptyText.title
        empty.secondaryText = emptyText.detail
        contentUnavailableConfiguration = urls.isEmpty ? empty : nil
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int { urls.count }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let url = urls[indexPath.row], cell = UITableViewCell()
        let values = try? url.resourceValues(forKeys: [.contentModificationDateKey, .fileSizeKey])
        let date = values?.contentModificationDate?.formatted(Date.FormatStyle(date: .numeric, time: .shortened, locale: Locale(identifier: "vi_VN")))
        var content = UIListContentConfiguration.subtitleCell()
        content.textProperties.numberOfLines = 2
        content.textProperties.lineBreakMode = .byTruncatingMiddle
        content.secondaryTextProperties.color = .secondaryLabel
        if url.hasDirectoryPath {
            content.text = url.lastPathComponent
            content.image = folderImage(url, width: 40)
            cell.accessoryType = .disclosureIndicator
        } else {
            let kind = FileName.kind(of: url.lastPathComponent)
            content.text = kind == .text ? url.deletingPathExtension().lastPathComponent : url.lastPathComponent
            let size = kind == .text ? nil : values?.fileSize.map { Int64($0).formatted(.byteCount(style: .file)) }
            content.secondaryText = [date, size].compactMap { $0 }.joined(separator: ", ")
            content.image = UIImage(systemName: kind.symbol)
        }
        content.imageProperties.reservedLayoutSize.width = 40
        cell.contentConfiguration = content
        return cell
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        open(urls[indexPath.row])
    }

    override func tableView(_ tableView: UITableView, trailingSwipeActionsConfigurationForRowAt indexPath: IndexPath) -> UISwipeActionsConfiguration? {
        let url = urls[indexPath.row]
        guard !Documents.isFixed(url) else { return UISwipeActionsConfiguration(actions: []) }
        let delete = UIContextualAction(style: .destructive, title: "Xóa") { _, _, done in
            Documents.askDelete(url)
            done(false)
        }
        let rename = UIContextualAction(style: .normal, title: "Đổi tên") { _, _, done in
            Documents.askRename(url)
            done(true)
        }
        let actions = UISwipeActionsConfiguration(actions: [delete, rename])
        actions.performsFirstActionWithFullSwipe = false
        return actions
    }

    override func tableView(_ tableView: UITableView, contextMenuConfigurationForRowAt indexPath: IndexPath, point: CGPoint) -> UIContextMenuConfiguration? {
        let url = urls[indexPath.row]
        guard !Documents.isFixed(url) else { return nil }
        return UIContextMenuConfiguration(actionProvider: { _ in
            UIMenu(children: [
                UIAction(title: "Đổi tên…", image: UIImage(systemName: "pencil")) { _ in Documents.askRename(url) },
                UIAction(title: "Xóa…", image: UIImage(systemName: "trash"), attributes: .destructive) { _ in Documents.askDelete(url) },
            ])
        })
    }
}

final class PhoneFiles: PhoneList {
    private let folder: URL
    private var isRoot: Bool { Documents.relative(folder) == nil }

    init(_ folder: URL) {
        self.folder = folder
        super.init()
        title = folder.lastPathComponent
    }

    override var emptyText: (symbol: String, title: String, detail: String) {
        ("folder", "Thư mục trống", "File tải từ trang web nằm ở mục Tải về. Muốn lấy file có sẵn trong iPhone thì chạm nút ở góc trên bên phải.")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        Documents.prepare()
        let add = UIBarButtonItem(image: UIImage(systemName: "square.and.arrow.down"), primaryAction: UIAction { [weak self] _ in self?.add() })
        add.accessibilityLabel = "Lấy file từ iPhone"
        navigationItem.rightBarButtonItem = add
    }

    override func load() -> [URL] { Documents.contents(of: folder) }

    override func open(_ url: URL) {
        if url.hasDirectoryPath {
            navigationController?.pushViewController(PhoneFiles(url), animated: true)
        } else if FileName.kind(of: url.lastPathComponent) == .text {
            navigationController?.pushViewController(NoteEditor(url), animated: true)
        } else {
            Session.phone?.preview(url)
        }
    }

    private func add() {
        let target = isRoot ? Documents.downloads : folder
        Documents.importFiles(into: target) { [weak self] in
            guard let self else { return }
            if isRoot { open(target) } else { reload() }
        }
    }
}
