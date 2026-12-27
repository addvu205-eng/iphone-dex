import DesktopCore
import UIKit

final class PhoneNotes: PhoneList {
    override var emptyText: (symbol: String, title: String, detail: String) {
        ("note.text", "Chưa có ghi chú nào", "Chạm nút bút chì ở góc trên bên phải để viết.")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        Documents.prepare()
        let new = UIBarButtonItem(image: UIImage(systemName: "square.and.pencil"), primaryAction: UIAction { [weak self] _ in self?.create() })
        new.accessibilityLabel = "Ghi chú mới"
        navigationItem.rightBarButtonItem = new
    }

    override func load() -> [URL] { NotesView.all() }
    override func open(_ url: URL) { navigationController?.pushViewController(NoteEditor(url), animated: true) }

    private func create() {
        do { navigationController?.pushViewController(NoteEditor(try Documents.newNote(), isNew: true), animated: true) } catch {
            Session.notify("Không tạo được ghi chú: \(error.localizedDescription)")
        }
    }
}

/// Sửa một ghi chú, tự lưu sau 1 giây, khi rời trang và khi app xuống nền.
final class NoteEditor: UIViewController, UITextViewDelegate {
    let editor = UITextView()
    private(set) var file: URL
    private let isNew: Bool
    private var isDirty = false
    private var timer: Timer?

    init(_ file: URL, isNew: Bool = false) {
        (self.file, self.isNew) = (file, isNew)
        super.init(nibName: nil, bundle: nil)
        navigationItem.largeTitleDisplayMode = .never
    }
    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        editor.font = .preferredFont(forTextStyle: .body)
        editor.adjustsFontForContentSizeCategory = true
        editor.alwaysBounceVertical = true
        editor.keyboardDismissMode = .interactive
        editor.textContainerInset = UIEdgeInsets(top: 12, left: 16, bottom: 24, right: 16)
        editor.accessibilityLabel = "Nội dung ghi chú"
        editor.delegate = self
        editor.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(editor)
        NSLayoutConstraint.activate([
            editor.topAnchor.constraint(equalTo: view.topAnchor),
            editor.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            editor.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            editor.bottomAnchor.constraint(equalTo: view.keyboardLayoutGuide.topAnchor),
        ])
        let delete = UIBarButtonItem(image: UIImage(systemName: "trash"), primaryAction: UIAction { [weak self] _ in
            if let self { Documents.askDelete(file) }
        })
        delete.accessibilityLabel = "Xóa ghi chú"
        navigationItem.rightBarButtonItem = delete
        if let text = Documents.noteText(file) { editor.text = text } else {
            // Không phải chữ UTF-8 thì không cho sửa, để không bao giờ ghi đè (FR-018)
            editor.isHidden = true
            var message = UIContentUnavailableConfiguration.empty()
            message.image = UIImage(systemName: "exclamationmark.triangle")
            message.text = "Không đọc được file này"
            message.secondaryText = "File không phải chữ thường, hoặc không còn nữa. App giữ nguyên file, không ghi gì vào."
            contentUnavailableConfiguration = message
        }
        updateTitle()
        NotificationCenter.default.addObserver(self, selector: #selector(moved), name: .documentMoved, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(save), name: UIScene.willDeactivateNotification, object: nil)
    }

    /// Cùng ghi chú có thể vừa được sửa ở mục khác: lấy chữ mới, không thì lần gõ sau ghi đè mất.
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        if !isDirty, !editor.isHidden, let text = Documents.noteText(file), text != editor.text { editor.text = text }
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        if isNew, editor.text.isEmpty { editor.becomeFirstResponder() }
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        save()
    }

    private func updateTitle() { title = file.deletingPathExtension().lastPathComponent }

    func textViewDidChange(_ textView: UITextView) {
        isDirty = true
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: false) { [weak self] _ in MainActor.assumeIsolated { self?.save() } }
    }

    @objc func save() {
        timer?.invalidate()
        guard isDirty else { return }
        do {
            file = try Documents.saveNote(editor.text, to: file)
            isDirty = false
            updateTitle()
        } catch {
            Session.notify("Chưa lưu được ghi chú: \(error.localizedDescription). App sẽ thử lại.")
            textViewDidChange(editor)
        }
    }

    @objc private func moved(_ note: Notification) {
        guard let old = note.object as? URL, let path = Documents.relative(file), path == Documents.relative(old) else { return }
        if let to = note.userInfo?["to"] as? URL {
            file = to
            updateTitle()
        } else {
            // Đã xóa: không được lưu lại
            isDirty = false
            timer?.invalidate()
            navigationController?.popViewController(animated: true)
        }
    }
}
