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

## Phía app

Chữ ký thật nằm trong code, không chép lại ở đây:

| Hợp đồng | Ở đâu |
|---|---|
| Touchpad, chuột, AssistiveTouch → desktop: `send(_: PointerInput)` | `App/DesktopUI/DesktopViewController.swift` |
| Desktop → nội dung cửa sổ: `WindowContent`, năm loại nội dung | `App/DesktopUI/WindowContent.swift` |
| Desktop → view của app: `NativePointer`, `DexControl` | `App/Input/NativePointer.swift`, `App/DesktopUI/Kit.swift` |
| Bàn phím → nơi nhận chữ: `KeyboardTarget` | `App/Input/KeyboardInput.swift` |
| Hộp hỏi, chọn file trên iPhone: `PhonePrompts` | `App/Input/PhonePrompts.swift` |
| Swift ↔ trang: `dex.pointer/wheel/edit/key/choose/show/fullscreen`, tin `dexFocus`, `dexFullscreen` | `App/Apps/Browser/WebTab.swift`, `App/Apps/Browser/page.js` |

Quy tắc của đường Swift ↔ trang:

- Frame chính nhận điểm theo view (`px, py, w, h`), frame con nhận điểm CSS (`x, y`). Trúng khung nhúng thì trả `{child, x, y, scale}`; Swift gọi tiếp vào khung đó, tối đa 8 lớp, nhân dồn `scale`.
- Khung nhận `down` giữ chuột tới khi `up`.
- `edit` chỉ được xóa phần chữ app vừa gõ. Trang đã đổi ô thì trả `ok: false`, bàn phím bắt đầu lại từ đầu.
- Trang không bao giờ gửi giá trị trong ô về app. Tên miền lấy từ khung phía Swift.
- Mọi lời gọi đi qua một hàng đợi của trang: di chuột gộp lại, cuộn cộng dồn, còn lại giữ thứ tự.
