# Kế hoạch phần Màn hình ngoài và Nhập liệu

Ngày 2026-12-27. Mới là kế hoạch: chưa có dòng code nào, chưa chạy gì trên iPhone 15.

- Nhãn: **ĐÃ KIỂM CHỨNG** (kèm URL), **SUY LUẬN**, **CHƯA RÕ** (phải thử trên máy thật). "NC" là `research/display-input.md`.
- Phạm vi file: `App/ExternalDisplay/`, `App/Input/`, `DesktopCore/Sources/DesktopCore/Input/`. **[GĐ]** là điểm Giám đốc đã chốt.

## Quyết định chính

1. App giữ **một** `DesktopViewController`; mỗi lần màn hình nối chỉ tạo `UIWindow` mới rồi gắn nó vào.
2. Cử chỉ touchpad là một struct Swift thuần, không dùng gesture recognizer, để test được trên Linux.
3. Mọi phím vào một ô trên iPhone, iOS lo Telex. Gõ vào web thì chỉ gửi phần thay đổi "xóa n ký tự, chèn chuỗi", không đọc nội dung ô từ trang [GĐ]. Gửi **ngay cả khi chữ còn đang soạn**.
4. Ô mật khẩu và mã 2 bước dùng một `UITextField` bảo mật riêng [GĐ].
5. Bỏ `GCKeyboard` (bản thiết kế có nhắc): nó cho mã phím thô, không qua bộ gõ tiếng Việt. SUY LUẬN.
6. Khóa máy thì che desktop trên màn hình rời.

## 1. Vòng đời màn hình ngoài

```text
               willConnectTo
 [CHƯA NỐI] ──────────────────▶ [ĐANG CHIẾU] ◀── iPhone vào foreground ──┐
  iPhone: hướng dẫn cắm          iPhone: touchpad                        │
  tự khóa: bình thường           tự khóa: tắt ─── khóa máy ─────────▶ [BỊ CHE]
      ▲                              │   ⟲ đổi độ phân giải: dàn lại     │
      └──── sceneDidDisconnect ──────┴───────────────────────────────────┘
            (rút cáp, hoặc rời app; quay lại app thì tự nối lại)
```

| Việc | Cách làm | Căn cứ |
|---|---|---|
| Đăng ký | `PhoneViewController.viewDidLoad`: `UISceneConfiguration` có `delegateClass = ExternalSceneDelegate.self`, gọi `registerSceneAccessory(.externalNonInteractive(sceneConfiguration:))`, giữ kết quả trong property | [ĐÃ KIỂM CHỨNG](https://developer.apple.com/documentation/uikit/presenting-content-on-a-connected-display.md) |
| Giữ đăng ký | `PhoneViewController` là controller gốc, không bị thay. "Mở trên iPhone" thêm view vào trong nó, không `present` | Cùng nguồn: đóng controller thì scene bị ngắt |
| Tạo cửa sổ | `willConnectTo`: `overscanCompensation = .none`; 4K ở 1x thì chọn mode 1920×1080 nếu có; rồi mới tạo `UIWindow`, gắn desktop, `isHidden = false`. Không gọi `makeKeyAndVisible()`, để iPhone giữ bàn phím | Thứ tự đổi mode: ĐÃ KIỂM CHỨNG ở NC [A1]. Chọn 1080p: SUY LUẬN |
| Ngắt | `sceneDidDisconnect`: gửi `.cancel`, bỏ đích gõ, gỡ desktop, bỏ window. Không đụng `DesktopState`, `WKWebView`, ghi chú | FR-012 |
| Cắm lại | Như lần đầu. Scene có thể nối → ngắt → nối trong 0,1 giây, nên scene cũ chỉ gỡ desktop nếu desktop **vẫn ở window của nó** | Mã/ghi chép dự án khác, NC [M2][M3] |
| Đổi độ phân giải | `DesktopViewController.viewDidLayoutSubviews` thấy bounds đổi thì gọi `setScreenSize`. Không nghe thông báo riêng, không ghi cứng 1920×1080, bỏ qua safe area | SUY LUẬN |
| Rời app | Scene ngoài bị ngắt, màn hình về phản chiếu; trở lại thì nối lại sau khoảng 0,4 giây | [Ghi chép thử máy thật của dự án khác](https://github.com/streamyfin/streamyfin/blob/develop/.claude/learned-facts/external-display-needs-scene-accessory.md) |
| Khóa máy | Scene ngoài **không** ngắt (cùng nguồn), nên desktop có thể còn hiện khi máy đã khóa. `sceneDidEnterBackground` của scene **iPhone**: gọi "lưu ngay", xóa ô bảo mật, phủ view đen "Đã khóa" | Phủ che: đề xuất vì riêng tư |
| Cuộc gọi, Control Center | Không làm gì thêm; `touchesCancelled` thì gửi `.cancel` | CHƯA RÕ scene ngoài có ngắt không |
| Không tự khóa | `isIdleTimerDisabled = true` khi nối, `false` khi ngắt | [ĐÃ KIỂM CHỨNG](https://developer.apple.com/documentation/uikit/uiapplication/isidletimerdisabled.md) |

`UIApplicationSupportsMultipleScenes = true` [GĐ], thử lại trên máy thật. Với `false`, "UIKit never creates more than one scene": [ĐÃ KIỂM CHỨNG](https://developer.apple.com/documentation/bundleresources/information-property-list/uiapplicationscenemanifest/uiapplicationsupportsmultiplescenes.md). [Plezy](https://github.com/edde746/plezy/blob/main/ios/Runner/Info.plist), app cũng dùng màn hình ngoài trên iOS 27, đặt `true`.

## 2. Touchpad

`TouchpadView` nhận `touchesBegan/Moved/Ended/Cancelled` và chuyển cho struct `Touchpad`. Không dùng `UIPanGestureRecognizer` vì nó chỉ bắt đầu khi ngón đã đi "enough distance" ([ĐÃ KIỂM CHỨNG](https://developer.apple.com/documentation/uikit/uipangesturerecognizer.md)), nên chỉnh con trỏ từng chút sẽ khựng (SUY LUẬN). Test cũng không tạo được `UITouch` bằng API công khai (SUY LUẬN).

| Cử chỉ | Nhận ra khi | Gửi đi |
|---|---|---|
| Di | 1 ngón. Trong 0,25 giây đầu phải đi quá 6 pt (có thể vẫn là chạm); sau đó mọi dịch chuyển đều gửi | `.move` |
| Nhấp | 1 ngón, nhấc trong 0,25 giây, chưa quá 6 pt. Hai lần liền là nhấp đúp | `.down(.left)`, `.up(.left)` ngay khi nhấc |
| Kéo thả | Đặt lại 1 ngón trong 0,3 giây sau một lần nhấp, rồi di quá 6 pt | `.down(.left)`, các `.move`, `.up(.left)` khi nhấc |
| Cuộn | 2 ngón, điểm giữa đi quá 6 pt. Đang di mà thêm ngón thứ hai thì chuyển sang cuộn | `.scroll` |
| Nhấp phải | 2 ngón, cả hai nhấc trong 0,25 giây, chưa quá 6 pt | `.down(.right)`, `.up(.right)` |
| Bị hệ thống ngắt | `touchesCancelled` | `.cancel` |

- Sau cử chỉ 2 ngón, ngón còn lại bị bỏ qua tới khi nhấc hết, để con trỏ không nhảy. Ngón thứ 3 trở đi bỏ qua.
- Không cần hẹn giờ: mọi quyết định nằm ở lúc chạm, di hoặc nhấc. Các ngưỡng là số khởi điểm, chỉnh trên máy thật.
- Nhấp gửi ngay, không chờ xem có phải kéo không. Cái giá: kéo thả luôn có một cú nhấp đi trước, nên kéo bắt đầu trên một liên kết sẽ mở liên kết đó. Nếu chờ, mọi cú nhấp đều chậm thêm 0,3 giây.

**Màn hình iPhone:** touchpad ở trên; dưới là hàng nút `⌨ Esc Tab` và "Mở trên iPhone", bám `keyboardLayoutGuide` để nằm trên bàn phím. Khi gõ vào web, hàng này luôn hiện tên miền đang nhận chữ (chống trang giả).

**Trợ năng**
- Touchpad có nhãn, trait `allowsDirectInteraction` và tùy chọn `requiresActivation`: VoiceOver chỉ chuyển ngón tay vào app sau khi người dùng nhấp đúp để bật. [ĐÃ KIỂM CHỨNG](https://developer.apple.com/documentation/uikit/uiaccessibility/directtouchoptions.md)
- `accessibilityCustomActions`: Nhấp, Nhấp phải, Bắt đầu kéo / Thả, Cuộn lên, Cuộn xuống, cho người không làm được cử chỉ. [ĐÃ KIỂM CHỨNG có API](https://developer.apple.com/documentation/uikit/uiaccessibilitycustomaction.md)
- Nút cao tối thiểu 44 pt, nhãn tiếng Việt, Dynamic Type; nối hoặc ngắt thì đọc thông báo. VoiceOver đọc được màn hình ngoài không: CHƯA RÕ.

## 3. Bàn phím và tiếng Việt

iOS đã có bộ gõ Telex; app chỉ quan sát **kết quả** trong ô nhận phím gần trong suốt trên iPhone.
- Telex của Apple dùng marked text hay xóa rồi chèn lại: CHƯA RÕ. Luồng dưới đúng với cả hai: SUY LUẬN.
- Marked text là "provisionally inserted text", đã nằm trong nội dung ô: [ĐÃ KIỂM CHỨNG](https://developer.apple.com/documentation/uikit/uitextinput/markedtextrange.md).
- Bàn phím chỉ phục vụ ô nằm trong key window: [ĐÃ KIỂM CHỨNG](https://developer.apple.com/documentation/uikit/uiresponder/becomefirstresponder().md). Vì vậy ô nhận phím phải ở iPhone.

### Luồng vào trang web
1. Người dùng nhấp vào ô trong trang. Trình duyệt báo `onFocusChange(TextFocus)`, app gọi `keyboard.setTarget(.web(…))`.
2. `KeyboardInput` xóa bộ đệm, chọn ô thường hay ô bảo mật, `makeKey()` cho cửa sổ iPhone, `becomeFirstResponder()`. Bàn phím hiện.
3. Mỗi lần chữ đổi: lấy **toàn bộ** chữ trong bộ đệm (gồm chữ đang soạn), tìm phần đầu chung với bản đã gửi theo từng `Character`, gửi một `TextEdit`. Không đổi thì không gửi.
4. Trình duyệt xóa n ký tự trước dấu nháy rồi chèn chuỗi NFC. Ví dụ gõ `tieengs`: "tie" → gõ `e`: xóa 1 chèn "ê" → gõ `ng` → gõ `s`: xóa 3 chèn "ếng".
5. Phần chèn đúng bằng `"\n"` hoặc `"\t"` thì gửi phím Enter hoặc Tab rồi xóa bộ đệm. Dán nhiều dòng thì vẫn là chữ, để không gửi form nhầm.
6. Backspace khi bộ đệm trống: ghi đè `deleteBackward()` để gửi "xóa 1".
7. Dấu nháy trong trang đổi vì lý do khác (nhấp, mũi tên, Enter, Tab, đổi cửa sổ, chuyển trang): `unmarkText()` rồi xóa bộ đệm. Không mất chữ vì mọi chữ đã gửi.
8. Người dùng dời dấu nháy trong ô ẩn (giữ phím cách): đưa về cuối, vì dấu nháy của trang ứng với cuối bộ đệm.

- **Khác `research/web-cursor.md`**, vốn chờ chữ được chốt mới gửi. Nếu Telex dùng marked text, chờ sẽ làm màn hình rời không hiện gì tới khi hết chữ, và chữ chưa chốt có thể mất khi đổi ô. Đổi lại trang thấy cả bước trung gian, như khi gõ trên máy tính. Cần phần Trình duyệt đồng ý.
- Không dựa vào `shouldChangeTextIn`: vùng thay đổi từng khác nhau giữa các bản iOS (chỉ đọc được tóm tắt [diễn đàn Apple](https://developer.apple.com/forums/thread/801013)).

### Ô mật khẩu và mã 2 bước [GĐ]
- Một `UITextField` riêng, `isSecureTextEntry = true`, tắt tự sửa. `UITextField` mới che chữ, `UITextView` thì không: [ĐÃ KIỂM CHỨNG](https://developer.apple.com/documentation/uikit/uitextinputtraits/issecuretextentry.md). Cùng luồng gửi phần thay đổi.
- Xóa trắng khi rời ô, rút cáp, vào nền. Bộ đệm trống thì vẫn gõ tiếp hoặc Backspace được (bước 6).
- Giữ ô bảo mật tới khi rời ô, kể cả khi trang bấm "Hiện mật khẩu".
- Không chặn bàn phím bên thứ ba. Ở ô bảo mật, iOS tự thay bằng bàn phím hệ thống, rời ô thì trả lại: [ĐÃ KIỂM CHỨNG](https://developer.apple.com/documentation/uikit/configuring-a-custom-keyboard-interface.md). Đúng cả khi ô gần trong suốt: SUY LUẬN, thử trên máy.

### Luồng vào ghi chú và thanh địa chỉ (view của app)
- App sở hữu chữ, nên nạp cả nội dung và vùng chọn vào ô nhận phím. Mỗi lần đổi thì gán `text`, `selectedRange` sang view trên màn hình rời và gọi `onChange` để nơi sở hữu lưu. Mũi tên, chọn, dán, hoàn tác do iOS tự làm.
- Gán chữ bằng code không gọi `textViewDidChange` ([ĐÃ KIỂM CHỨNG](https://developer.apple.com/documentation/uikit/uitextviewdelegate/textviewdidchange(_:).md)): không bị vòng lặp, và cũng vì vậy phải có `onChange`.
- App tự vẽ dấu nháy tại `caretRect(for:)`. Đúng khi view không có focus hay không: CHƯA RÕ.
- `shortcut:` gán lại cả đoạn chữ mỗi phím; ghi chú rất dài mà giật thì chuyển sang chỉ sửa phần khác nhau.

### Bàn phím Bluetooth
- Cùng ô, cùng luồng. Đổi ngôn ngữ bằng Control+Space ([Apple, cho Magic Keyboard](https://support.apple.com/en-asia/guide/iphone/magic-keyboard-iph2ced3177/14.0/ios)). Telex trên phím cứng cho kết quả ra sao: CHƯA RÕ.
- `UIKeyCommand` cho Esc, Shift+Tab, và khi đích là web thì thêm mũi tên, Home, End. Đặt `wantsPriorityOverSystemBehavior = true`, nếu không ô chữ nhận trước. [ĐÃ KIỂM CHỨNG](https://developer.apple.com/documentation/uikit/uikeycommand/wantspriorityoversystembehavior.md)
- Đích là web: ghi đè `copy`, `cut`, `selectAll` để gửi `KeyPress`. ⌘V để mặc định: chữ dán đi theo luồng thường.
- Phím tắt cửa sổ: **⌥Tab** cửa sổ kế, **⌘W** đóng. Có tới được app không: CHƯA RÕ.
- Từ US3, ô nhận phím luôn là first responder để phím tắt chạy cả khi không gõ. Khi đó `inputView` là view rỗng để bàn phím ảo không bật. SUY LUẬN.

### Rủi ro lớn nhất: ai giữ focus
- Trang cần `WKWebView` là first responder thì mới phát `focus` và hiện dấu nháy; bàn phím cần ô ở cửa sổ iPhone là first responder. First responder tính theo từng window ([ĐÃ KIỂM CHỨNG](https://developer.apple.com/documentation/uikit/uiresponder/becomefirstresponder().md)), nên hai cái có thể cùng tồn tại. Với scene không tương tác: CHƯA RÕ.
- Thứ tự thử: (a) web view nhận focus rồi iPhone `makeKey()` và nhận lại; (b) web view không nhận focus, script tự phát `focus/blur` và tự vẽ dấu nháy.
- Phía iPhone chỉ `KeyboardInput` được gọi `makeKey()` và `becomeFirstResponder()`, để không giành nhau.

## 4. Chuột Bluetooth (US3)

- iPhone chỉ nhận chuột qua AssistiveTouch và nút chuột đôi khi không tới `GCMouse`: theo [mã Moonlight](https://github.com/moonlight-stream/moonlight-ios/blob/master/Limelight/Input/StreamView.m). App có màn hướng dẫn bật: Cài đặt > Trợ năng > Cảm ứng > AssistiveTouch > Thiết bị ([Apple](https://support.apple.com/en-us/111775)).
- `mouseMovedHandler` cho độ dịch chuyển thô ([ĐÃ KIỂM CHỨNG](https://developer.apple.com/documentation/gamecontroller/gcmousemoved.md)) → `.move` (đảo dấu y); nút trái, phải → `.down/.up`. Bánh xe đi qua pan của `MousePad` → `.scroll`, không nghe `scroll` của `GCMouse`. Dấu các trục: CHƯA RÕ.
- **Chống nhấp đôi:** `MousePad` xử lý `UITouch.type == .indirectPointer` thành nút chuột; `MouseMerge` bỏ đường này cho từng nút **từ khi** `GCMouse` gửi sự kiện của nút đó.
- **Khóa con trỏ:** `prefersPointerLocked` chỉ là mong muốn, "the system may not honor the request" ([ĐÃ KIỂM CHỨNG](https://developer.apple.com/documentation/uikit/uiviewcontroller/preferspointerlocked.md)). Không dựa vào nó.
- CHƯA RÕ: con trỏ AssistiveTouch chạm mép iPhone thì `GCMouse` còn gửi dịch chuyển không; nhấp chuột có bấm nhầm nút trên iPhone không (nếu có, ẩn hàng nút khi chuột đang nối).
- Vì vậy US3 **bắt đầu bằng bản thử ngắn hiện số liệu trên iPhone**. Nếu dịch chuyển dừng ở mép thì FR-014 không đạt được bằng API công khai: báo Giám đốc.

## 5. Kiểu sự kiện chung

```swift
// DesktopCore/Sources/DesktopCore/Input/InputEvent.swift (chỉ Foundation)
public enum PointerButton: Sendable { case left, right }
public enum PointerInput: Equatable, Sendable {            // Input → DesktopViewController
    case move(delta: CGPoint, dt: Double)                  // chưa gia tốc; lõi áp gia tốc
    case down(PointerButton), up(PointerButton)
    case scroll(delta: CGPoint)                            // y dương: nội dung đi lên
    case cancel                                            // bỏ thao tác dở, không tính là nhấp
}
public struct PointerEvent: Equatable, Sendable {          // DesktopViewController → nội dung cửa sổ
    public enum Phase: Sendable { case move, down, up, cancel }
    public var phase: Phase; public var button: PointerButton?; public var clickCount: Int; public var point: CGPoint
}
public struct TextEdit: Equatable, Sendable {              // KeyboardInput → trang web
    public var deleteBackward: Int; public var insert: String
    public init?(from old: String, to new: String)         // nil khi không đổi
}
public enum Key: Equatable, Sendable { case enter, tab, escape, left, right, up, down, home, end, character(Character) }
public struct KeyModifiers: OptionSet, Sendable { public let rawValue: Int; public init(rawValue: Int) }  // shift, control, option, command
public struct KeyPress: Equatable, Sendable { public var key: Key; public var modifiers: KeyModifiers }
public struct TextFocus: Equatable, Sendable { public var isSecure: Bool; public var host: String }  // isSecure: mật khẩu, mã 2 bước

// DesktopCore/Sources/DesktopCore/Input/Touchpad.swift
public struct Touchpad: Sendable {
    public mutating func began(id: Int, at point: CGPoint, time: Double) -> [PointerInput]
    public mutating func moved(_ points: [Int: CGPoint], time: Double) -> [PointerInput]
    public mutating func ended(id: Int, time: Double) -> [PointerInput]
    public mutating func cancelled() -> [PointerInput]
}
// App/Input/KeyboardInput.swift
enum KeyboardTarget {
    case web(TextFocus, onEdit: (TextEdit) -> Void, onKey: (KeyPress) -> Void)
    case native(UITextView, onChange: (String) -> Void, onReturn: (() -> Void)?)   // onReturn nil: Enter là xuống dòng
}
@MainActor final class KeyboardInput: UIView {             // chứa UITextView thường và UITextField bảo mật
    func setTarget(_ target: KeyboardTarget?)              // nil: ẩn bàn phím
    func reset()                                           // chốt chữ đang soạn, xóa bộ đệm
    var onShortcut: ((KeyPress) -> Void)?                  // US3: ⌥Tab, ⌘W
}
// App/Input/NativePointer.swift
@MainActor final class NativePointer {
    func handle(_ event: PointerEvent, in root: UIView) -> Bool   // true: trúng UIControl
    func scroll(delta: CGPoint, at point: CGPoint, in root: UIView)
}
```
Closure và hàm phía app chạy trên main actor. `KeyPress`, `TextEdit` không được ghi log. `TextFocus` đến từ trang nên không tin cậy, riêng `host` phải lấy từ khung phía Swift.

**Nhấp vào nút UIKit** (`NativePointer`, dùng chung cho thanh tiêu đề, taskbar, File, Ghi chú):
1. `down` nút trái: `root.hitTest(point, with: nil)`, đi ngược tới `UIControl` gần nhất, bỏ qua nếu `isEnabled == false`; giữ tham chiếu yếu, đặt `isHighlighted = true`.
2. `up`: dò lại. Vẫn cùng control thì `sendActions(for: .touchUpInside)`. Luôn bỏ highlight. `cancel`: chỉ bỏ highlight.
3. Cuộn: tìm `UIScrollView` gần nhất, `setContentOffset(_:animated: false)`, tự kẹp biên.

- `hitTest` bỏ qua view ẩn hoặc tắt tương tác ([ĐÃ KIỂM CHỨNG](https://developer.apple.com/documentation/uikit/uiview/hittest(_:with:).md)), nên con trỏ phải tắt tương tác. `sendActions` chỉ gọi action đăng ký cho đúng sự kiện ([ĐÃ KIỂM CHỨNG](https://developer.apple.com/documentation/uikit/uicontrol/sendactions(for:).md)). Chạy trong scene không tương tác: SUY LUẬN, test CI sẽ chốt.
- Quy ước: action gắn vào `.touchUpInside`, không dùng `UIButton(primaryAction:)`. Không dùng `UIMenu`, `UISwitch`, `UISlider`, alert hệ thống trên màn hình ngoài: chúng cần chạm thật.

## 6. Kiểm thử

- **Tự động, Linux:** `Touchpad`: từng dòng bảng mục 2, đúng và quá mỗi ngưỡng, thêm ngón khi đang di, ngón thứ 3, hủy giữa lúc kéo thì có `.cancel` và không có `.up`. `TextEdit`: không đổi → `nil`, `tie→tiê`, `tiêng→tiếng`, xóa hết, NFC bằng NFD, emoji ghép tính 1 ký tự, chuỗi sửa liên tiếp ra đúng chữ cuối.
- **Tự động, simulator, vòng đời** (màn hình giả `simctl io … screenConfig`): nối, ngắt, nối lại vẫn cùng `DesktopViewController`; scene cũ ngắt **sau** khi scene mới nối thì không gỡ mất desktop; `isIdleTimerDisabled`; che và bỏ che.
- **Tự động, simulator, bàn phím:** ba cách một bộ gõ có thể dùng (`insertText` + `deleteBackward`; `setMarkedText` nhiều lần rồi `unmarkText`; `replace(_:withText:)`) đều ra "thời tiết hà nội". Backspace khi trống, Enter, dán nhiều dòng, đổi đích khi đang soạn. Ô bảo mật trống sau khi rời ô, ngắt màn hình, vào nền.
- **Tự động, simulator, còn lại:** `NativePointer` nhấp trúng, kéo ra ngoài rồi thả, nút tắt, view bị che, cuộn quá biên, trên scene ngoài. Touchpad đủ nhãn, trait, hành động trợ năng.
- `screenConfig` trên runner GitHub: CHƯA RÕ. Không chạy được thì gắn desktop vào `UIWindow` thường, phần nối scene chuyển sang kiểm tay và báo rõ.
- **Chỉ trên máy thật, US1:** desktop riêng hiện 10/10 lần trong 3 giây; mode ở 1080p và 4K; đổi mode có làm ngắt scene không; bàn phím và focus; Telex của Apple; ô bảo mật khi đang dùng bàn phím bên thứ ba; độ trễ; cảm giác cử chỉ; khóa máy, rời app, cuộc gọi; VoiceOver.
- **Chỉ trên máy thật, US3:** mọi điều CHƯA RÕ ở mục 4; Telex từ bàn phím rời; ⌥Tab, ⌘W.

## 7. Task theo thứ tự

Test nằm cùng commit với code. S3, T1–T4 là task của phần Build và phần Lõi. Vòng 1 của giai đoạn 0 (web view trên iPhone, đăng nhập Google) không cần phần này; N02 trở đi thuộc **vòng 2** [GĐ]. `‖`: làm song song được.

| Task | File sẽ tạo hoặc sửa | Phụ thuộc | Xong khi | ‖ |
|---|---|---|---|---|
| **US1** N01 Kiểu sự kiện | `DesktopCore/…/Input/InputEvent.swift`, `DesktopCore/Tests/DesktopCoreTests/TextEditTests.swift` | Lõi T1 | Test đạt; các phần khác đồng ý chữ ký | Làm trước |
| N02 Màn hình ngoài | `App/ExternalDisplay/ExternalSceneDelegate.swift`, `App/Input/PhoneViewController.swift`, sửa `AppDelegate`, `PhoneSceneDelegate`; `AppTests/ExternalDisplayTests.swift` | Build S3, vòng 1 đạt | Test vòng đời đạt. Dùng controller màu đơn sắc nếu Lõi T3 chưa xong | ‖ N03–N05 |
| N03 Touchpad | `DesktopCore/…/Input/Touchpad.swift`, `App/Input/TouchpadView.swift`, `TouchpadTests.swift`, `TouchpadViewTests.swift` | N01 | Test cử chỉ và trợ năng đạt | ‖ |
| N04 Bàn phím | `App/Input/KeyboardInput.swift`, `AppTests/KeyboardInputTests.swift` | N01 | Ba cách gõ ra đúng chữ ở cả hai loại đích; ô bảo mật xóa đúng lúc | ‖ |
| N05 Nhấp nút UIKit | `App/Input/NativePointer.swift`, `AppTests/NativePointerTests.swift` | N01 | Test đạt trên scene ngoài của simulator | ‖ |
| **N06 Thử sớm trên iPhone 15** | Không file mới: `.ipa` từ N02 + N04 và một `WKWebView` trần | N02, N04 | Biết: desktop có hiện, bàn phím có hiện khi đang chiếu, focus theo (a) hay (b), Telex có dùng marked text | Không. **Sớm nhất có thể** |
| N07 Ghép US1 | Sửa `PhoneViewController.swift` (hàng nút, chỗ chứa "Mở trên iPhone") | N03–N06, Lõi T3, script web | Bài thử US1 chạy trọn, gồm đăng nhập Google (FR-022) | Không |
| **US2** N08 Ngắt giữa chừng | Sửa file và test của N02, N04 | Giai đoạn 0 đạt, Lõi T4 | Rút cáp khi kéo: không kẹt kéo; khi gõ: không mất chữ đã gửi. Đổi cửa sổ thì đích gõ đổi theo | ‖ với UI của Lõi |
| **US3** N09 Thử chuột trên máy | Màn số liệu tạm, xóa ở N10 | US2 đạt | Trả lời mọi điều CHƯA RÕ ở mục 4 | ‖ N11 |
| N10 Chuột | `App/Input/MouseInput.swift`, `AppTests/MouseInputTests.swift`, sửa `TouchpadView`, màn hướng dẫn | N09 đạt | Di, hai nút, cuộn đúng; không nhấp đôi | ‖ N11 |
| N11 Phím rời | Sửa `KeyboardInput.swift` và test | N08 | Bảng phím ra đúng `KeyPress`; ⌥Tab, ⌘W chạy; phím thường vẫn vào trang | ‖ N10 |
| N12 Chọn chữ, nhấp đúp | Sửa `KeyboardInput`, `NativePointer`; đếm `clickCount` (trước đó luôn là 1) | N10, N11 | Nhấp đặt dấu nháy, kéo để chọn trong view của app; nhấp đúp có `clickCount = 2` | Không |
| N13 Kiểm tay US3 | File kết quả của phần Kiểm thử | N12 | Lặp lại bài US1, US2 chỉ với chuột và bàn phím rời | Không |

## 8. Giao tiếp với phần khác

**Tôi cần**
- **Lõi/Giao diện:** một hàm `handle(_: PointerInput)` thay cho bốn hàm `pointerMoved/Down/Up/scroll` trong bản nháp; dùng `NativePointer` thay vì tự gọi `sendActions`; tự nhận đổi cỡ trong `viewDidLayoutSubviews`; `cycleActiveWindow()`, `closeWindow(id:)`; báo khi cửa sổ đang dùng đổi.
- **Trình duyệt:** `pointer(_: PointerEvent)`, `scroll(delta:at:)`, `type(_: TextEdit)`, `press(_: KeyPress)`, `onFocusChange: (TextFocus?) -> Void`. Nhấp, chữ và phím đi chung **một hàng đợi tuần tự**; chỉ `move` được gộp. Trang đổi focus hoặc gõ lỗi thì báo lại. Không dùng `postMessage` giữa các khung [GĐ].
- **Ghi chú, thanh địa chỉ:** view chữ là `UITextView`, lưu trong `onChange`.
- **Build:** `UIApplicationSupportsMultipleScenes: true`; bật màn hình giả trước test; tắt test song song.

**Tôi cung cấp:** các kiểu ở mục 5, `NativePointer`, `KeyboardInput`; `PhoneViewController` có chỗ chứa "Mở trên iPhone" (đưa view vào, nút "Xong", trả view ra; trong lúc đó touchpad và ô nhận phím nghỉ); trạng thái nối; lời gọi "lưu ngay" khi iPhone vào nền.

**Câu hỏi cho Giám đốc**
1. Đồng ý che desktop khi khóa máy? Hệ quả: khóa iPhone thì video trên màn hình rời cũng bị che.
2. Đồng ý gửi chữ ngay khi đang soạn, thay vì chờ chốt như `research/web-cursor.md`?
3. US3 kịch bản 3 đòi gõ vào ghi chú, nhưng Ghi chú thuộc US4. Đề xuất: ở US3 thử với trang web và thanh địa chỉ, thử lại với Ghi chú ở US4.

**Đã cắt:** `GCKeyboard`, khóa con trỏ, bộ gõ tự viết, quán tính cuộn, chụm để phóng, khóa kéo, nút giữa của chuột, nút ⌘ trên iPhone (chưa có việc cho nó), gạch chân chữ đang soạn. Vì không đọc chữ từ trang, nhấp vào giữa một chữ cũ trên web rồi gõ dấu thì dấu không ghép vào chữ đó.
