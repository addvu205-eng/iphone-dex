# Nghiên cứu: màn hình ngoài và nhập liệu gốc

Ngày: 2026-12-27. Chưa chạy gì trên iPhone 15 thật.

- **VERIFIED**: tài liệu Apple nói rõ. **VERIFIED (mã/ghi chép)**: mã nguồn hoặc nhật ký thử của dự án khác, không phải Apple.
- **INFERRED**: suy ra. **UNKNOWN**: phải thử trên máy.
- Mã nguồn tắt [A1]–[A16], [M1]–[M7] ở cuối file. Diễn đàn Apple chặn tải (403/429) nên chỉ đọc được tóm tắt tìm kiếm, không dùng làm bằng chứng chính.

## Quyết định

### 1. Màn hình ngoài
1. App UIKit thuần, vòng đời scene. Desktop vẽ bằng UIKit, không SwiftUI.
2. Trong `viewDidLoad` của view controller gốc trên iPhone:
   ```swift
   let c = UISceneConfiguration()
   c.delegateClass = ExternalSceneDelegate.self
   registration = registerSceneAccessory(.externalNonInteractive(sceneConfiguration: c))
   ```
   Giữ `registration` trong property suốt đời app. Không đụng `isEnabled` (không có nhu cầu tắt desktop).
3. `Info.plist`: tự viết `UIApplicationSceneManifest`, chỉ khai role `UIWindowSceneSessionRoleApplication`, `UIApplicationSupportsMultipleScenes = true`, và `INFOPLIST_KEY_UIApplicationSceneManifest_Generation = NO`. Không cần role màn hình ngoài vì app chỉ hỗ trợ iOS 27.
4. App giữ **một** `DesktopViewController`. Mỗi lần `willConnectTo` tạo `UIWindow(windowScene:)` mới, gắn controller đó, `isHidden = false`. `sceneDidDisconnect` thì gỡ controller, bỏ window. Không dùng `makeKeyAndVisible()`.
5. Trạng thái "đã nối" lấy từ `willConnectTo` / `sceneDidDisconnect`, không từ `isAvailable`.
6. "Mở trên iPhone" thêm view vào ngay controller gốc, không present toàn màn hình, để không ảnh hưởng đăng ký.

### 2. Độ phân giải
Trong `willConnectTo`, **trước khi tạo window**:
1. `screen.overscanCompensation = .none`.
2. Nếu `screen.bounds.height >= 2160` (4K ở 1x): chọn mode 1920×1080 trong `availableModes`, không có thì giữ nguyên. Các trường hợp khác không đổi mode.
3. Bố cục theo `view.bounds`, bỏ qua safe area, không ghi cứng 1920×1080. Ghi log bounds, scale, `currentMode`, `availableModes`.

### 3. Nhấp, kéo, cuộn, gõ
1. Con trỏ là view có `isUserInteractionEnabled = false`. Nhấp: `hitTest(point, with: nil)`, đi ngược lên `UIControl` gần nhất; nhả chuột trên cùng control thì `sendActions(for: .touchUpInside)`. Mọi nút gắn action vào đúng `.touchUpInside`.
2. Kéo và đổi cỡ: tự xử lý down/move/up, khóa mục tiêu lúc nhấn xuống, gọi thẳng `DesktopCore`. Không dùng gesture recognizer trên màn hình ngoài.
3. Cuộn view gốc: `setContentOffset(_:animated: false)`, tự kẹp biên. Trang web cuộn bằng script (phần nghiên cứu khác).
4. Không dùng `UIMenu`, context menu, `UISwitch`, `UISlider` hay alert hệ thống trên màn hình ngoài. Cần thì vẽ bằng nút.
5. **Gõ chữ: một `UITextView` ẩn trên iPhone là first responder duy nhất.** Khi ô đích được chọn, nạp chữ và vùng chọn hiện có vào đó. Mỗi `textViewDidChange` và `textViewDidChangeSelection` gửi **ảnh chụp** `(text, selectedRange, markedRange)` sang đích, không gửi từng phím. View đích chỉ hiển thị, tự vẽ dấu nháy bằng `caretRect(for:)`.
6. Ô ẩn nằm trong cây view đang hiện (gần trong suốt), tắt smart quotes/dashes và tự sửa. Ô mật khẩu bật `isSecureTextEntry`.

### 4. Chuột và bàn phím rời
1. `GCMouse` cho độ dịch chuyển (y đảo dấu) và nút. Bánh xe chỉ lấy từ pan của `MousePad` (mục 2), không nghe `scroll` của `GCMouse`: SDL ghi nó đưa cuộn dọc vào trục x. Người dùng bật AssistiveTouch một lần; app chỉ các bước và mở thẳng trang đó bằng `AccessibilitySettings.openSettings(for: .assistiveTouch)`.
2. Có đường dự phòng qua AssistiveTouch: nhấp là `UITouch.type == .indirectPointer`, di là `UIPointerInteraction`, bánh xe là pan. Xét riêng từng loại (di, từng nút): `GCMouse` đã gửi loại nào thì bỏ loại đó ở đường này (`MouseMerge`). Không chặn theo thời gian: `GCMouse` có khi chỉ gửi di chuyển, chặn thì mất cú nhấp ngay sau đó.
3. **Bỏ `GCKeyboard`.** Bàn phím rời gõ thẳng vào `UITextView` ẩn; Esc, Tab, ⌘ và mũi tên lấy từ `pressesBegan` / `UIKeyCommand` của nó.
4. Không dựa vào `prefersPointerLocked` trên iPhone.

### 5. Giữ máy thức
1. `isIdleTimerDisabled = true` khi scene ngoài nối, `false` khi ngắt.
2. Lưu bố cục và ghi chú ở `sceneDidEnterBackground` của scene **iPhone**, không chờ thông báo của `UIApplication`.
3. Không hỗ trợ dùng desktop khi đã khóa máy hoặc rời app; quay lại app thì desktop hiện lại nguyên trạng.

### 6. CI
Trên runner `xcode-27`, bật màn hình giả trước khi test:
```sh
xcrun simctl io "$UDID" screenConfig --display=external geometry 1920x1080
xcrun simctl io "$UDID" screenConfig --display=external power on      # power off = rút cáp
xcrun simctl io "$UDID" screenshot --display=external desktop.png
```
Test chạy **trong tiến trình app** (hosted XCTest): scene nối, `hitTest` + `sendActions`, ngắt rồi nối lại còn cửa sổ, ảnh chụp chữ có vùng marked. Không test bằng XCUITest chạm iPhone. Tắt test song song trên máy ảo này.

## Lý do

### Màn hình ngoài
- VERIFIED [A1][A2]: build bằng SDK iOS 27 thì scene `windowExternalDisplayNonInteractive` chỉ đến sau khi đăng ký accessory. Scene nối khi controller đang được present, `isEnabled` bật và có màn hình; dismiss controller hoặc rút màn hình thì scene ngắt.
- VERIFIED [A3]: SDK 27 bắt buộc vòng đời scene, nếu không app không khởi động.
- VERIFIED [A4]: `UIApplicationSupportsMultipleScenes = false` nghĩa là UIKit không tạo quá một scene. Chưa rõ accessory có được miễn, nên chọn `true` cho chắc.
- VERIFIED (mã/ghi chép) [M1]: manifest tự sinh của Xcode ghi đè cấu hình viết tay.
- VERIFIED (mã/ghi chép) [M2][M3]: khi cắm, scene có thể nối → ngắt → nối trong khoảng 0,1 giây; có kính ngoài thật ngắt rồi nối lại sau khoảng 1,5 giây. Vì vậy trạng thái và controller phải thuộc về app.
- VERIFIED (mã/ghi chép) [M2]: `isAvailable` đi theo scene chứ không theo cáp, nên không thêm thông tin.
- VERIFIED [A5]: muốn hiện window mà không giành key thì đặt `isHidden = false`.

### Độ phân giải
- VERIFIED [A6]: iPhone 15 xuất tối đa 4K 60 Hz qua USB-C; cáp cần USB 3.1 trở lên. iPhone 15 cần màn hình USB-C hoặc bộ chuyển HDMI.
- VERIFIED [A1]: được đổi mode cho scene loại này và phải đổi trước khi gắn window.
- Tài liệu Apple mâu thuẫn về mode mặc định: [A1] nói "phổ biến nhất", [A7] nói "cao nhất". Vì vậy phải đọc giá trị thật.
- VERIFIED [A8]: `.none` không co hình; `.scale` co cả framebuffer. Nhiều app đặt `.none` ngay khi nối [M4].
- INFERRED: 4K ở 1x làm chữ quá nhỏ và tốn GPU; 1080p là cách sửa ít mã nhất.
- VERIFIED (mã/ghi chép) [M3]: scene ngoài có safe area khác 0 trên máy ảo.

### Nhấp, kéo, cuộn, gõ
- VERIFIED [A9]: `hitTest` gọi được từ ngoài luồng sự kiện với `event = nil`, bỏ qua view tắt tương tác. `sendActions(for:)` chạy các action đã đăng ký cho đúng sự kiện đó.
- INFERRED: cả hai chỉ duyệt cây view và danh sách target nên chạy được trong scene noninteractive. Tài liệu không nêu ngoại lệ nhưng cũng không xác nhận; test CI sẽ chốt.
- INFERRED: gesture và quán tính của `UIScrollView` không chạy vì không có `UITouch`. SwiftUI không có `UIControl` cho từng nút, nên không dùng được cách này.
- VERIFIED [A10]: bàn phím ảo chỉ hiện khi window chứa ô là key window; phím cứng chỉ tới first responder của key window. Đây là lý do đặt ô nhập trên iPhone.
- VERIFIED [A11]: chữ marked là chữ tạm chờ xác nhận, vùng chọn nằm trong nó. Gửi ảnh chụp cả ô nên đúng dù Telex dùng marked text hay xóa rồi chèn lại.
- VERIFIED [A12]: `textViewDidChange` không được gọi khi app tự gán chữ, nên nạp chữ ban đầu không tạo vòng lặp.

### Chuột và bàn phím
- VERIFIED [A13]: `GCMouse`, `GCKeyboard` có từ iOS 14; `GCMouse` chỉ cho độ dịch chuyển thô.
- VERIFIED (mã/ghi chép) [M5]: Moonlight ghi rõ iPhone chỉ nhận chuột qua AssistiveTouch và nút đôi khi không tới `GCMouse`. Mã hiện tại dùng đúng cách dự phòng ở trên.
- VERIFIED (Apple, iOS 27) [A17]: chuột Bluetooth và USB trên iPhone nằm trong mục AssistiveTouch; bật AssistiveTouch, rồi ghép ở **Thiết bị**.
- VERIFIED [A18]: `UIHoverGestureRecognizer` không có tác dụng trên iPhone, nên đường dự phòng không dùng nó. Tài liệu `UIPointerInteraction` không ghi giới hạn này, Moonlight [M5] dùng nó để ẩn con trỏ trên iPhone; có gọi đều khi di trên iPhone hay không: chưa rõ.
- VERIFIED [A19]: không cần khóa Info.plist. `UIApplicationSupportsIndirectInputEvents` mặc định là `YES` từ iOS 17. Tài liệu `GCMouse` không nêu quyền hay khóa nào.
- VERIFIED [A20]: `isAssistiveTouchRunning` chỉ đúng khi bật Truy cập được hướng dẫn, nên app không dựa vào nó mà chờ sự kiện chuột thật.
- VERIFIED [A21]: `openSettings(for:)` có từ iOS 18, `.assistiveTouch` từ iOS 26.
- VERIFIED [A14]: hệ thống có thể từ chối khóa con trỏ. Tài liệu [M6] của một app điều khiển từ xa nói iPhone không có khóa con trỏ, nhưng tự ghi là chưa thử trên máy.
- INFERRED: `GCKeyboard` cho mã phím thô, không qua bộ gõ, nên không gõ được tiếng Việt.

### Khóa máy và rời app
- VERIFIED [A15]: `isIdleTimerDisabled` ngăn máy tự ngủ. INFERRED: không ngăn được nút nguồn.
- VERIFIED (mã/ghi chép) [M2][M7]: khóa máy thì scene iPhone vào nền, scene ngoài vẫn foreground-active và không có thông báo nền của `UIApplication`. Có thử trên iPhone 16 Pro Max, iOS 27.
- VERIFIED (mã/ghi chép) [M2]: rời app thì scene ngoài bị ngắt, màn hình quay về phản chiếu; trở lại app thì nối lại sau khoảng 0,4 giây.

### CI
- VERIFIED (mã/ghi chép) [M3][M6][M7]: Xcode 27 không còn menu External Displays, nhưng `simctl io screenConfig` bật được màn hình giả và scene accessory nối được trên máy ảo iOS 27.
- VERIFIED (mã/ghi chép) [M6]: khi màn hình giả đang nối, thao tác chạm của XCUITest không tới màn hình iPhone.
- Đặt `geometry` trước `power on`: đổi lúc đang bật từng làm scene ngắt hẳn [M3].

## Phương án khác

| Phương án | Vì sao không chọn |
|---|---|
| SwiftUI `.sceneAccessory { ExternalNonInteractiveAccessory { … } }` | Có thật và ngắn hơn [A16], nhưng nút SwiftUI không nhấp được bằng `sendActions` |
| Ô nhập nằm trên màn hình ngoài | Bàn phím phụ thuộc key window; không có tài liệu cho scene noninteractive |
| Gửi từng phím hoặc từng `insertText` | Sai khi Telex sửa lại chữ đã gõ |
| Tự viết bộ gõ Telex từ `GCKeyboard` | Làm lại việc iOS đã làm |
| Giữ 4K và tự phóng giao diện | Nhiều mã hơn; xét lại nếu 1080p mờ khó chịu |
| Quán tính cuộn | Bỏ ở giai đoạn 0; thêm khi thấy cuộn khó dùng |

## Chưa rõ

| Việc phải thử trên iPhone 15 | Giai đoạn |
|---|---|
| Scene nối được qua cáp hoặc bộ chuyển thật; bounds, scale, danh sách mode ở 1080p và 4K | 0 |
| Đổi sang mode 1080p có làm scene ngắt rồi nối lại không | 0 |
| Bàn phím iPhone còn hiện và gõ được khi scene ngoài đang active | 0 |
| Telex của Apple (ảo và rời) dùng marked text hay thay chữ; ảnh chụp có đúng ở cả hai không | 0 (bàn phím ảo), 2 (bàn phím rời) |
| `caretRect(for:)` đúng khi view đích không phải first responder | 2 |
| `GCMouse` có cho độ dịch chuyển liên tục khi con trỏ AssistiveTouch chạm mép iPhone; nút, dấu của trục; pan có nhận bánh xe không | 2 |
| `GCMouse` có thấy chuột khi chưa bật AssistiveTouch không; tài liệu Apple không nói | 2 |
| Nút phải mặc định có tới app không hay mở menu AssistiveTouch | 2 |
| Nhấp chuột AssistiveTouch có bấm nhầm nút trên iPhone không (đã chặn trong `MousePad`) | 2 |
| Cuộc gọi, Control Center, thông báo có ngắt scene ngoài không | 1 |
| Máy ảo trên runner GitHub báo 1920×1080 hay 720×480: hai nguồn khác nhau ([M7] so với [M3]), nên test phải đọc bounds | 0 (CI) |
| `simctl screenConfig` chạy được trên runner GitHub: chưa thấy dự án nào chứng minh | 0 (CI) |

## Nguồn

Gốc Apple: `https://developer.apple.com/documentation/` (thêm `.md` để đọc)
- [A1] uikit/presenting-content-on-a-connected-display · [A2] ios-ipados-release-notes/ios-ipados-27-release-notes · [A3] uikit/transitioning-to-the-uikit-scene-based-life-cycle
- [A4] bundleresources/information-property-list/uiapplicationscenemanifest/uiapplicationsupportsmultiplescenes · [A5] uikit/uiwindow/makekeyandvisible() · [A6] https://support.apple.com/en-us/105099
- [A7] uikit/uiscreen/currentmode · [A8] uikit/uiscreen/overscancompensation-swift.enum · [A9] uikit/uiview/hittest(_:with:), uikit/uicontrol/sendactions(for:)
- [A10] uikit/uiresponder/becomefirstresponder() · [A11] uikit/uitextinput/markedtextrange · [A12] uikit/uitextviewdelegate/textviewdidchange(_:)
- [A13] gamecontroller/gcmouse, gckeyboard, gcmouseinput · [A14] uikit/uiviewcontroller/preferspointerlocked · [A15] uikit/uiapplication/isidletimerdisabled · [A16] swiftui/externalnoninteractiveaccessory
- [A17] https://support.apple.com/vi-vn/guide/iphone/iph96b21954/27.0/ios/27.0, https://support.apple.com/en-us/111775 · [A18] uikit/uihovergesturerecognizer, uikit/uipointerinteraction
- [A19] bundleresources/information-property-list/uiapplicationsupportsindirectinputevents · [A20] uikit/uiaccessibility/isassistivetouchrunning · [A21] accessibility/accessibilitysettings/opensettings(for:), feature/assistivetouch

Dự án khác (gốc `https://github.com/`)
- [M1] https://juejin.cn/post/7686949251356164146 · [M2] streamyfin/streamyfin, `.claude/learned-facts/external-display-needs-scene-accessory.md`
- [M3] bblockwood/Lectern, `docs/spikes/A-external-display.md` (iPad, máy ảo iOS 26.5) · [M4] brandomoore/Plozz, `Sources/FeaturePlayback/ExternalVideoDisplay.swift`
- [M5] moonlight-stream/moonlight-ios, `Limelight/Input/StreamView.m` · [M6] jota92/remo-link, `docs/guide/input.md`, `testing.md`
- [M7] edde746/plezy, issue 3244 và `apple/PlezyUITests/iOS/VideoPlacementTests.swift` (nhánh kmp-rewrite)
