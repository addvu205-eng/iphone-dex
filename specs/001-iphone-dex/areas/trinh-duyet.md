# Kế hoạch phần Trình duyệt và con trỏ trong trang web
> **Bản kế hoạch ban đầu.** Code khác ở: danh sách chọn và menu nhấp phải vẽ trên desktop; toàn màn hình do `site.js` và `page.js` tự làm; `site.js` báo trang là máy có chuột, không cảm ứng (trừ trang đăng nhập Google). Giao thức hiện hành: `contracts/events.md`.

Ngày 2026-12-27. Theo `spec.md` bản mới nhất trên `main` (có FR-022, SC-007). Đây là kế hoạch: chưa có code hay test nào.
- **ĐÃ KIỂM CHỨNG**: có nguồn. **SUY LUẬN**: suy ra, chưa thử. **CHƯA RÕ**: phải thử trên iPhone 15.
- `[NC n]`: mục n của `research/web-cursor.md`, nơi có nguồn và cách kiểm. `[A…]`, `[M…]`, `[G…]`: nguồn cuối file.
- `[M…]` là mã WebKit nhánh `safari-7625-branch`. Coi nhánh này là iOS 27 là SUY LUẬN.

**Quyết định chính**
1. Một script trong content world riêng, có ở mọi frame. Swift gọi thẳng vào đúng frame, không dùng `postMessage`.
2. Mọi hộp hỏi của trang (alert, danh sách chọn, chọn file, menu nhấp phải) hiện trên **iPhone**, nơi chạm thật được.
3. Lần đăng nhập Google đầu tiên làm bằng **chạm thật** qua "Mở trên iPhone", không qua sự kiện giả. Giám đốc đã chốt cách này tính là đạt FR-022.
4. Hai phép thử có thể làm hỏng cả hướng đi được làm trước tiên: đăng nhập Google (W01) và focus khi iPhone giữ bàn phím (W02).

## 1. Luồng một cú nhấp
1. Phần giao diện gọi `BrowserView.pointer(_:at:)` với điểm trong vùng nội dung cửa sổ.
2. Trúng thanh công cụ: `hitTest` rồi `sendActions(for: .touchUpInside)`. Trúng trang: đổi sang tọa độ của `webView`, tính tỉ lệ `u = x / bounds.width`, `v = y / bounds.height`.
3. Script ở frame chính: `cx = u * visualViewport.width + offsetLeft`, `cy` tương tự. Đúng cho cả `pageZoom` lẫn zoom chụm khi web view không có inset. SUY LUẬN [NC 1].
4. `elementFromPoint(cx, cy)`, gặp shadow root thì đi tiếp vào trong, kể cả shadow đóng nhờ `allowAccessingClosedShadowRoots`. ĐÃ KIỂM CHỨNG là có API [A1].
   - Không đi vào shadow nội bộ của `input`, `textarea`, `select`: đích phải là chính ô đó.
   - Có đi vào shadow nội bộ của `video`, `audio`. World loại này nhận được mọi shadow root không mở: ĐÃ KIỂM CHỨNG ở mã [M1]. Nút của trình phát nghe `click` thường: ĐÃ KIỂM CHỨNG ở mã [M2]. Nhấp được thật hay không: CHƯA RÕ.
5. Gặp `iframe`: trừ vị trí, viền, padding và chia tỉ lệ co giãn.
   - Cùng nguồn: đi tiếp trong cùng lần gọi.
   - Khác nguồn: script trả `webkit.createJSHandle(iframe.contentWindow)`. Swift lấy `WKFrameInfo` bằng `windowProxyFrame` rồi gọi script trong frame đó. API có trên iOS 27: ĐÃ KIỂM CHỨNG [A2]. Cả chuỗi: SUY LUẬN, là test CI đầu tiên. Lồng tối đa 8 lớp.
6. Script phát sự kiện tại phần tử tìm được (mục 3) và trả `Reply` cho Swift.

- **Hàng đợi:** mỗi tab chỉ có một lời gọi đang chạy. `move` chỉ giữ cái mới nhất, `wheel` cộng dồn, `down/up/edit/key` giữ đúng thứ tự. Con trỏ do phần giao diện vẽ nên trang chậm không làm con trỏ đứng. Trang bị tắt hoặc tải lại thì xóa hàng đợi.
- **Kéo:** lúc `down` nhớ frame, tọa độ và tỉ lệ. Các `move/up` sau đó gửi thẳng vào frame ấy, kể cả khi con trỏ đã ra ngoài iframe.
- **Frame hết hiệu lực** (`javaScriptInvalidFrameTarget`, ĐÃ KIỂM CHỨNG [A3]): `move`, `wheel` dò lại từ frame chính một lần; `down`, `edit`, `key` thì bỏ, không gửi nhầm sang trang khác.

## 2. Script trong trang
Một file `page.js`, nạp bằng `WKUserScript(source:injectionTime: .atDocumentStart, forMainFrameOnly: false, in: world)`. World tạo một lần bằng `WKContentWorld(configuration:)` với `jsHandleCreationEnabled` và `allowAccessingClosedShadowRoots`. Mọi lời gọi có dạng cố định `return dex.<hàm>(e)`, dữ liệu đi qua `arguments`.

| Hàm | Vào | Ra |
|---|---|---|
| `dex.pointer(e)` | `type: "move"/"down"/"up"/"cancel"`, `u,v` (frame chính) hoặc `x,y` (frame con), `button: 0/2`, `clicks: Int`, `mods: Int` | `Reply` |
| `dex.wheel(e)` | tọa độ như trên, `dx, dy: Double` (dương là xuống, phải) | `Reply` có `moved: Bool` |
| `dex.edit(e)` | `doc: String`, `deleteCount: Int` (đơn vị UTF-16), `insert: String` | `ok: Bool` |
| `dex.key(e)` | `doc`, `key: String`, `code: String`, `mods: Int` | `ok: Bool` |
| `dex.choose(e)` | `doc`, `id: Int`, `index: Int` | `ok: Bool` |
| `dex.release()` | không | không. Hủy kéo và hover khi ẩn tab hoặc chuyển sang iPhone |

| Trường của `Reply` | Kiểu | Swift kiểm tra |
|---|---|---|
| `child`, `x`, `y`, `scale` | `WKJSHandle`, 3 × `Double` | Số hữu hạn, `scale > 0`; `windowProxyFrame` khác `nil` |
| `select` | `doc`, `id: Int`, `items: [String]`, `disabled: [Int]`, `index: Int` | Tối đa 1000 mục, mỗi mục cắt còn 200 ký tự, chỉ số trong khoảng |
| `menu` | `href: String?`, `text: String?` | `href` tối đa 4096 ký tự và chỉ `http/https`; `text` tối đa 100.000 ký tự |
| `needsTouch` | `Bool` | Ô ngày giờ, màu: hiện gợi ý "Mở trên iPhone" |

**Một thông điệp duy nhất từ trang về app:** `dexFocus`, thân `{doc: String, kind: String}`, gửi khi ô đang focus thay đổi.
- `kind`: `none, text, multiline, email, url, number, password, code`. Ô đã từng là `password` thì giữ `password`, dù trang đổi `type` thành `text`. `autocomplete="one-time-code"` là `code`.
- Swift nhận khi: `message.world` là world của app, `message.webView` là tab đang chọn, `kind` nằm trong danh sách, `doc` tối đa 64 ký tự. Sai thì bỏ. Tên miền lấy từ `message.frameInfo.securityOrigin`, không lấy từ thân. Không bao giờ gửi giá trị trong ô về app.

**Vì sao trang không giả mạo hay đọc trộm được**
- Handler đăng ký bằng `add(_:contentWorld:name:)` nên chỉ có trong world của app: ĐÃ KIỂM CHỨNG [A4]. Biến của trang không lọt vào world này: ĐÃ KIỂM CHỨNG [NC 1].
- `doc` là số ngẫu nhiên của mỗi tài liệu. Trang đã chuyển hướng thì `edit/key` mang `doc` cũ bị từ chối, nên chữ không rơi vào trang mới.
- Chữ và tọa độ của iframe khác nguồn không đi qua trang cha.
- Giới hạn chấp nhận: trang thấy chuột và phím trong chính nó, như mọi trình duyệt.
- **Cử chỉ người dùng:** WebKit coi *mọi* lời gọi script của app là thao tác người dùng, kể cả rê chuột: ĐÃ KIỂM CHỨNG [NC 2]. Vì vậy app chỉ cho mở cửa sổ và vào toàn màn hình trong 1 giây sau `up` hoặc Enter, mỗi lần một cửa sổ. Ngoài khoảng đó thì từ chối popup và đóng toàn màn hình.

## 3. Chuột
| Thao tác | Cách làm |
|---|---|
| Nhấp | `pointerdown`, `mousedown`, focus, `pointerup`, `mouseup`, `click` (nhấp đúp thêm `dblclick`). `mousedown` giả không chuyển focus nên script tự `focus()` và đặt dấu nháy, trừ khi trang chặn: ĐÃ KIỂM CHỨNG [NC 2] |
| Hover | `pointermove/mousemove` và bộ `over/out/enter/leave`. CSS `:hover` không đổi: ĐÃ KIỂM CHỨNG [NC 2]. Menu chỉ dùng CSS phải nhấp hoặc "Mở trên iPhone" |
| Nhấp phải | `button: 2` rồi `contextmenu`. Trang không chặn thì iPhone hiện: Mở cửa sổ mới, Chép liên kết, Chép chữ. Ở US1 chưa có mục cửa sổ mới |
| Kéo | `move` với `buttons: 1` trong frame đã khóa. Ô `range` không phản ứng thì script đặt giá trị theo tỉ lệ rồi phát `input/change` (CHƯA RÕ có cần không). Kéo thả HTML5 không hỗ trợ |
| Chọn chữ | Bấm vào chữ mà trang không chặn: `caretRangeFromPoint` hai đầu, `setBaseAndExtent`: ĐÃ KIỂM CHỨNG [NC 2]. Nhấp đúp chọn từ |
| `<select>` | Bỏ qua sự kiện giả: ĐÃ KIỂM CHỨNG [NC 2]. iPhone hiện danh sách, `choose` đặt giá trị rồi phát `input/change` |
| Cuộn | Phát `WheelEvent`. Không bị chặn và vị trí chưa đổi thì cuộn phần tử gần nhất còn cuộn được, đi dần lên cha, tôn trọng `overflow: hidden` và `overscroll-behavior`. iframe hết đà trả `moved: false`, Swift gọi `wheel` ở frame cha. Phải so vị trí trước/sau để không cuộn đôi [NC 3]. W09 thấy trang chính giật thì đổi riêng trường hợp đó sang `scrollView.contentOffset` |

## 4. Gõ chữ
**Theo Giám đốc chốt:** iPhone chỉ gửi phần thay đổi (`deleteCount`, `insert`), không đọc nội dung ô của trang về app. Ô ẩn bắt đầu rỗng.
- Phần Nhập liệu tính phần thay đổi: lấy phần đầu chung theo `Character` giữa bản cũ và mới, xóa phần còn lại của bản cũ, chèn phần còn lại của bản mới. Sửa giữa chừng vẫn đúng vì xóa tới cuối rồi gõ lại. Chữ ở dạng NFC, `deleteCount` đếm theo UTF-16 để Swift và JS hiểu như nhau.
- Không cần biết Telex dùng chữ tạm hay thay chữ: cả hai đều thành một lần đổi. SUY LUẬN.
- **Chống xóa nhầm:** script nhớ chuỗi do chính nó đã chèn từ lúc focus. `deleteCount = 0` thì luôn chèn. Lớn hơn 0 thì chỉ xóa khi không vượt chuỗi đó và chữ trước dấu nháy khớp với đuôi của nó: chọn lùi rồi `execCommand("insertText")`. Không khớp (trang tự sửa ô) thì không đổi gì, trả `ok: false`; app xóa ô ẩn và báo "Trang đã đổi ô này, hãy gõ lại từ cuối".
- `execCommand` chạy với `input`, `textarea`, `contenteditable`, React và chữ "ệ": ĐÃ KIỂM CHỨNG trên Playwright WebKit [NC 4], iOS phải test lại. Trả `false` mới dùng `value` cộng sự kiện `input`.
- `password` và `code` dùng `UITextField` bảo mật riêng của phần Nhập liệu, các ô khác dùng `UITextView` ẩn. Không chặn bàn phím bên thứ ba toàn app: hệ thống tự thay bằng bàn phím hệ thống ở ô bảo mật, ĐÃ KIỂM CHỨNG [A13] (tài liệu cũ, thử lại trên iOS 27).
- Dán: người dùng dán vào ô ẩn trên iPhone, đi cùng đường này. Chép: `key` ⌘C gọi `execCommand("copy")`, ô mật khẩu thì không.
- Ô ẩn và chuỗi đã nhớ trong script được xóa khi nhấp chỗ khác, đổi ô, đổi trang, Enter, mũi tên, đổi tab, rút cáp, app vào nền.

Mỗi phím phát `keydown` trước, có `key`, `code`, `keyCode` (WebKit nhận `keyCode` trong constructor: ĐÃ KIỂM CHỨNG [M3]). Trang chặn thì dừng. Cuối cùng phát `keyup`. Chữ gõ qua `edit` báo `keyCode 229` như bàn phím ảo.

| Phím | Việc script tự làm |
|---|---|
| Enter | `input`: `requestSubmit` theo quy tắc HTML, đúng một lần. `textarea`, `contenteditable`: xuống dòng. Liên kết, nút: `click()` |
| Backspace, Delete | `execCommand("delete")`, `("forwardDelete")`. Phần Nhập liệu gửi Backspace khi ô ẩn rỗng |
| Mũi tên, Home, End | `Selection.modify`, có Shift thì mở rộng. Không có ô nhập thì cuộn |
| Tab, Shift+Tab | Focus phần tử kế theo `tabindex` trong tài liệu, bỏ phần tử ẩn |
| Esc | Đang toàn màn hình thì app thoát trước, không gửi vào trang. Ngược lại chỉ phát sự kiện |

**Rủi ro lớn nhất về kỹ thuật:** trang chỉ có focus thật khi `WKWebView` là first responder: ĐÃ KIỂM CHỨNG [NC 4]. Làm được điều đó ở màn hình rời trong khi iPhone giữ bàn phím hay không: CHƯA RÕ. W02 thử lần lượt:
1. `webView.becomeFirstResponder()` ở màn hình rời, rồi `makeKey()` cửa sổ iPhone và focus ô ẩn.
2. Không được: web view không làm first responder. Script tự phát `focus/focusin/blur/focusout` khi `document.hasFocus()` là `false`; app vẽ dấu nháy từ `getClientRects()` (thêm trường `caret` vào `Reply`).
3. Vẫn không gõ được: báo Giám đốc. Gõ bằng "Mở trên iPhone" không đủ cho FR-005.

## 5. Video, cửa sổ, hộp hỏi, tải, quyền, lỗi
| Tình huống | Cách xử lý |
|---|---|
| Video có tiếng | `allowsInlineMediaPlayback = true`, `mediaTypesRequiringUserActionForPlayback = []`. Trang có thể tự phát tiếng. Có tiếng thật trên máy: CHƯA RÕ |
| Toàn màn hình | `isElementFullscreenEnabled = true`. WebKit rút web view khỏi cửa sổ của app: ĐÃ KIỂM CHỨNG [A5], đặt vào `UIWindow` mới cùng scene và gọi `makeKeyAndVisible`: ĐÃ KIỂM CHỨNG ở mã [M4]. Vì vậy: con trỏ ở `UIWindow` mức cao hơn; mọi sự kiện đi thẳng vào web view; phần Nhập liệu lấy lại key cho iPhone. Luôn hiện "tên miền, Esc để thoát". Thoát bằng `closeAllMediaPresentations` |
| `window.open` | Trả `WKWebView` mới tạo **từ đúng configuration được đưa**, nên trang giữ `window.opener`. Bắt buộc dùng configuration này: ĐÃ KIỂM CHỨNG [A6]. US1 xếp popup thành tab phía trên trong cùng cửa sổ. `webViewDidClose` thì bỏ tab, trở về trang cũ |
| `target=_blank` | US1: mở trong cùng tab. US2: cửa sổ mới bằng `load`. Đủ 6 trang thì báo, không mở, không đóng trang nào |
| Nhảy sang app khác (YouTube, Gmail đã cài) | **Mới phát hiện.** Nhấp bằng script tính là cử chỉ, nên WebKit thử mở app khi sang tên miền khác: ĐÃ KIỂM CHỨNG ở mã [M5]. Rời app thì desktop biến mất. Xử lý: frame chính, `GET`, khác host, không phải tiến/lùi hay popup thì hủy rồi `webView.load(request)`, vì `load` không thử mở app [M5]. Không lặp lại với chính lần tải đó và chuyển hướng của nó. Đổi lại: có thể mất referrer, cookie `SameSite=Strict` có thể được gửi như khi gõ địa chỉ. SUY LUẬN |
| alert, confirm, prompt | iPhone hiện "Trang *tên miền* nói", desktop làm mờ trang và ghi "Trả lời trên iPhone". Từ hộp thứ hai của cùng trang có nút "Chặn trang này" |
| Chọn file | Cài `runOpenPanelWith` (iOS 18.4+: ĐÃ KIỂM CHỨNG [A7]), mở `UIDocumentPickerViewController(asCopy: true)` trên iPhone. Hủy thì trả `nil` |
| Tải file | US1: báo "Chưa hỗ trợ tải file". US4: `WKDownload` cho link tải, kiểu không hiện được, đính kèm và PDF; lưu theo luật tên file M6 của phần Kiểm thử; file dở bị xóa; mở bằng phần Xem file |
| Camera, micro, vị trí, cảm biến | Cài cả ba hàm hỏi quyền, luôn trả `.deny` và báo trên iPhone. Không cài thì mặc định là hỏi: ĐÃ KIỂM CHỨNG với camera, micro [A8] |
| Scheme lạ | Chỉ `http`, `https`, `about:blank`; `blob:`, `data:` chỉ trong frame con hoặc để tải. Còn lại hủy và báo. Không gọi `UIApplication.open` |
| Trang `http` | iOS mặc định chặn; muốn mở phải thêm khóa [A9]: ĐÃ KIỂM CHỨNG. Theo phần Kiểm thử: **không nới**, báo "Trang này chỉ có http, không an toàn" |
| Lỗi mạng, chứng chỉ | Lớp báo lỗi của app trong cửa sổ, có "Thử lại", giữ địa chỉ. Bỏ qua lỗi do hủy. Không có nút bỏ qua chứng chỉ sai |
| Tiến trình web bị tắt | Báo "Trang đã dừng" và nút tải lại; không tự tải lại. Chữ chưa gửi trong form sẽ mất |

Mọi `completionHandler` phải được gọi đúng một lần, kể cả khi đóng tab hay rút cáp lúc đang hỏi. Khi đó trả lời như bấm Hủy.

### Đăng nhập Google (FR-022, SC-007)
- Chính sách OAuth của Google cấm trình duyệt nhúng do nhà phát triển điều khiển, gồm loại cho phép chèn script: ĐÃ KIỂM CHỨNG [G1]. Google nêu tên `WKWebView`: ĐÃ KIỂM CHỨNG [G2]. Trang trợ giúp nói Google *có thể* chặn trình duyệt nằm trong app khác hoặc bị điều khiển tự động: ĐÃ KIỂM CHỨNG [G3].
- Áp dụng ra sao với đăng nhập trực tiếp ở `accounts.google.com` trong app này: **CHƯA RÕ**. Kết luận "không sửa được" trong `web-cursor.md` là quá chắc.

**Thứ tự thử, mỗi bước tối đa 2 lần, dùng tài khoản phụ, Google cảnh báo thì ngừng ngay**
| Bước | Cấu hình và cách nhập | Đi tiếp khi |
|---|---|---|
| 1 | `WKWebsiteDataStore.default()`, `.desktop`, chuỗi nhận dạng mặc định; đăng nhập trên iPhone bằng chạm và bàn phím thật | Vào được Gmail thì sang bước 3 |
| 2 | Như bước 1, trang desktop thường đặt `customUserAgent` duy nhất trong `WebTab.swift` kèm `Safari/605.1.15 IphoneDeX/1.0` (ngoại lệ duy nhất, không đặt `applicationNameForUserAgent` để khung chính `accounts.google.com` luôn giữ đúng UA mặc định thật với `customUserAgent = nil`): báo tương thích Safari và **có tên app thật**, không giả danh trình duyệt khác | Vào được Gmail thì sang bước 3. Bị chặn: **dừng, hỏi người dùng** |
| 3 | Chuyển trang về desktop, mở Gmail và YouTube bằng con trỏ. Tắt hẳn app, mở lại. Sau 24 giờ. Sau khi cài đè | Đạt FR-022, SC-007 |
| 4 | Đăng xuất, đăng nhập lại chỉ bằng con trỏ và ô ẩn trên desktop | Ghi kết quả. Trượt thì vẫn dùng đường iPhone |
| 5 | Nút "Đăng nhập bằng Google" ở một trang khác (popup OAuth) | Ghi kết quả riêng. Đây là luồng bị cấm rõ nhất, FR-022 không đòi |
- **Giữ đăng nhập:** mọi tab dùng chung `WKWebsiteDataStore.default()`, kho lưu trên đĩa: ĐÃ KIỂM CHỨNG [A10]. Không đọc cookie, không có chế độ riêng tư. Còn sau khi ký lại: CHƯA RÕ, cần giữ nguyên bundle ID và cài đè. Cơ chế chống theo dõi có xóa dữ liệu khi lâu không có chạm thật hay không: CHƯA RÕ.
- **Popup OAuth:** giữ `window.opener` nên không hủy-rồi-`load` trong popup, vì `load` sang site khác tạo nhóm trang mới: ĐÃ KIỂM CHỨNG ở mã [M6]. Popup có thanh địa chỉ thật và nút đóng.
- **Mật khẩu:** nên nhập bằng "Mở trên iPhone"; khi đó mật khẩu đi thẳng vào web view, app không chạm tới. Khi gặp ô `password`, iPhone hiện sẵn nút này. Nếu gõ trên desktop thì dùng `UITextField` bảo mật riêng, xóa ngay khi rời ô, rút cáp hay vào nền. Trình duyệt chuyển thẳng phần thay đổi vào trang, không giữ, không ghi log; chuỗi script nhớ nằm trong world riêng và bị xóa cùng lúc.
- **Xác minh 2 bước:** mã từ app xác thực, SMS hoặc mã dự phòng nhập ở ô `code`. Thông báo xác nhận của Google trên cùng iPhone làm rời app; trang vẫn nằm trong bộ nhớ, trở lại có đi tiếp không: CHƯA RÕ. Passkey cần quyền Apple chỉ cấp cho tổ chức: ĐÃ KIỂM CHỨNG [A11], nên chọn "Thử cách khác" và dùng mật khẩu.
- `SFSafariViewController` không cho app thấy dữ liệu của nó: ĐÃ KIỂM CHỨNG [A12]. Đăng nhập ở đó **không** làm desktop đăng nhập theo, nên không đạt FR-022.

## 6. Mở trên iPhone
1. Gửi `dex.release()`, thoát toàn màn hình, xóa ô ẩn.
2. `takeSnapshot` để lại trên desktop kèm chữ "Đang mở trên iPhone".
3. Chuyển **chính** `WKWebView` đó bằng `addSubview` vào vùng do phần Màn hình cung cấp trên iPhone, có tên miền, "Đóng bàn phím" và "Trả về desktop". Chạm, bàn phím và VoiceOver là của hệ thống.
4. Trả về: `endEditing(true)`, đặt lại mức zoom nhỏ nhất, gắn lại vào `BrowserView`.
5. Đổi cửa sổ không tải lại trang: ĐÃ KIỂM CHỨNG ở mức mã [NC 5]. Giữ được form, vị trí cuộn, video khi qua lại màn hình rời: CHƯA RÕ. Mỗi lúc chỉ một tab ở trên iPhone. Rút cáp: tab trên iPhone ở nguyên đó, các tab khác được app giữ. Chưa cắm màn hình vẫn mở được, để đăng nhập trước.

## 7. Lớp trình duyệt
```swift
// App/Apps/Browser/ — US1
@MainActor final class BrowserView: UIView {            // nội dung một cửa sổ web
    init(url: URL?)
    private(set) var tabs: [WebTab]                     // US1: trang chính và popup; US4: nhiều tab
    var isFullscreen: Bool { get }
    var onChange: (() -> Void)?                         // tiêu đề, địa chỉ, toàn màn hình
    var onTextTarget: ((TextTarget?) -> Void)?          // nil: ẩn bàn phím
    var onPhoneRequest: ((UIViewController) -> Void)?   // hộp hỏi, chọn file
    var onOpenWindow: ((URL) -> Bool)?                  // US2; false: đã đủ 6
    func pointer(_ event: PointerEvent, at point: CGPoint)
    func scroll(by delta: CGVector, at point: CGPoint)
    func edit(deleteCount: Int, insert: String)         // vào trang
    func addressChanged(_ text: String)                 // vào thanh địa chỉ (ô của app)
    func key(_ key: KeyPress)
    func moveToPhone(_ container: UIView) async
    func returnToDesktop(); func displayDisconnected(); func close()
    func addTab(_ url: URL?) -> Bool; func selectTab(_ i: Int); func closeTab(_ i: Int)   // US4
}
struct TextTarget: Equatable { let kind: TextKind; let host: String; let initialText: String }  // initialText: chỉ thanh địa chỉ
enum TextKind: String { case text, multiline, email, url, number, password, code }
@MainActor final class WebTab: NSObject, WKNavigationDelegate, WKUIDelegate, WKScriptMessageHandler {
    init(configuration: WKWebViewConfiguration? = nil)  // khác nil: popup do WebKit đưa
}
enum PageScript {
    static func makeConfiguration() -> WKWebViewConfiguration
    static func call(_ function: String, _ e: [String: Any], in frame: WKFrameInfo?, of webView: WKWebView) async throws -> Any?
}
func destination(for input: String) -> URL?
```
- **Thanh công cụ:** lùi, tiến, tải lại hoặc dừng, địa chỉ. "Mở trên iPhone" nằm ở thanh tiêu đề của phần giao diện. Mọi nút có nhãn trợ năng, vùng nhấp tối thiểu 40 pt.
- **`destination`:** cắt khoảng trắng; rỗng trả `nil`. Có `http://`, `https://` và host hợp lệ thì mở. Không có khoảng trắng và phần đầu là tên miền có dấu chấm, IPv4 hoặc `localhost`, kèm cổng/đường dẫn: thêm `https://`. Còn lại, gồm `javascript:`, `file:`, `data:`: tìm trên Google, mã hóa cả `+` và `&`.
- **Địa chỉ hiện ra** luôn lấy từ `webView.url`, tên miền không bị cắt đuôi.
- **Giới hạn 6 trang sống trên toàn app, tính cả tab và popup.** Đến giới hạn thì báo, không tự đóng, không cho tab "ngủ" vì sẽ mất chữ trong form. Tab ẩn và cửa sổ thu nhỏ được gỡ khỏi `UIWindow` để WebKit tạm dừng [NC 2]. 6 có hợp với iPhone 15 không: CHƯA RÕ, đo ở W13.
- **US4:** nút "Xóa dữ liệu web", hỏi lại vì sẽ đăng xuất Google.

## 8. Test
Chạy trên simulator, `WKWebView` thật trong `UIWindow`, hai nguồn `fixture://a`, `fixture://b`. Dùng trang mẫu của phần Kiểm thử (K03), thêm những trang thiếu. Test gọi `BrowserView.pointer/edit/key`, không gọi tắt vào script.

| Trang mẫu | Ca phải đạt |
|---|---|
| `nhap` | Đủ chuỗi sự kiện, đúng một lần; link có thẻ con; phần tử bị che, `disabled`; đúng khi zoom 150%, đã cuộn, cửa sổ hẹp 320 pt; nhấp phải không sinh `click`; kéo đủ `down/move/up` |
| `khung` | iframe khác nguồn lồng 2 lớp, có viền, có `transform: scale`; kéo ra ngoài iframe vẫn nhận `up`; trang cha không thấy chữ, tọa độ; iframe `sandbox` không gây lỗi |
| `bong` | Shadow mở, lồng, đóng; đích của `input` là chính nó |
| `go` | "thời tiết hà nội" qua chuỗi Telex giả; sửa giữa chừng; thay vùng chọn; `readonly`; React; trang tự sửa ô thì không mất chữ cũ; `deleteCount` lớn hơn chữ đã gõ bị từ chối; emoji; trang chặn `beforeinput`; `');alert(1)//` ra nguyên văn; Enter gửi form một lần; Backspace, mũi tên, Tab |
| `cuon` | Vùng lồng nhau, ngang, `overflow: hidden`, `overscroll-behavior`, trang chặn `wheel`; không cuộn đôi |
| `hop-chon` | `select` đổi giá trị và phát `change`; alert, confirm, prompt, chọn file đều đi qua `onPhoneRequest`; đóng tab khi đang hỏi không sập |
| `video` | Nút tự vẽ và nút của trình phát làm `currentTime` tăng; vào, thoát toàn màn hình; web view trở lại đúng chỗ |
| `popup` (mới) | `window.opener.postMessage` về trang mẹ; `window.close()` bỏ tab; hai trang chung cookie; popup khi rê chuột bị chặn; nhấp gọi 5 lần chỉ mở một |
| `doc-hai` | `webkit.messageHandlers.dexFocus` không có trong world của trang; `dexFocus` sai kiểu bị bỏ; đổi trang giữa lúc gõ thì chữ bị bỏ; camera, vị trí bị từ chối; bảng scheme |
| Không cần trang | `destination`: `vnexpress.net`, `thời tiết hà nội`, `localhost:80`, `javascript:alert(1)`, `c++ & c#`, rỗng. Cấu hình: kho lưu lâu dài, chuỗi nhận dạng không có "Chrome". Sang host khác thì đi qua `load`, không lặp vô hạn. Chuyển web view qua lại hai `UIWindow` còn chữ trong form |

**Ma trận thử tay** (cùng 10 trang và cách ghi với phần Kiểm thử). Trang nào cũng thử nhấp, cuộn, gõ, mỗi việc 3 lần; thêm điểm riêng, Gmail và đăng nhập Google (mục 5):
| Trang | Điểm riêng | Trang | Điểm riêng |
|---|---|---|---|
| google.com | Gợi ý, Enter; kết quả YouTube không nhảy sang app | shopee.vn | Chống bot; cuộn tải thêm |
| vi.wikipedia.org | Hộp xem trước khi rê | thegioididong.com | Bộ lọc, danh sách chọn |
| youtube.com | Tiếng, tua, toàn màn hình rồi thoát, con trỏ vẫn hiện | facebook.com | Không đăng nhập; gõ vào ô email |
| vnexpress.net | Quảng cáo trong iframe; menu khi rê | github.com | Ô tìm kiếm mở bằng nhấp, focus đổi muộn |
| tuoitre.vn | Video trong bài, popup quảng cáo | google.com/maps | Kéo bản đồ; cuộn để phóng |

## 9. Task
File code nằm trong `App/Apps/Browser/`, test trong `AppTests/`. Giai đoạn 0 có hai vòng: vòng 1 chỉ có W01, vòng 2 là W02 đến W09. Test được viết trước hoặc cùng commit với code. `‖`: làm song song được.

| Task | File | Phụ thuộc | Xong khi | ‖ |
|---|---|---|---|---|
| **US1, vòng 1** W01 Web view tối thiểu trên iPhone, thử Google | `PageScript.swift` (chỉ cấu hình), `WebTab.swift`; test cấu hình, test không nhảy sang app khác | App khung cài được | Bản này **chưa có script trong trang**, để biết riêng Google có chặn không. Người dùng thử bước 1–2 (mục 5) và mở lại app vẫn còn đăng nhập. **Bị chặn cả hai thì dừng** | |
| **US1, vòng 2** W02 Thử focus và bàn phím ở hai màn hình | Nhánh thử nghiệm, không ghép | W01, màn hình rời nối được | Biết cách 1, 2 hay 3 (mục 4) dùng được trên iPhone 15 | ‖ W03, W04 |
| W03 Script: tìm phần tử, nhấp, nhấp phải, hover, kéo, qua iframe | `page.js`, `PageScript.swift`; `ConTroWebTests.swift` | W01, trang mẫu K03 | Đạt `nhap`, `khung`, `bong` | ‖ W04 |
| W04 Thanh địa chỉ và `BrowserView` | `Destination.swift`, `BrowserView.swift`; `TrinhDuyetTests.swift` | W01 | Bảng `destination` đạt; lùi, tiến, tải lại chạy | ‖ W03 |
| W05 Cuộn | `page.js`; thêm vào `ConTroWebTests.swift` | W03 | Đạt `cuon` | |
| W06 Gõ chữ | `page.js`, `BrowserView.swift`; `GoChuWebTests.swift` | W02, W03 | Đạt `go` và ca `dexFocus` | Sau W05 vì chung `page.js` |
| W07 Chính sách, hộp hỏi, menu nhấp phải, quyền, popup, lỗi, tiến trình bị tắt | `WebTab.swift`, `PhonePrompts.swift`; `ChinhSachWebTests.swift` | W04 | Đạt `hop-chon`, `popup`, `doc-hai` | ‖ W05, W06 |
| W08 Mở trên iPhone, toàn màn hình | `BrowserView.swift`; `MoTrenIPhoneTests.swift` | W04, W07, cửa sổ con trỏ riêng | Không tải lại; đạt `video` | |
| W09 Thử tay giai đoạn 0 | Kết quả ghi ở file của phần Kiểm thử | W01–W08 | Đủ ma trận, đăng nhập bước 3–4, đo độ trễ. Chưa đạt thì không làm W10 | |
| **US2** W10 Nhiều cửa sổ web | `BrowserView.swift`, `WebTab.swift` | W09, giới hạn 6 của `DesktopCore` | `target=_blank` ra cửa sổ mới; trang thứ 7 bị từ chối rõ ràng | |
| W11 Chọn chữ, ô `range` | `page.js`; thêm vào `ConTroWebTests.swift` | W09 | Chọn và chép được; thanh trượt kéo được | ‖ W10 |
| W12 Rút cáp, thu nhỏ | `BrowserView.swift`; test hai `UIWindow` | W10 | Rút khi đang gõ, kéo, toàn màn hình không mất trang | |
| W13 Đo bộ nhớ | Kết quả thử tay | W10 | 4 cửa sổ 30 phút, rồi 6 cửa sổ; chốt con số giới hạn | |
| **US4** W14 Nhiều tab, xóa dữ liệu web | `BrowserView.swift`; `TabTests.swift` | W13 | Tab độc lập; tab ẩn không nhận phím; đếm chung giới hạn; xóa có hỏi lại | ‖ W15 |
| W15 Tải file | `Downloads.swift`; `TaiFileTests.swift` | W09, luật tên file M6 | Tên nguy hiểm, trùng tên, đứt mạng, hủy; không ghi đè | ‖ W14 |

## 10. Giao tiếp với phần khác
**Tôi cần**
| Từ | Việc |
|---|---|
| Lõi và giao diện | Con trỏ ở `UIWindow` riêng, mức cao hơn `.normal` (kế hoạch hiện tại đặt cùng cây view, sẽ bị toàn màn hình che). `isFullscreen` thì chuyển mọi sự kiện cho `BrowserView`. Thống nhất `PointerEvent` (`move/down/up/cancel`, nút, số lần nhấp, phím bổ trợ) và gọi `pointer(_:at:)` thay cho `dispatchWebPointer`. `DesktopCore` giữ luật 6 cửa sổ; từ US4 `openWindow(.web)` phải hỏi thêm số trang sống |
| Màn hình và nhập liệu | `KeyPress`; ô ẩn theo `TextTarget`; tính và gửi `deleteCount`, `insert` (test phần tính nằm ở phần đó); với thanh địa chỉ thì gửi cả ô; Backspace khi ô rỗng; Enter gửi thành phím, không chèn `\n`; lấy lại key cho iPhone sau toàn màn hình và sau hộp hỏi. Vùng trống trên iPhone cho mục 6, là view con, không phủ toàn màn hình. Kiểm `present` hộp hỏi không làm ngắt màn hình rời |
| Build | Đưa `page.js` vào bundle; bundle ID cố định; simulator iOS 27 trở lên (vì `WKJSHandle`). Không cần khóa Info.plist hay quyền nào thêm |
| Kiểm thử, bảo mật | K03 thêm trang `popup` và phần còn thiếu ở mục 8 |

**Tôi cung cấp:** `BrowserView` cho mọi cửa sổ web, tiêu đề và địa chỉ để vẽ taskbar và lưu bố cục (chỉ URL), `TextTarget` có tên miền đang nhận chữ, file tải xong cho phần File.

**Đã cắt:** quán tính cuộn, đổi hình con trỏ theo phần tử, kéo thả HTML5, phím tắt một chữ của trang khi không có ô nhập, chọn ảnh từ Thư viện, chọn cả thư mục, chế độ riêng tư, dấu trang, lịch sử, chọn máy tìm kiếm, tab ngủ, đăng nhập HTTP cơ bản, cam kết chạy Google Docs, protocol và lớp trừu tượng.

**Câu hỏi cho Giám đốc**
1. Bước 2 ghi "Safari/605.1.15" kèm tên app thật. Có đúng ý "không giả danh sản phẩm khác" không? Đề xuất: có, vì giữ tên app. Nếu không thì chỉ còn bước 1.
2. Giới hạn 6 tính cả tab, đủ thì từ chối. Phần Kiểm thử đề xuất cho tab ẩn ngủ và nạp lại, cách đó làm mất chữ chưa gửi. Đề xuất: từ chối.
3. Hộp hỏi và menu nhấp phải của trang hiện trên iPhone thay vì trên desktop, được không? Đề xuất: có ở US1, xem lại sau khi dùng thử.

## Nguồn
Gốc `[A]`: `https://developer.apple.com/documentation/` (thêm `.md` để đọc). Gốc `[M]`: https://github.com/WebKit/WebKit/tree/safari-7625-branch/Source
- [A1] webkit/wkcontentworld/configuration · [A2] webkit/wkjshandle · [A3] webkit/wkwebview/callasyncjavascript(_:arguments:in:in:completionhandler:) · [A4] webkit/wkusercontentcontroller/add(_:contentworld:name:) · [A5] webkit/wkpreferences/iselementfullscreenenabled · [A6] webkit/wkuidelegate/webview(_:createwebviewwith:for:windowfeatures:) · [A7] webkit/wkuidelegate/webview(_:runopenpanelwith:initiatedbyframe:completionhandler:) · [A8] webkit/wkuidelegate/webview(_:requestmediacapturepermissionfor:initiatedbyframe:type:decisionhandler:) · [A9] bundleresources/information-property-list/nsapptransportsecurity/nsallowsarbitraryloadsinwebcontent · [A10] webkit/wkwebsitedatastore/default() · [A11] bundleresources/entitlements/com.apple.developer.web-browser.public-key-credential · [A12] safariservices/sfsafariviewcontroller · [A13] https://developer.apple.com/library/archive/documentation/General/Conceptual/ExtensibilityPG/CustomKeyboard.html
- [M1] `WebCore/dom/Element.cpp` (`shadowRootForBindings`) · [M2] `WebCore/Modules/modern-media-controls/controls/button.js` · [M3] `WebCore/dom/KeyboardEvent.idl` · [M4] `WebKit/UIProcess/ios/fullscreen/WKFullScreenWindowControllerIOS.mm` · [M5] `WebKit/UIProcess/Cocoa/NavigationState.mm` (`tryInterceptNavigation`), `WebCore/loader/FrameLoader.cpp` (`shouldOpenExternalURLsPolicyToApply`), `WebKit/UIProcess/API/APINavigationAction.h`, `WebKit/UIProcess/WebPageProxy.cpp` (`loadRequest`) · [M6] `WebPageProxy.cpp` (`browsingContextGroupForNavigation`)
- [G1] https://developers.google.com/identity/protocols/oauth2/policies · [G2] https://developers.googleblog.com/en/upcoming-security-changes-to-googles-oauth-20-authorization-endpoint-in-embedded-webviews/ · [G3] https://support.google.com/accounts/answer/7675428
