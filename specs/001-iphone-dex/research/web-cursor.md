# Nghiên cứu: điều khiển WKWebView bằng con trỏ ảo

Ngày: 2026-12-27. Chỉ dùng API công khai.

Nhãn: **VERIFIED** (có nguồn hoặc đã chạy thử), **INFERRED** (suy ra), **UNKNOWN** (phải thử trên iPhone 15).
- `[PW]`: đã chạy thử bằng Playwright WebKit 27.2 trên Windows 11, script chạy trong isolated world. Đây không phải WebKit của iOS, nên trên iOS vẫn phải test lại.
- `[7625]`: đọc mã nhánh `safari-7625-branch` của WebKit. Coi nhánh này là iOS 27 là INFERRED. Gốc: https://github.com/WebKit/WebKit/tree/safari-7625-branch/Source

## Quyết định

**Tóm tắt:** một script duy nhất trong content world riêng, nạp vào mọi frame. Swift gọi thẳng vào đúng frame bằng `callAsyncJavaScript(_:arguments:in:in:)`. Không dùng `postMessage`. Gõ chữ bằng `execCommand`. Nút "Mở trên iPhone" chuyển chính `WKWebView` đó sang cửa sổ iPhone.

### 1. Tọa độ và frame
1. Swift: `p = webView.convert(cursor, from: nil)`, rồi gửi tỉ lệ `u = p.x / bounds.width`, `v = p.y / bounds.height`.
2. JS ở frame chính: `x = u * visualViewport.width + visualViewport.offsetLeft`, tương tự với `y`. Cách này gồm cả `pageZoom` lẫn zoom chụm. INFERRED. Điều kiện: `contentInsetAdjustmentBehavior = .never`, không có inset.
3. `document.elementFromPoint(x, y)`, gặp `shadowRoot` thì gọi tiếp `shadowRoot.elementFromPoint`, lặp tới khi không sâu hơn.
   - Shadow root đóng: bật `WKContentWorld.Configuration.allowAccessingClosedShadowRoots` (iOS 27). VERIFIED (https://developer.apple.com/documentation/webkit/wkcontentworld/configuration.md). World thường không thấy shadow root đóng: VERIFIED `[PW]`.
4. Gặp `iframe`: trừ `getBoundingClientRect()`, `clientLeft/Top` và padding, chia cho tỉ lệ `rect.width / offsetWidth`.
   - Cùng origin (`contentDocument` đọc được): đi tiếp ngay trong cùng lần gọi JS.
   - Khác origin: trả về `webkit.createJSHandle(iframe.contentWindow)`. Swift gọi `getWindowProxyFrame` để lấy `WKFrameInfo`, rồi gọi `callAsyncJavaScript` trong frame đó. Lặp cho iframe lồng nhau.
   - Có `WKJSHandle` và `getWindowProxyFrame` trên iOS 27.0: VERIFIED (https://developer.apple.com/documentation/webkit/wkjshandle.md). Cần bật `jsHandleCreationEnabled` cho world. Ghép cả chuỗi với iframe khác origin: INFERRED, là test CI đầu tiên phải viết.
5. Nhớ frame của lần trước cho hover và kéo. Nếu lỗi frame không còn hợp lệ thì dò lại từ frame chính.

**Bảo mật**
- World tạo bằng `WKContentWorld(configuration:)`, giữ tham chiếu suốt đời app. Biến của trang và hàm DOM bị trang ghi đè không lọt vào world này: VERIFIED `[PW]`.
- Không có kênh nào trang nghe hoặc giả được: dữ liệu đi Swift → frame qua `arguments`, không nối chuỗi vào mã JS.
- Nếu cần `WKScriptMessageHandler`, chỉ đăng ký bằng `add(_:contentWorld:name:)` với world này.
- Kết quả trả về (href, tiêu đề, kiểu ô nhập) vẫn do trang kiểm soát: kiểm tra kiểu và giới hạn độ dài, không dùng để tạo mã.
- Trang vẫn thấy sự kiện DOM và chữ được gõ vào nó. Điều này không tránh được.

### 2. Nhấp, hover, nhấp phải, kéo, chọn chữ
- Di chuột: `pointermove`, `mousemove`; khi đổi phần tử thêm `pointerout/leave/over/enter` và bản `mouse*`. Gộp còn tối đa 1 lần gọi mỗi khung hình, chỉ giữ một lời gọi đang chờ.
- Nhấp: `pointerdown` → `mousedown` → tự focus → `pointerup` → `mouseup` → `click`. Dùng `bubbles`, `cancelable`, `composed`, `pointerId: 1`, `pointerType: "mouse"`, `button`, `buttons`, `detail`.
  - `click` giả vẫn mở link, đổi checkbox, `label`, `details`: VERIFIED `[PW]`.
  - `mousedown` giả **không** chuyển focus: VERIFIED `[PW]`. Script tự gọi `focus()` và đặt dấu nháy bằng `caretRangeFromPoint` (với `input` và `textarea` phải ước lượng vị trí, hoặc đặt cuối ô ở giai đoạn 0), trừ khi trang gọi `preventDefault()`.
  - `setPointerCapture` ném `NotFoundError` với id lạ, chạy được với `pointerId: 1`: VERIFIED `[PW]`; trên iOS UNKNOWN.
- `:hover` của CSS không đổi khi dùng sự kiện giả: VERIFIED `[PW]`. Menu chỉ mở bằng CSS hover sẽ không mở. Chấp nhận ở giai đoạn 0.
- `<select>`: bỏ qua sự kiện không tin cậy: VERIFIED `[7625]` `WebCore/html/HTMLSelectElement.cpp` (`menuListDefaultEventHandler`) và `[PW]`. App tự vẽ danh sách, đặt `value`, phát `input` và `change`. Ngày giờ, chọn màu, chọn file: dùng "Mở trên iPhone".
- Nhấp phải: `pointerdown/mousedown` với `button: 2` rồi `contextmenu`. Trang không `preventDefault()` thì app hiện menu riêng (mở link ở cửa sổ mới, chép link).
- Kéo: giữ phần tử lúc bấm, gửi `pointermove/mousemove` có `buttons: 1`, thả bằng `pointerup/mouseup`. Kéo thả HTML5 không tự phát `dragstart`: VERIFIED `[PW]`. Để ngoài giai đoạn 0.
- Chọn chữ: `caretRangeFromPoint` hai đầu rồi `getSelection().setBaseAndExtent`: VERIFIED `[PW]`. Nhấp đúp dùng `Selection.modify`.

**User activation**
- `evaluateJavaScript` và `callAsyncJavaScript` công khai luôn chạy với `forceUserGesture: YES`: VERIFIED `[7625]` `WebKit/UIProcess/API/Cocoa/WKWebView.mm`.
- Với app build bằng SDK mới, quyền này bị thu lại khi cử chỉ kết thúc: VERIFIED `[7625]` `WebCore/bindings/js/ScriptController.cpp` (`ForcedUserGestureScope`), `WebKit/Shared/Cocoa/DefaultWebBrowserChecks.mm`.

| Việc | Trong lúc xử lý cú nhấp | Trang gọi muộn (sau fetch, timer dài) |
|---|---|---|
| `video.play()` có tiếng | Được (INFERRED từ mã) | Có thể bị chặn nếu giữ cấu hình mặc định |
| `window.open` | Được, vì chỉ xét cử chỉ đang chạy: `LocalDOMWindow::allowPopUp` (INFERRED) | Bị chặn |
| `requestFullscreen` | Được nếu bật cấu hình: `DocumentFullscreen.cpp` (INFERRED) | Bị chặn |

**Cấu hình**

| Thiết lập | Giá trị | Vì sao |
|---|---|---|
| `mediaTypesRequiringUserActionForPlayback` | `[]` | Trang video thường gọi `play()` muộn. Đổi lại: trang có thể tự phát tiếng |
| `allowsInlineMediaPlayback` | `true` | Mặc định `false` trên iPhone, video sẽ rời khỏi cửa sổ |
| `defaultWebpagePreferences.preferredContentMode` | `.desktop` | iPhone mặc định dùng bản di động. VERIFIED `[7625]` `WebPageProxyIOS.mm` (`desktopClassBrowsingSupported`) |
| `isElementFullscreenEnabled` | `true` | WebKit tạo `UIWindow` mới trên cùng scene: VERIFIED `[7625]` `WKFullScreenWindowControllerIOS.mm`. Con trỏ phải ở `UIWindow` có `windowLevel` cao hơn |
| `javaScriptCanOpenWindowsAutomatically` | `false` (mặc định) | Chặn popup |
| `inactiveSchedulingPolicy` | mặc định `.suspend` | Cửa sổ thu nhỏ (gỡ khỏi `UIWindow`) tự tạm dừng, trừ khi đang phát media. VERIFIED (https://developer.apple.com/documentation/webkit/wkpreferences/inactiveschedulingpolicy-swift.property.md) |

`window.open` và link `target=_blank` cần `WKUIDelegate.webView(_:createWebViewWith:for:windowFeatures:)` trả về cửa sổ desktop mới.

### 3. Cuộn
- Một đường duy nhất, bằng JS: phát `WheelEvent` tại điểm con trỏ. Nếu trang không `preventDefault()` và vị trí chưa đổi, đi từ phần tử lên cha (qua cả shadow host), tìm phần tử có `overflow: auto|scroll` còn cuộn được theo hướng đó và gọi `scrollBy({behavior: "instant"})`. Không có thì cuộn `document.scrollingElement`; hết trong iframe thì chuyển lên frame cha.
- Phải so vị trí trước và sau: WebKit trên Windows tự cuộn cả khi `wheel` là giả (VERIFIED `[PW]`); trên iOS UNKNOWN. Không so thì cuộn gấp đôi.
- Nếu giai đoạn 0 đo thấy giật: khi đích là trang chính thì đổi sang `scrollView.contentOffset`, có kẹp biên. Phần tử lồng nhau vẫn dùng JS.

### 4. Gõ chữ
- iPhone có một `UITextView` ẩn làm nơi nhận phím. Bàn phím iOS xử lý Telex, tự sửa, đọc chính tả. Mỗi lần chữ đổi, so với bản trước (chuẩn NFC, theo `Character`) rồi gửi "xóa n ký tự, chèn chuỗi". Đang có `markedTextRange` thì chờ chốt. INFERRED.
- Ghi đè `deleteBackward()` để bắt Backspace khi vùng nhận đang trống. Đổi focus trên web thì xóa vùng nhận.
- Chèn: `document.execCommand("insertText", false, s)`. Xóa: `execCommand("delete")`, `execCommand("forwardDelete")`.
  - Chạy với `input`, `textarea`, `contenteditable`, ô React 18 và chữ "Tiếng Việt ệ". Sự kiện `beforeinput` và `input` sinh ra có `isTrusted = true`. VERIFIED `[PW]`.
  - Từ isolated world, `el.value = s` cộng sự kiện `input` cũng cập nhật được React, không cần mẹo native setter: VERIFIED `[PW]`. Chỉ dùng khi `execCommand` trả `false`.
- Phím đặc biệt: luôn phát `keydown` trước, trang `preventDefault()` thì dừng; sau đó tự làm hành vi mặc định vì phím giả không có hành vi mặc định (VERIFIED `[PW]`); cuối cùng phát `keyup`.

| Phím | Hành vi mặc định tự làm |
|---|---|
| Enter trong `input` | `form.requestSubmit(nút gửi)`. `execCommand` không gửi form: VERIFIED `[PW]` |
| Enter trong `textarea`, `contenteditable` | `insertParagraph`; Shift+Enter: `insertLineBreak` |
| Mũi tên, Home, End | `Selection.modify("move"/"extend", …)`, chạy cả trong `input`: VERIFIED `[PW]` |
| Tab, Shift+Tab | `focus()` phần tử kế tiếp hoặc trước đó |
| Esc | chỉ phát sự kiện, thoát toàn màn hình nếu đang có |

- Google Docs: UNKNOWN. Docs nhận phím qua iframe ẩn và tự vẽ dấu nháy (INFERRED). Thử `execCommand` trong iframe đó; không được thì dùng "Mở trên iPhone". Không đưa vào điều kiện đạt của giai đoạn 0.

**Focus và dấu nháy (rủi ro kỹ thuật chính)**
- Trên iOS, trang chỉ được coi là có focus khi `WKWebView` là first responder: VERIFIED `[7625]` `PageClientImplIOS.mm` (`isViewFocused`). Không có thì `focus()` không phát sự kiện `focus/blur`: VERIFIED `[7625]` `Document.cpp`.
- `focus()` gọi từ script được tính là người dùng tương tác nên có thể làm bàn phím của web view bật lên: VERIFIED `[7625]` `WebPage.cpp` (`ProgrammaticFocusDuringUserScriptShowsInputViews`).
- Cách làm: gọi `webView.becomeFirstResponder()` ở cửa sổ màn hình rời, rồi `makeKey()` cho cửa sổ iPhone để bàn phím phục vụ `UITextView`. Hai cửa sổ có giữ được hai first responder cùng lúc với scene không tương tác hay không: UNKNOWN.
- Dự phòng: nếu `document.hasFocus()` là `false`, script tự phát `focus`, `focusin`, `blur`, `focusout`. Tự vẽ dấu nháy và vùng chọn từ `Range.getClientRects()`.

### 5. Trang từ chối và "Mở trên iPhone"

| Loại trang | Dự đoán |
|---|---|
| Captcha, chống bot, thanh toán, 3-D Secure | Dễ từ chối `isTrusted = false`. INFERRED |
| Đăng nhập Google qua OAuth | Chặn trình duyệt nhúng (`disallowed_useragent`, nêu rõ WKWebView): VERIFIED (https://developers.google.com/identity/protocols/oauth2/native-app). **Chạm thật cũng không sửa được** |
| Passkey, Face ID | Cần giao diện hệ thống trên iPhone. UNKNOWN |
| Trò chơi, bản đồ, bảng vẽ | Phần lớn chạy; khóa chuột thì không. INFERRED |

- Chuyển cùng một `WKWebView` bằng `addSubview` sang cửa sổ iPhone, xong chuyển lại. WebKit theo dõi việc đổi `UIWindow`, scene và màn hình, không tải lại trang: VERIFIED ở mức mã `[7625]` `WKContentView.mm`, `WKApplicationStateTrackingView.mm`, `ApplicationStateTracker.mm`. Trên scene màn hình rời: UNKNOWN.
- Trước khi chuyển: thoát toàn màn hình. Trang sẽ dàn lại theo khổ iPhone. Trên desktop để ảnh `takeSnapshot` và nhãn "Đang mở trên iPhone".
- Rút cáp cũng dùng đúng thao tác này: app giữ `WKWebView`, không để scene giữ.

### 6. Bộ nhớ
- Mỗi tiến trình web có giới hạn mềm khoảng 1,5 GB, thấp hơn trên máy ít RAM: VERIFIED, lời kỹ sư WebKit năm 2024 (https://bugs.webkit.org/show_bug.cgi?id=277848). Tổng cho nhiều web view trên iPhone 15: UNKNOWN.
- Giữ giới hạn 6 của bản thiết kế làm số khởi điểm, đo rồi chỉnh.
- `webViewWebContentProcessDidTerminate`: đánh dấu cửa sổ "đã dừng", hiện nút tải lại, chỉ `reload()` khi người dùng bấm. Không tự tải lại, tránh vòng lặp bị tắt. Chữ chưa gửi trong form sẽ mất.

### 7. Kiểm thử
1. **CI, XCTest trên simulator (bắt buộc):** `WKWebView` thật gắn trong `UIWindow`, trang mẫu nằm trong bundle. Dùng `WKURLSchemeHandler` với `fixture://a` và `fixture://b` để có hai origin mà không cần máy chủ (INFERRED). Các ca: iframe khác origin lồng 2 lớp, shadow root đóng, zoom, nhấp, cuộn lồng, gõ tiếng Việt, React, trang cố giả mạo, chuyển web view giữa hai `UIWindow`.
2. **Windows, Playwright WebKit (tùy chọn, để sửa nhanh):** chạy được cùng file JS, đã thử. Bản này là WebKit có vá, không phải Safari iOS: VERIFIED (https://playwright.dev/docs/browsers). Không kiểm được `WKJSHandle`, user activation của WKWebView, bàn phím, focus. Chỉ thêm khi vòng lặp CI quá chậm.
3. **iPhone 15 (tay):** các mục UNKNOWN bên dưới.

## Lý do
- `WKJSHandle` tới `WKFrameInfo` bỏ hẳn lớp chuyển tiếp `postMessage`, vốn là chỗ trang có thể nghe hoặc giả mạo.
- `execCommand` tạo sự kiện nhập đáng tin và giữ được hoàn tác, nên một đường chạy cho gần hết các ô nhập.
- Bàn phím iOS đã lo tiếng Việt, app không viết bộ gõ.
- App chỉ nhắm iOS 27 nên không cần nhánh cho bản cũ.

## Phương án khác

| Phương án | Vì sao không chọn |
|---|---|
| Chuyển tiếp bằng `postMessage` giữa các frame | Trang nghe và giả được, phải tự làm mã bí mật và xác thực |
| Ghép `WKFrameInfo` gửi từ mỗi frame với `iframe` theo URL | Nhầm khi nhiều iframe cùng URL; Apple ghi rõ đối tượng này không định danh frame lâu dài |
| `WKWebView.hitTest(at:inCoordinateSpaceOf:contentWorld:)` | Đúng thứ cần, tự đi vào iframe khác origin, nhưng mới có ở nhánh `main`, chưa có trong tài liệu iOS 27. Khi Apple phát hành thì thay mục 1 |
| Tạo `UITouch` giả | API riêng tư |
| Gọi `insertText` trên `WKContentView` | Dựa vào view nội bộ. Chỉ xem lại nếu Google Docs là bắt buộc |
| Native setter cộng sự kiện `input` | Không đáng tin, mất hoàn tác, không dùng cho `contenteditable` |

## Chưa rõ (thử ở giai đoạn 0, theo thứ tự)
1. `WKWebView` ở scene `windowExternalDisplayNonInteractive` có làm first responder được trong khi iPhone giữ bàn phím không? Dấu nháy có hiện không?
2. Nhấp giả có đủ dùng trên Google, YouTube, Wikipedia không?
3. YouTube: phát có tiếng, tua, toàn màn hình, con trỏ còn nằm trên không?
4. Chuyển `WKWebView` giữa iPhone và màn hình rời có giữ form, vị trí cuộn, video không?
5. Độ trễ hover và cuộn qua JS ở 60 Hz, nhất là trong iframe khác origin (mỗi lớp thêm vài lượt gọi).
6. `.desktop` trên iPhone có cho bề rộng trang đúng bằng cửa sổ không, công thức tọa độ còn đúng không?
7. Bao nhiêu web view thì iPhone 15 bắt đầu tắt tiến trình?
8. Google Docs, thanh trượt `input[type=range]`, kéo thả HTML5.
