import DesktopCore
import UIKit

/// Nội dung một cửa sổ: phủ cả cửa sổ, chừa `barHeight` ở trên cho thanh công cụ và `lightsWidth` bên trái cho ba nút.
@MainActor protocol WindowContent: UIView {
    var title: String { get }
    var contentRef: String? { get }
    /// Địa chỉ mọi tab; `nil` khi chỉ có một.
    var tabRefs: [String]? { get }
    var onChange: (() -> Void)? { get set }
    var onKeyboardTarget: ((KeyboardTarget?) -> Void)? { get set }
    var cursorStyle: CursorStyle { get }
    func pointer(_ event: PointerEvent)
    func scroll(by delta: CGPoint, at point: CGPoint)
    /// Menu nhấp phải; rỗng thì không hiện.
    func menu(at point: CGPoint) -> [MenuItem]
    /// Phím tắt riêng của app, ví dụ ⌘T.
    func perform(_ shortcut: KeyPress) -> Bool
    func setActive(_ active: Bool)
    /// Đổi cỡ màn hình: đặt lại cỡ chữ theo `Desk.unit`.
    func restyle()
    func save()
    func close()
}

extension WindowContent {
    var barHeight: CGFloat { 52.u }
    var lightsWidth: CGFloat { 92.u }

    var tabRefs: [String]? { nil }
    var cursorStyle: CursorStyle { .arrow }
    func pointer(_ event: PointerEvent) { Session.desktop.native.handle(event, in: self) }
    func scroll(by delta: CGPoint, at point: CGPoint) { Session.desktop.native.scroll(by: delta, at: point, in: self) }
    func menu(at point: CGPoint) -> [MenuItem] { [] }
    func perform(_ shortcut: KeyPress) -> Bool { false }
    func setActive(_ active: Bool) {}
    func restyle() { setNeedsLayout() }
    func save() {}
    func close() {}
}

/// Một desktop sống suốt đời app; màn hình rời chỉ là chỗ gắn nó vào.
@MainActor enum Session {
    static var desktop = DesktopViewController()
    static weak var phone: PhoneViewController?
    static var isConnected = false { didSet { phone?.connectionChanged() } }
    /// Báo ở nơi người dùng đang nhìn.
    static func notify(_ text: String) { if isConnected { desktop.toast(text) } else { phone?.toast(text) } }
}
