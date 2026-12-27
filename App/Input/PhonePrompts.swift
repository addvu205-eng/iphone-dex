import UIKit
import UniformTypeIdentifiers

/// Hộp hỏi hiện trên iPhone, nơi chạm được (FR-023).
@MainActor enum PhonePrompts {
    /// Trả lời đúng một lần: WebKit dừng app nếu hộp hỏi bị bỏ rơi hoặc trả lời hai lần.
    @MainActor final class Answer<T> {
        private var reply: ((T) -> Void)?
        private let fallback: T
        init(_ fallback: T, _ reply: @escaping (T) -> Void) { (self.fallback, self.reply) = (fallback, reply) }
        func callAsFunction(_ value: T) {
            guard let reply else { return }
            self.reply = nil
            reply(value)
            // Chờ hộp hỏi đóng xong rồi lấy lại bàn phím cho màn hình rời
            Task {
                try? await Task.sleep(for: .milliseconds(500))
                Session.phone?.refresh()
            }
        }
        isolated deinit { reply?(fallback) }
    }

    static func alert(_ title: String, _ message: String, done: @escaping () -> Void = {}) {
        let answer = Answer((), done)
        let alert = make(title, message)
        alert.addAction(UIAlertAction(title: "Đóng", style: .default) { _ in answer(()) })
        present(alert)
    }

    static func confirm(_ title: String, _ message: String, button: String, destructive: Bool = false, done: @escaping (Bool) -> Void) {
        let answer = Answer(false, done)
        let alert = make(title, message)
        alert.addAction(UIAlertAction(title: "Hủy", style: .cancel) { _ in answer(false) })
        alert.addAction(UIAlertAction(title: button, style: destructive ? .destructive : .default) { _ in answer(true) })
        present(alert)
    }

    static func text(_ title: String, _ message: String, value: String, button: String, done: @escaping (String?) -> Void) {
        let answer = Answer<String?>(nil, done)
        let alert = make(title, message)
        alert.addTextField { $0.text = value }
        alert.addAction(UIAlertAction(title: "Hủy", style: .cancel) { _ in answer(nil) })
        alert.addAction(UIAlertAction(title: button, style: .default) { [weak alert] _ in answer(alert?.textFields?.first?.text ?? "") })
        present(alert)
    }

    static func files(multiple: Bool, folders: Bool = false, done: @escaping ([URL]?) -> Void) {
        let picker = Picker(forOpeningContentTypes: folders ? [.folder] : [.item], asCopy: !folders)
        picker.allowsMultipleSelection = multiple
        picker.answer = Answer<[URL]?>(nil, done)
        picker.delegate = picker
        present(picker)
    }

    private final class Picker: UIDocumentPickerViewController, UIDocumentPickerDelegate {
        var answer: Answer<[URL]?>?
        func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) { answer?(urls) }
        func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) { answer?(nil) }
    }

    private static func make(_ title: String, _ message: String) -> UIAlertController {
        // Chữ do trang đưa có thể dài vô hạn, đẩy nút ra khỏi màn hình
        UIAlertController(title: title, message: String(message.prefix(1000)), preferredStyle: .alert)
    }

    private static func present(_ controller: UIViewController) {
        guard var top = Session.phone?.viewIfLoaded?.window?.rootViewController else { return }
        while let next = top.presentedViewController, !next.isBeingDismissed { top = next }
        Session.desktop.toast("Hãy nhìn iPhone để trả lời.")
        top.present(controller, animated: true)
    }
}
