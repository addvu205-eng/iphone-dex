import DesktopCore
import UIKit

/// Ghi chú là file `.txt` trong `Documents/Ghi chú`, tự lưu sau 1 giây.
final class NotesView: UIView, WindowContent {
    var onChange: (() -> Void)?
    var onKeyboardTarget: ((KeyboardTarget?) -> Void)?
    private(set) var file: URL?
    /// File không phải chữ UTF-8: chỉ báo, tuyệt đối không ghi (FR-018).
    private(set) var isReadable = false
    private var isDirty = false
    private var timer: Timer?

    private let side = UIView(), list = UIScrollView(), line = UIView(), sideLine = UIView()
    private let heading = UILabel()
    private let new = DexButton("square.and.pencil", name: "Ghi chú mới", size: 15)
    private let delete = DexButton("trash", name: "Xóa ghi chú", size: 15)
    private lazy var tools = PillView([delete, new])
    private let editor = DesktopTextView()
    private let message = MessageView()
    private var rows: [Row] = []

    init(path: String?) {
        super.init(frame: .zero)
        Documents.prepare()
        side.backgroundColor = .deskSidebar
        line.backgroundColor = .deskLine
        sideLine.backgroundColor = .deskLine
        list.contentInsetAdjustmentBehavior = .never
        list.showsVerticalScrollIndicator = false
        heading.textColor = .deskText
        [side, editor, message, heading, tools, line, sideLine].forEach(addSubview)
        side.addSubview(list)
        new.action = { [weak self] in self?.create() }
        delete.action = { [weak self] in self?.askDelete() }
        editor.onBegin = { [weak self] in self?.updateTarget() }
        for name in [Notification.Name.documentMoved, .documentsChanged] {
            NotificationCenter.default.addObserver(self, selector: #selector(moved), name: name, object: nil)
        }
        if let url = Documents.resolve(path) ?? Self.all().first { show(url) } else { showEmpty() }
    }
    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    var title: String { file?.deletingPathExtension().lastPathComponent ?? "Ghi chú" }
    var contentRef: String? { file.flatMap(Documents.relative) }
    var text: String { editor.text }

    static func all() -> [URL] {
        let keys: Set<URLResourceKey> = [.contentModificationDateKey]
        let files = (try? FileManager.default.contentsOfDirectory(at: Documents.notes, includingPropertiesForKeys: Array(keys), options: .skipsHiddenFiles)) ?? []
        func date(_ url: URL) -> Date { (try? url.resourceValues(forKeys: keys))?.contentModificationDate ?? .distantPast }
        return files.filter { FileName.kind(of: $0.lastPathComponent) == .text }.map { ($0, date($0)) }.sorted { $0.1 > $1.1 }.map(\.0)
    }

    // MARK: Mở và lưu

    func show(_ url: URL) {
        save()
        file = url
        let text = Documents.noteText(url)
        isReadable = text != nil
        editor.mirror(text ?? "", NSRange(location: 0, length: 0))
        editor.setContentOffset(.zero, animated: false)
        if text == nil {
            message.show("exclamationmark.triangle", "Không đọc được file này", "File không phải chữ thường, hoặc không còn nữa. App giữ nguyên file, không ghi gì vào.", nil)
        }
        changed()
    }

    private func showEmpty() {
        (file, isReadable, isDirty) = (nil, false, false)
        editor.mirror("", NSRange(location: 0, length: 0))
        message.show("note.text", "Chưa có ghi chú nào", "Nhấp nút bút chì ở góc trên bên phải để viết ghi chú mới.", nil)
        changed()
    }

    private func changed() {
        message.isHidden = isReadable
        editor.isHidden = !isReadable
        delete.isEnabled = file != nil
        rebuild()
        updateTarget()
        onChange?()
    }

    func create() {
        save()
        do { show(try Documents.newNote()) } catch { Session.desktop.toast("Không tạo được ghi chú: \(error.localizedDescription)") }
    }

    /// Bàn phím vừa đổi chữ trong `editor`.
    func edited() {
        isDirty = true
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: false) { [weak self] _ in MainActor.assumeIsolated { self?.save() } }
    }

    func save() {
        timer?.invalidate()
        guard isDirty, isReadable, let url = file else { return }
        do {
            file = try Documents.saveNote(editor.text, to: url)
            isDirty = false
            rebuild()
            onChange?()
        } catch {
            Session.desktop.toast("Chưa lưu được ghi chú: \(error.localizedDescription). App sẽ thử lại.")
            edited()
        }
    }

    private func askDelete() {
        guard let url = file else { return }
        PhonePrompts.confirm("Xóa “\(title)”?", "Ghi chú bị xóa hẳn, không lấy lại được.", button: "Xóa", destructive: true) { yes in
            if yes { Documents.remove(url) }
        }
    }

    @objc private func moved(_ note: Notification) {
        guard let old = note.object as? URL, let file, let path = Documents.relative(file), let gone = Documents.relative(old) else { return reread() }
        guard path == gone || path.hasPrefix(gone + "/") else { return reread() }
        if let to = note.userInfo?["to"] as? URL {
            // Đổi tên thư mục chứa nó thì phần đuôi giữ nguyên
            self.file = path == gone ? to : to.appending(path: String(path.dropFirst(gone.count + 1)))
            rebuild()
            onChange?()
        } else {
            // Đã xóa: không được lưu lại
            isDirty = false
            if let next = Self.all().first { show(next) } else { showEmpty() }
        }
    }

    /// iPhone vừa rút khỏi màn hình rời có thể đã sửa đúng ghi chú này: lấy chữ mới, không thì lần gõ sau ghi đè mất.
    private func reread() {
        rebuild()
        guard !isDirty, isReadable, let file, let text = Documents.noteText(file), text != editor.text else { return }
        editor.mirror(text, NSRange(location: 0, length: 0))
        updateTarget()
    }

    // MARK: Hiện

    private func updateTarget() {
        guard isReadable else { onKeyboardTarget?(nil); return }
        onKeyboardTarget?(.native(editor, onChange: { [weak self] in self?.edited() }) { [weak self] press in
            guard press.key == .tab else { return false }
            guard let self, !press.modifiers.contains(.shift) else { return true }
            let range = editor.selectedRange
            let text = (editor.text as NSString).replacingCharacters(in: range, with: "\t")
            editor.mirror(text, NSRange(location: range.location + 1, length: 0))
            edited()
            updateTarget()
            return true
        })
    }

    private func rebuild() {
        rows.forEach { $0.removeFromSuperview() }
        rows = Self.all().map { url in
            let row = Row(url)
            row.isSelected = url.standardizedFileURL == file?.standardizedFileURL
            row.action = { [weak self] in self?.show(url) }
            list.addSubview(row)
            return row
        }
        setNeedsLayout()
    }

    func restyle() { rebuild() }
    func perform(_ shortcut: KeyPress) -> Bool {
        guard shortcut.key == .character("n") else { return false }
        create()
        return true
    }
    func setActive(_ active: Bool) { active ? updateTarget() : save() }
    func close() {
        save()
        NotificationCenter.default.removeObserver(self)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let width = min(240.u, bounds.width * 0.36)
        side.frame = CGRect(x: 0, y: 0, width: width, height: bounds.height)
        sideLine.frame = CGRect(x: width, y: 0, width: 1, height: bounds.height)
        list.frame = CGRect(x: 0, y: barHeight, width: width, height: max(0, bounds.height - barHeight))
        for (i, row) in rows.enumerated() { row.frame = CGRect(x: 10.u, y: CGFloat(i) * 56.u, width: width - 20.u, height: 52.u) }
        list.contentSize = CGSize(width: width, height: CGFloat(rows.count) * 56.u + 10.u)
        let page = CGRect(x: width, y: barHeight, width: max(0, bounds.width - width), height: max(0, bounds.height - barHeight))
        let minMargin = page.width < 320.u ? 16.u : 28.u
        let margin = max(minMargin, (page.width - 760.u) / 2)
        tools.frame = CGRect(x: bounds.width - tools.fittingWidth - 10.u, y: 8.u, width: tools.fittingWidth, height: 36.u)
        heading.text = title
        heading.font = .systemFont(ofSize: 15.u, weight: .semibold)
        let headingX = min(width + margin, max(width + minMargin, tools.frame.minX - 240.u))
        heading.frame = CGRect(x: headingX, y: 0, width: max(0, min(760.u, tools.frame.minX - headingX - 12.u)), height: barHeight)
        line.frame = CGRect(x: width, y: barHeight - 1, width: page.width, height: 1)
        message.frame = page
        editor.font = .systemFont(ofSize: 16.u)
        editor.frame = page
        // Màn rộng thì dòng chữ dài tối đa 760 và nằm giữa; lề nằm trong ô nên nhấp và cuộn ở lề vẫn được
        let inset = UIEdgeInsets(top: 20.u, left: margin, bottom: 28.u, right: margin)
        if editor.textContainerInset != inset {
            editor.textContainerInset = inset
            editor.setNeedsLayout()
        }
    }

    private final class Row: DexControl {
        private let name = UILabel(), detail = UILabel()
        init(_ url: URL) {
            super.init(frame: .zero)
            name.text = url.deletingPathExtension().lastPathComponent
            name.font = .systemFont(ofSize: 14.u, weight: .semibold)
            name.textColor = .deskText
            let date = (try? url.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate
            detail.text = date?.formatted(Date.FormatStyle(date: .numeric, time: .shortened, locale: Locale(identifier: "vi_VN")))
            detail.font = .systemFont(ofSize: 12.u)
            detail.textColor = .deskSecondary
            accessibilityLabel = name.text
            addSubview(name)
            addSubview(detail)
            refresh()
        }
        override func refresh() { backgroundColor = isSelected ? .deskSelection : hovered ? .deskHover : .clear }
        override func layoutSubviews() {
            super.layoutSubviews()
            round(8.u)
            name.font = .systemFont(ofSize: 14.u, weight: .semibold)
            detail.font = .systemFont(ofSize: 12.u)
            name.frame = CGRect(x: 12.u, y: 7.u, width: bounds.width - 24.u, height: 19.u)
            detail.frame = CGRect(x: 12.u, y: 27.u, width: bounds.width - 24.u, height: 16.u)
        }
    }
}

extension Documents {
    /// `nil`: không còn file hoặc không phải chữ UTF-8.
    static func noteText(_ url: URL) -> String? { (try? Data(contentsOf: url)).flatMap { String(data: $0, encoding: .utf8) } }

    static func newNote() throws -> URL {
        prepare()
        let url = free("Ghi chú mới.txt", in: notes)
        try Data().write(to: url, options: .withoutOverwriting)
        return url
    }

    /// Trả về chỗ lưu. Ghi chú chưa đặt tên thì lấy dòng đầu làm tên, chỉ một lần.
    @MainActor static func saveNote(_ text: String, to url: URL) throws -> URL {
        try Data(text.utf8).write(to: url, options: .atomic)
        let first = text.split(whereSeparator: \.isNewline).first.map { $0.trimmingCharacters(in: .whitespaces) } ?? ""
        guard url.lastPathComponent.hasPrefix("Ghi chú mới"), !first.isEmpty, !first.hasPrefix("Ghi chú mới") else { return url }
        let named = free(String(first.prefix(40)) + ".txt", in: url.deletingLastPathComponent())
        // Chữ đã lưu xong; đổi tên không được thì giữ tên cũ
        guard (try? FileManager.default.moveItem(at: url, to: named)) != nil else { return url }
        NotificationCenter.default.post(name: .documentMoved, object: url, userInfo: ["to": named])
        return named
    }

    /// Xóa rồi báo cho cửa sổ đang mở file đó.
    @MainActor static func remove(_ url: URL) {
        do {
            try FileManager.default.removeItem(at: url)
            NotificationCenter.default.post(name: .documentMoved, object: url)
        } catch { Session.notify("Không xóa được: \(error.localizedDescription)") }
    }

    /// `false`: tên trùng hoặc không đổi được, đã báo.
    @MainActor @discardableResult static func rename(_ url: URL, to name: String) -> Bool {
        let ext = url.hasDirectoryPath ? "" : url.pathExtension
        var name = FileName.safe(name)
        // Quên gõ đuôi thì giữ đuôi cũ, không thì file hết mở được
        if !ext.isEmpty, (name as NSString).pathExtension.lowercased() != ext.lowercased() { name += "." + ext }
        let new = url.deletingLastPathComponent().appending(path: name)
        guard new.lastPathComponent != url.lastPathComponent else { return true }
        do {
            try FileManager.default.moveItem(at: url, to: new)
            NotificationCenter.default.post(name: .documentMoved, object: url, userInfo: ["to": new])
            return true
        } catch {
            Session.notify("Không đổi được tên: \(error.localizedDescription)")
            return false
        }
    }
}
