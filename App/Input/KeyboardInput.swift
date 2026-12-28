import DesktopCore
import UIKit

/// Nơi nhận chữ và phím trên màn hình rời.
enum KeyboardTarget {
    case web(WebTextTarget, onEdit: (TextEdit, _ changed: @escaping () -> Void) -> Void, onKey: (KeyPress) -> Void)
    /// `onKey` trả `false` thì ô chữ tự xử lý phím.
    case native(DesktopTextView, onChange: () -> Void, onKey: (KeyPress) -> Bool)
    case keys((KeyPress) -> Void)
}

/// Ô ẩn trên iPhone luôn giữ bàn phím; chữ và phím chuyển sang nơi đang dùng trên màn hình rời.
/// Không ghi log và không lưu bất cứ chữ nào.
final class KeyboardInput: UIView, UITextViewDelegate, UITextFieldDelegate {
    var onShortcut: ((KeyPress) -> Bool)?
    /// Tên miền hoặc tên app đang nhận chữ; `nil` khi không gõ vào đâu.
    var onChange: (() -> Void)?
    private(set) var target: KeyboardTarget?
    private let field = Field()
    private let secure = SecureField()
    /// Phần chữ trang đã nhận.
    private var sent = ""
    private var isMirroring = false

    override init(frame: CGRect) {
        super.init(frame: CGRect(x: 0, y: 0, width: 1, height: 1))
        clipsToBounds = true
        alpha = 0.02  // trong suốt hẳn thì hệ thống không cho giữ bàn phím
        accessibilityElementsHidden = true
        field.frame = CGRect(x: 0, y: 0, width: 300, height: 100)
        secure.frame = CGRect(x: 0, y: 0, width: 300, height: 40)
        field.delegate = self
        field.owner = self
        secure.delegate = self
        secure.owner = self
        secure.isSecureTextEntry = true
        secure.addTarget(self, action: #selector(secureChanged), for: .editingChanged)
        addSubview(field)
        addSubview(secure)
    }
    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    var isTyping: Bool {
        switch target {
        case .web, .native: true
        default: false
        }
    }
    /// Người dùng có thể giấu bàn phím để lấy chỗ cho touchpad.
    var showsKeyboard = true { didSet { if showsKeyboard != oldValue { refresh() } } }
    var webTarget: WebTextTarget? { if case .web(let web, _, _) = target { web } else { nil } }
    private var isSecure: Bool { [.password, .code].contains(webTarget?.kind) }

    func setTarget(_ new: KeyboardTarget?) {
        if case .native(let view, _, _) = target {
            if case .native(let next, _, _) = new, next === view {} else { view.isActive = false }
        }
        target = new
        sent = ""
        secure.text = ""
        isMirroring = true
        switch new {
        case .native(let view, _, _):
            view.isActive = true
            // Cùng bề rộng và font thì phím lên, xuống đi đúng dòng như trên màn hình rời
            field.frame.size.width = max(50, view.isSingleLine ? 5000 : view.bounds.width)
            field.font = view.font
            field.text = view.text
            field.selectedRange = view.selectedRange
            view.onSelect = { [weak self] range in
                self?.isMirroring = true
                self?.field.selectedRange = range
                self?.isMirroring = false
            }
        default: field.text = ""
        }
        isMirroring = false
        if isTyping { showsKeyboard = true }
        refresh()
    }

    /// Giữ bàn phím sau khi hộp hỏi hoặc trang trên iPhone vừa đóng.
    func refresh() {
        let kind = webTarget?.kind
        field.keyboardType = switch kind {
        case .email: .emailAddress
        case .url: .URL
        case .number: .numbersAndPunctuation
        default: .default
        }
        field.textContentType = kind == .email ? .username : nil
        secure.keyboardType = kind == .code ? .numbersAndPunctuation : .default
        secure.textContentType = kind == .code ? .oneTimeCode : .password
        let input: UIView? = isTyping && showsKeyboard ? nil : UIView()
        (field.inputView, secure.inputView) = (input, input)
        defer { onChange?() }
        guard Session.phone?.canType == true else { return }
        let responder: UIView = isSecure ? secure : field
        if responder.isFirstResponder { responder.reloadInputViews() } else { responder.becomeFirstResponder() }
    }

    // MARK: Chữ

    func textViewDidChange(_ textView: UITextView) { changed(field.text ?? "") }
    @objc private func secureChanged() { changed(secure.text ?? "") }

    private func changed(_ text: String) {
        guard !isMirroring else { return }
        switch target {
        case .native(let view, let onChange, _):
            view.mirror(text, field.selectedRange)
            if field.markedTextRange == nil { onChange() }
        case .web(_, let onEdit, _):
            // Chữ đang ghép (tiếng Nhật, Trung) chưa chốt thì chưa gửi
            guard field.markedTextRange == nil || isSecure, let edit = TextEdit(from: sent, to: text) else { return }
            sent = text
            onEdit(edit) { [weak self] in self?.clear() }
        default: clear()
        }
    }

    /// Chốt chữ bộ gõ đang ghép dở. Không chốt trước khi nhấp chỗ khác hoặc bấm phím tắt thì chữ đó mất.
    func commit() {
        guard field.markedTextRange != nil else { return }
        field.unmarkText()
        changed(field.text)
    }

    private func clear() {
        isMirroring = true
        (sent, field.text, secure.text) = ("", "", "")
        isMirroring = false
    }

    func textViewDidChangeSelection(_ textView: UITextView) {
        guard !isMirroring else { return }
        switch target {
        case .native(let view, _, _): view.mirror(field.text, field.selectedRange)
        case .web:
            // Dấu nháy thật nằm trong trang; ở đây luôn gõ tiếp vào cuối
            let end = NSRange(location: field.text.utf16.count, length: 0)
            if field.markedTextRange == nil, field.selectedRange != end { field.selectedRange = end }
        default: break
        }
    }

    func textView(_ textView: UITextView, shouldChangeTextIn range: NSRange, replacementText text: String) -> Bool {
        guard text.contains(where: \.isNewline) else { return true }
        if text == "\n" {
            switch target {
            case .native(let view, _, _) where !view.isSingleLine: return true
            default:
                _ = press(KeyPress(key: .enter))
                return false
            }
        }
        // Dán nhiều dòng vào ô một dòng: không được thành nhiều lần Enter
        let multiline = switch target {
        case .native(let view, _, _): !view.isSingleLine
        case .web(let web, _, _): web.kind == .multiline
        default: false
        }
        if multiline { return true }
        let line = text.split(whereSeparator: \.isNewline).joined(separator: " ")
        field.selectedRange = range
        field.insertText(line)
        return false
    }

    /// Nút Return của bàn phím trên màn hình, ở ô mật khẩu và mã.
    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        press(KeyPress(key: .enter))
        return false
    }

    // MARK: Phím

    /// `true` khi đã xử lý; `false` thì để ô ẩn tự làm.
    @discardableResult
    func press(_ press: KeyPress) -> Bool {
        commit()
        if onShortcut?(press) == true { return true }
        let command = press.modifiers.contains(.command) || press.modifiers.contains(.control)
        switch target {
        case .web(_, _, let onKey):
            switch press.key {
            case .character(let c):
                guard command, "acxz".contains(c.lowercased()) else { return false }
            case .backspace where press.modifiers.isEmpty && !(isSecure ? secure.text ?? "" : field.text).isEmpty: return false
            default: break
            }
            clear()
            onKey(press)
            return true
        case .native(_, _, let onKey): return onKey(press)
        case .keys(let onKey):
            onKey(press)
            return true
        case nil: return true
        }
    }

    /// Lệnh trong menu Sửa.
    func edit(_ letter: Character) {
        switch target {
        case .native:
            switch letter {
            case "a": field.selectAll(nil)
            case "c": field.copy(nil)
            case "x": field.cut(nil)
            case "v": field.paste(nil)
            default: field.undoManager?.undo()
            }
        case .web, .keys:
            if letter == "v" {
                (isSecure ? secure as any UIResponderStandardEditActions : field).paste?(nil)
            } else {
                press(KeyPress(key: .character(letter), modifiers: .command))
            }
        case nil: break
        }
    }

    private var repeating: Timer?
    /// Phím bổ trợ đang giữ, để nhấp chuột kèm Shift hoặc ⌘.
    private(set) var modifiers: KeyModifiers = []

    fileprivate func began(_ presses: Set<UIPress>) -> Set<UIPress> {
        repeating?.invalidate()
        // Lấy đúng phím đang giữ lúc này, không cộng dồn: sót một lần nhả ⌘ thì mọi cú nhấp sau thành ⌘-nhấp
        if let key = presses.compactMap(\.key).last { modifiers = Self.modifiers(of: key) }
        // Đang ghép chữ thì phím thường là của bộ gõ, phím tắt thì không
        guard field.markedTextRange == nil || modifiers.contains(.command) || modifiers == .option && presses.contains(where: { $0.key?.keyCode == .keyboardTab })
        else { return presses }
        // Cửa sổ có thể đã đổi cỡ: phím lên, xuống phải đi đúng dòng đang thấy
        if case .native(let view, _, _) = target, !view.isSingleLine { field.frame.size.width = max(50, view.bounds.width) }
        return presses.filter { item in
            guard let press = item.key.flatMap(Self.press(for:)) else { return true }
            guard self.press(press) else { return true }
            repeating = Timer.scheduledTimer(withTimeInterval: 0.4, repeats: false) { [weak self] _ in
                MainActor.assumeIsolated { self?.repeatKey(press) }
            }
            return false
        }
    }

    private func repeatKey(_ key: KeyPress) {
        guard key.modifiers.isDisjoint(with: [.command, .option, .control]) else { return }
        repeating = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                // Hộp hỏi hoặc trang vừa hiện trên iPhone, hay vừa rút màn hình: thôi lặp dù phím còn giữ
                guard Session.phone?.canType == true else {
                    self?.repeating?.invalidate()
                    return
                }
                self?.press(key)
            }
        }
    }

    fileprivate func ended(_ presses: Set<UIPress>) {
        if presses.contains(where: { $0.key?.characters.isEmpty == true }) { modifiers = [] }
        repeating?.invalidate()
        repeating = nil
    }

    private static func modifiers(of key: UIKey) -> KeyModifiers {
        var modifiers: KeyModifiers = []
        for (flag, value) in [(UIKeyModifierFlags.shift, KeyModifiers.shift), (.control, .control), (.alternate, .option), (.command, .command)]
        where key.modifierFlags.contains(flag) { modifiers.insert(value) }
        return modifiers
    }

    static func press(for key: UIKey) -> KeyPress? {
        let modifiers = modifiers(of: key)
        let named: Key? = switch key.keyCode {
        case .keyboardReturnOrEnter, .keypadEnter: .enter
        case .keyboardTab: .tab
        case .keyboardEscape: .escape
        case .keyboardDeleteOrBackspace: .backspace
        case .keyboardDeleteForward: .delete
        case .keyboardLeftArrow: .left
        case .keyboardRightArrow: .right
        case .keyboardUpArrow: .up
        case .keyboardDownArrow: .down
        case .keyboardHome: .home
        case .keyboardEnd: .end
        default: nil
        }
        if let named { return KeyPress(key: named, modifiers: modifiers) }
        let text = modifiers.isDisjoint(with: [.command, .control, .option]) ? key.characters : key.charactersIgnoringModifiers
        guard text.count == 1, let character = text.first else { return nil }
        return KeyPress(key: .character(character), modifiers: modifiers)
    }

    private final class Field: UITextView {
        weak var owner: KeyboardInput?
        init() {
            super.init(frame: .zero, textContainer: nil)
            (autocorrectionType, autocapitalizationType, spellCheckingType) = (.no, .none, .no)
            (smartQuotesType, smartDashesType, smartInsertDeleteType) = (.no, .no, .no)
            inlinePredictionType = .no
            tintColor = .clear
            textContainerInset = .zero
            textContainer.lineFragmentPadding = 0
        }
        @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

        override func deleteBackward() {
            // Bàn phím trên màn hình không qua `pressesBegan`
            if text.isEmpty, let owner, owner.webTarget != nil { _ = owner.press(KeyPress(key: .backspace)) } else { super.deleteBackward() }
        }
        override func pressesBegan(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
            let rest = owner?.began(presses) ?? presses
            if !rest.isEmpty { super.pressesBegan(rest, with: event) }
        }
        override func pressesEnded(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
            owner?.ended(presses)
            super.pressesEnded(presses, with: event)
        }
        override func pressesCancelled(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
            owner?.ended(presses)
            super.pressesCancelled(presses, with: event)
        }
    }

    private final class SecureField: UITextField {
        weak var owner: KeyboardInput?
        override func deleteBackward() {
            if text?.isEmpty != false, let owner, owner.webTarget != nil { _ = owner.press(KeyPress(key: .backspace)) } else { super.deleteBackward() }
        }
        override func pressesBegan(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
            let rest = owner?.began(presses) ?? presses
            if !rest.isEmpty { super.pressesBegan(rest, with: event) }
        }
        override func pressesEnded(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
            owner?.ended(presses)
            super.pressesEnded(presses, with: event)
        }
        override func pressesCancelled(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
            owner?.ended(presses)
            super.pressesCancelled(presses, with: event)
        }
    }
}
