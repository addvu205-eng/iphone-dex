# Hợp đồng giữa các phần

Chỉ Giám đốc được sửa file này. Mọi hàm phía app chạy trên main actor. Không ghi log `TextEdit`, `KeyPress`, `contentRef`.

## Kiểu chung (`DesktopCore/Sources/DesktopCore/Input/InputEvent.swift`)

```swift
public enum PointerButton: Sendable { case left, right }
public enum PointerInput: Equatable, Sendable {          // Input → desktop
    case move(delta: CGPoint, dt: Double)                // chưa gia tốc
    case down(PointerButton), up(PointerButton)
    case scroll(delta: CGPoint)                          // dương: xuống, phải
    case cancel                                          // bỏ thao tác dở, không tính là nhấp
}
public struct PointerEvent: Equatable, Sendable {        // desktop → nội dung cửa sổ
    public enum Phase: Sendable { case move, down, up, cancel }
    public var phase: Phase; public var button: PointerButton?
    public var clickCount: Int; public var modifiers: KeyModifiers
    public var point: CGPoint                            // tọa độ trong view nội dung
}
public struct TextEdit: Equatable, Sendable {
    public var deleteCount: Int                          // UTF-16, luôn rơi đúng biên Character
    public var insert: String                            // NFC
    public init?(from old: String, to new: String)       // nil khi không đổi
}
public enum Key: Equatable, Sendable { case enter, tab, escape, backspace, delete, left, right, up, down, home, end, character(Character) }
public struct KeyModifiers: OptionSet, Sendable { public let rawValue: Int; public init(rawValue: Int) } // shift, control, option, command
public struct KeyPress: Equatable, Sendable { public var key: Key; public var modifiers: KeyModifiers }
public enum TextKind: String, Sendable { case text, multiline, email, url, number, password, code }
public struct WebTextTarget: Equatable, Sendable {       // password, code → ô bảo mật
    public var kind: TextKind
    public var host: String                              // lấy từ khung phía Swift, không lấy từ trang
}
```

## Desktop (`App/DesktopUI`, vai LOI)

```swift
final class DesktopViewController: UIViewController {    // một đối tượng, sống suốt đời app
    func handle(_ input: PointerInput)                   // NHAP gọi
    func handle(shortcut: KeyPress) -> Bool              // ⌥Tab, ⌘W
    func displayDisconnected()                           // hủy kéo, giữ nguyên cửa sổ
    var onKeyboardTarget: ((KeyboardTarget?) -> Void)?   // cửa sổ đang dùng đổi chỗ nhận chữ
    var onPhoneRequest: ((UIViewController) -> Void)?    // hộp hỏi, chọn file
    var onOpenOnPhone: ((BrowserView) -> Void)?
}
protocol WindowContent: UIView {                         // BrowserView, ghi chú, file, trình xem, cài đặt
    var title: String { get }
    var onChange: (() -> Void)? { get set }
    var onKeyboardTarget: ((KeyboardTarget?) -> Void)? { get set }
    func pointer(_ event: PointerEvent)
    func scroll(by delta: CGPoint, at point: CGPoint)
}
```

`WindowContent` là protocol duy nhất: có năm loại nội dung thật và desktop phải gọi chúng như nhau. View tự viết chuyển `pointer`, `scroll` cho `NativePointer`.

## Nhập liệu (`App/Input`, vai NHAP)

```swift
enum KeyboardTarget {
    case web(WebTextTarget, onEdit: (TextEdit) -> Void, onKey: (KeyPress) -> Void)
    case native(UITextView, onChange: (String) -> Void, onReturn: (() -> Void)?)
}
final class KeyboardInput: UIView {                      // nơi duy nhất gọi makeKey() phía iPhone
    func setTarget(_ target: KeyboardTarget?)            // nil: ẩn bàn phím
    func reset()                                         // xóa ô ẩn; trang đổi con nháy thì gọi
}
final class NativePointer {
    func handle(_ event: PointerEvent, in root: UIView) -> Bool
    func scroll(delta: CGPoint, at point: CGPoint, in root: UIView)
}
```

Nút trên màn hình rời gắn action vào `.touchUpInside`. Không dùng `UIMenu`, `UISwitch`, `UISlider` hay alert hệ thống ở đó, vì chúng cần chạm thật.

## Trình duyệt (`App/Apps/Browser`, vai WEB)

`BrowserView` theo `WindowContent`, thêm:

```swift
init(url: URL?)
var isFullscreen: Bool { get }                           // true: mọi sự kiện đi thẳng vào web view
var onPhoneRequest: ((UIViewController) -> Void)?
var onOpenWindow: ((URL) -> Bool)?                       // false: đã đủ 6 trang
func moveToPhone(_ container: UIView) async
func returnToDesktop()
func displayDisconnected()
func close()
```

Nhấp, chữ và phím đi chung một hàng đợi tuần tự mỗi tab; chỉ `move` được gộp, `scroll` được cộng dồn.
Hàm trong trang (`dex.pointer`, `dex.wheel`, `dex.edit`, `dex.key`, `dex.choose`, `dex.release`) và thông điệp `dexFocus`: `areas/trinh-duyet.md` mục 2. Dữ liệu từ trang luôn là dữ liệu lạ: sai kiểu thì bỏ.
