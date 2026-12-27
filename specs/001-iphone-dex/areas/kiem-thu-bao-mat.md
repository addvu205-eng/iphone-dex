# Kế hoạch kiểm thử và bảo mật

Ngày 2026-12-27. Theo `spec.md` và bản thiết kế ở commit `ebdd69c` của `main` (có FR-022, SC-007) và ba file trong `research/`. Đây là kế hoạch: chưa có test nào được viết hay chạy.

Cách kiểm:
- **G**: test gói `DesktopCore`, Swift thuần, `swift test`.
- **S**: test chạy trong app trên simulator iPhone 17, iOS 27.2 (máy build không có sẵn iPhone 15).
- **W**: như S, nhưng nạp trang HTML mẫu vào `WKWebView` thật.
- **T**: kiểm tay trên iPhone 15 và màn hình rời. "B…" là bước ở mục 3.

Chỉ dùng Swift Testing/XCTest. Không làm XCUITest hay test so ảnh. Không đưa trang thật hay tài khoản thật vào CI.

## 1. Bảng truy vết

| Mã | Kiểm bằng | Kiểm điều gì | Tự động? |
|---|---|---|---|
| FR-001 | S, T (B3) | S: màn hình giả (`simctl io screenConfig`) nối thì có desktop. T: không phản chiếu | Một phần, nếu lệnh này chạy được trên máy build |
| FR-002 | G, W, T (B4) | G: dịch chuyển thành vị trí. W: nhấp, nhấp phải, cuộn, kéo. T: ngón tay thật | Một phần |
| FR-003 | G, T (B4, B8) | G: bị chặn ở 4 mép, cả khi màn hình nhỏ đi. T: nằm trên trang web và video toàn màn hình | Một phần |
| FR-004 | S | Địa chỉ hay tìm kiếm: `vnexpress.net`, `thời tiết hà nội`, `localhost:80`, `javascript:…` | Có |
| FR-005 | W, T (B6, B8) | Trang mẫu ở mục 2; trang thật | Một phần |
| FR-006 | W, T (B5) | W: chèn, sửa giữa từ, xóa chữ có dấu. T: Telex thật | Một phần |
| FR-007 | S, T (B7) | S: cùng một `WKWebView` chuyển đi rồi về, không nạp lại. T: desktop không mất | Một phần |
| FR-008 | S, T (B4) | S: nối thì `isIdleTimerDisabled` bật, ngắt thì tắt. T: chờ quá giờ khóa | Một phần |
| FR-009 | S | Chưa nối thì ra màn hướng dẫn | Có |
| FR-010 | G, T | G: kéo, đổi cỡ, cỡ nhỏ nhất, thu nhỏ, phóng to, bám cạnh, đóng, thứ tự. T: cảm giác kéo | Phần lõi |
| FR-011 | G, T | G: danh sách taskbar khớp cửa sổ. T: pin và giờ | Phần lõi |
| FR-012 | S, T | S: ngắt rồi nối, vẫn cùng trạng thái và cùng web view. T: SC-004 | Một phần |
| FR-013 | G | Cửa sổ web thứ 7 bị từ chối kèm lý do, 6 cái cũ còn nguyên | Có |
| FR-014 | T | Di, hai nút, cuộn; đường xử lý sau đó chung với FR-002 | **Không** |
| FR-015 | G, T | G: tổ hợp phím ra đúng lệnh. T: bàn phím thật | Một phần |
| FR-016 | S, W | Tab độc lập, tiến, lùi, tải lại, tải file (M6) | Có |
| FR-017 | S | Đổi tên trùng không ghi đè; hủy xóa thì file còn | Có |
| FR-018 | S | Lưu rồi mở lại; ghi lỗi thì bản cũ còn; file không phải UTF-8 không bị ghi đè | Có |
| FR-019 | S, T | S: đúng trình xem theo loại file, file hỏng hiện lỗi. T: hình, tiếng | Một phần |
| FR-020 | G, S | G: lưu/đọc bố cục, JSON hỏng thành desktop trống, màn hình nhỏ hơn. S: hình nền, sáng/tối | Có |
| FR-021 | Cổng CI, T | CI: không thư viện ngoài, không ghi log nội dung. T: Báo cáo quyền riêng tư của iOS | Một phần |
| FR-022 | S, T (B2, B9) | S: dùng kho cookie lưu lâu dài, chuỗi nhận dạng không giả Chrome. T: đăng nhập thật | **Không** (S chỉ kiểm cấu hình) |
| SC-001 | T (B3) | 10 lần cắm, bấm giờ | **Không** |
| SC-002 | T (B8) | 10 trang thật; trang thật hay đổi nên không vào CI | **Không** |
| SC-003 | T (B10) | Quay chậm, đếm khung hình | **Không** |
| SC-004 | T | 10 lần rút/cắm với 3 cửa sổ và 1 ghi chú, có lần rút khi đang kéo và đang gõ | **Không** (lõi ở FR-012) |
| SC-005 | T | 30 phút, 4 cửa sổ, có 1 video | **Không** |
| SC-006 | T | Một người chưa dùng app, bấm giờ 5 phút, không nhắc | **Không** |
| SC-007 | T (B9) | Còn đăng nhập sau 24 giờ và sau khi cài đè | **Không** |

Không tự động được: FR-014, FR-022 và mọi SC. Mục "một phần" vẫn cần kết quả tay mới coi là đạt.

## 2. Trang HTML mẫu

Test gọi đúng hàm nhấp/cuộn/gõ của app rồi đọc nhật ký sự kiện của trang. Hai nguồn khác nhau: `fixture://a` và `fixture://b` qua `WKURLSchemeHandler`, không cần máy chủ.

| Trang | Nội dung | Hành vi mong đợi |
|---|---|---|
| `nhap.html` | Liên kết (có thẻ con), `target=_blank`, nút, nút bị che, nút `disabled` | `pointerdown → mousedown → pointerup → mouseup → click` đúng một lần, đúng tọa độ, kể cả khi trang phóng 150% hay đã cuộn. Phần che nhận cú nhấp. `disabled` không chạy. `_blank` đi qua app. Nhấp phải ra `contextmenu`, không ra `click` |
| `go.html` | `input` text/search/number/password, `textarea`, `contenteditable`, ô kiểu React, ô `readonly`, form | Nhấp thì focus. Chữ vào đúng con nháy, thay vùng chọn, có `beforeinput` và `input`. Xóa lùi bỏ trọn chữ "ộ". `readonly` không đổi. Enter gửi form một lần, trong `textarea` thì xuống dòng. Trang chặn `keydown`/`beforeinput` thì không chèn |
| `hop-chon.html` | `select`, chọn file/ngày, `alert`, `confirm`, `prompt` | `select` do app vẽ, chọn xong có `input` và `change`. Hộp còn lại hiện trên iPhone hoặc báo dùng "Mở trên iPhone". Trang không treo |
| `cuon.html` | Trang dài, vùng cuộn lồng nhau dọc và ngang, `overflow:hidden`, vùng chặn `wheel` | Vùng trong cùng dưới con trỏ cuộn trước, hết thì đến vùng cha. Mỗi lệnh cuộn đúng **một lần** quãng đường, không gấp đôi. Vùng ẩn và vùng chặn không bị cuộn đè |
| `khung.html` | iframe cùng nguồn, khác nguồn, lồng 2 tầng, có viền và đã cuộn, iframe `sandbox` | Nhấp, cuộn, gõ trúng phần tử trong khung. Trang cha **không** nhận chữ hay tọa độ của khung khác nguồn, kể cả qua `message`. Khung bị xóa hay đổi trang giữa chừng thì bỏ thao tác, không gõ nhầm chỗ |
| `bong.html` | Shadow DOM mở, lồng 2 tầng, đóng; một iframe khác nguồn nằm trong shadow | Nút và ô nhập hoạt động ở cả ba loại (loại đóng cần `allowAccessingClosedShadowRoots`) |
| `video.html` | Video ngắn tự tạo có `controls`; video gọi `play()` ngay và gọi sau 2 giây; nút toàn màn hình | `currentTime` tăng ở cả hai kiểu gọi. Video nằm trong cửa sổ, không bật trình phát của iOS. Nút `controls`: ghi nhận kết quả |
| `doc-hai.html` | Thông điệp giả, scheme lạ, `window.open` và toàn màn hình khi rê chuột, tải file tên nguy hiểm | Xem test ở mục 4 |

## 3. Kiểm tra tay giai đoạn 0 (dành cho người dùng)

**Cần có**: iPhone 15 sạc trên 50%; màn hình có cổng USB-C, hoặc bộ chuyển USB-C sang HDMI; cáp **truyền được hình** (nhiều cáp chỉ sạc); một điện thoại khác quay chậm được; một **tài khoản Google phụ** đã bật xác minh 2 bước. Chưa dùng tài khoản chính. Ghi một lần: tên màn hình, loại cáp, phiên bản iOS, số bản app, dòng "Đã nối …" trên iPhone. Che email, mã xác minh và Apple ID trước khi gửi ảnh. Vòng 1 dùng app thử rất nhỏ, chỉ mất khoảng nửa giờ, và cho biết sớm có nên làm tiếp không.

| Bước | Làm gì | Đạt khi | Ghi lại |
|---|---|---|---|
| **Vòng 1** B1 Cài app | Cài theo hướng dẫn, mở app | App mở được | Có/không, ảnh lỗi |
| B2 Google trên iPhone | Chưa cắm màn hình. Mở gmail.com trong app, chạm tay thật để đăng nhập. Vuốt tắt hẳn app, mở lại | Vào được hộp thư, mở lại vẫn còn đăng nhập | Dừng ở màn nào, nguyên văn câu báo lỗi. **Tối đa 2 lần cho mỗi bản app**; Google cảnh báo thì ngừng ngay |
| **Vòng 2** B3 Cắm màn hình | Mở app, cắm cáp, đếm "một nghìn một … một nghìn ba". Rút, chờ 5 giây. Làm 10 lần. Có màn hình 4K thì thử thêm | 10/10 lần desktop riêng hiện trong 3 giây. Giống hệt iPhone là **không đạt** | Số lần đạt; có nháy tắt rồi hiện lại không |
| B4 Con trỏ, tự khóa | Vuốt 4 hướng, đẩy vào 4 góc. Đặt tự khóa 30 giây, để yên 2 phút khi đang cắm, rồi khi đã rút | Con trỏ theo tay, không mất. Đang cắm không khóa, rút ra thì khóa lại | Đạt/không từng ý |
| B5 Bàn phím iPhone, Telex | Trong Cài đặt thêm bàn phím Tiếng Việt Telex. Màn hình rời đang hiện, nhấp ô tìm kiếm của Google rồi gõ `thowif tieets haf nooij`. Xóa chữ cuối, gõ lại. Đưa con nháy vào giữa câu, thêm một từ. Làm 3 lần; thêm 1 lần với chữ gợi ý phía trên bàn phím | Bàn phím hiện trên iPhone, chữ hiện ngay trong trang là `thời tiết hà nội`, không lặp, không mất chữ, con nháy nhìn thấy được | Chữ thực tế hiện ra; bàn phím có tự tắt không |
| B6 Khung nhúng | Mở `developer.mozilla.org/en-US/docs/Web/HTML/Reference/Elements/textarea`. Ô chữ ở khung "Try it" thuộc một trang khác. Nhấp vào ô, gõ `thời tiết hà nội`, cuộn trong khung | Chữ vào đúng ô trong khung, 3/3 lần | Nhấp, gõ, cuộn: ✓/✗ |
| B7 Mở trên iPhone | Ở Wikipedia, gõ vài chữ vào ô tìm kiếm (chưa Enter), cuộn xuống, chọn "Mở trên iPhone", chạm thử, trả lại desktop | Chữ và chỗ đang đọc còn nguyên, trang không tải lại, desktop không biến mất | Ý nào hỏng |
| B8 Mười trang | Theo bảng dưới. Mỗi trang: nhấp, cuộn hai ngón, gõ, mỗi việc 3 lần | Trang đạt khi cả ba việc đúng 3/3. Trượt thì thử lại bằng "Mở trên iPhone" | ✓/✗ từng việc, một câu nếu sai |
| B9 Google trên desktop | Cắm màn hình. Đăng xuất, rồi đăng nhập lại **chỉ bằng con trỏ và bàn phím iPhone**, cả mã 2 bước. Mở Gmail, YouTube. Tắt hẳn app, mở lại. Kiểm lại sau 24 giờ. Cài đè app (không xóa), kiểm lại | Đúng tài khoản ở cả hai trang; còn đăng nhập ở cả ba lần kiểm. iPhone chỉ hiện dấu chấm khi gõ mật khẩu, không gợi ý chữ | Bước nào hỏng; có phải dùng "Mở trên iPhone" không |
| B10 Độ trễ | Cách đo ở dưới | Ít nhất 9/10 lần không quá 100 ms | 10 con số |
| B11 Sự cố | Rút cáp khi đang gõ; khóa máy rồi mở; sang app khác rồi quay lại; bật chế độ máy bay rồi tải trang | App không tắt, trang cũ còn, mất mạng thì hiện lỗi trong cửa sổ | Việc nào hỏng |

| # | Trang (B8) | Nhấp vào | Gõ vào ô tìm kiếm |
|---|---|---|---|
| 1 | google.com (lõi) | Một kết quả | `thời tiết hà nội`, Enter |
| 2 | vi.wikipedia.org (lõi) | Một liên kết trong bài | `hồ gươm` |
| 3 | youtube.com (lõi) | Một video: có hình, có tiếng, dừng, tua, toàn màn hình, con trỏ vẫn nằm trên | `nhạc việt` |
| 4 | vnexpress.net | Một bài báo | `thời tiết` |
| 5 | tuoitre.vn | Một bài báo | `giáo dục` |
| 6 | shopee.vn | Một sản phẩm hoặc danh mục | `áo mưa` |
| 7 | thegioididong.com | Một sản phẩm | `tai nghe` |
| 8 | facebook.com (không đăng nhập) | "Quên mật khẩu" | Ô email: `thử gõ`, không gửi |
| 9 | github.com | Một dự án | `swift` |
| 10 | google.com/maps | Một địa điểm; kéo bản đồ | `hồ gươm` |

**Đo độ trễ (B10).** Đặt điện thoại thứ hai sao cho một khung hình thấy cả ngón tay lẫn con trỏ. Quay chậm 240 hình/giây. Để ngón nằm yên 1 giây rồi vuốt nhanh, 10 lần. Xem lại từng khung, đếm từ lúc ngón bắt đầu dịch đến lúc con trỏ bắt đầu dịch. Độ trễ (ms) = số khung × 1000 ÷ 240, nên **24 khung = 100 ms** (quay 120 hình/giây thì 12 khung). Video phải là quay chậm trong cả đoạn; không tự đếm được thì gửi video cho Giám đốc. Quay thêm 3 lần khi app đóng và màn hình đang phản chiếu, để biết phần trễ của riêng màn hình. Bật chế độ "Game" của màn hình nếu có.

**Đi tiếp hay dừng lại**

| Kết luận | Điều kiện |
|---|---|
| **Đi tiếp** (đủ tất cả) | B1 đến B7, B9, B10, B11 đạt; ba trang lõi đạt trực tiếp; ít nhất 9/10 trang đạt trực tiếp, trang còn lại dùng được qua "Mở trên iPhone" |
| **Hỏi người dùng** | Google chỉ đăng nhập được bằng "Mở trên iPhone", sau đó desktop dùng bình thường |
| **Sửa rồi thử lại** (tối đa 2 vòng) | Không thuộc các dòng khác. Ví dụ: Telex sai chữ, khung nhúng trượt, 7 đến 8 trang đạt, trễ 100 đến 150 ms |
| **Dừng, bàn lại** (chỉ cần một) | Không cài được; màn hình chỉ phản chiếu; bàn phím iPhone không gõ được vào trang khi màn hình rời đang hiện; Google chặn cả hai cách trong bản thiết kế; dưới 7 trang đạt; độ trễ ở giữa (xếp 10 số tăng dần, trung bình số thứ 5 và 6) trên 150 ms; hoặc hết 2 vòng sửa |

Chưa qua B2 thì không làm vòng 2: thử cách thứ hai trong bản thiết kế, vẫn bị chặn thì dừng. Nếu lúc phản chiếu cũng trễ trên 100 ms thì thử màn hình khác trước khi kết luận.

## 4. Mô hình đe dọa

Cần bảo vệ: mật khẩu và chữ đang gõ, phiên đăng nhập Google, ghi chú và file, Apple ID. Kẻ tấn công: trang web bất kỳ, iframe quảng cáo, người đọc repo.

| # | Đe dọa | Mức | Biện pháp nhỏ nhất | Test |
|---|---|---|---|---|
| M1 | Trang gửi thông điệp giả cho app | Cao | Handler và script chỉ ở content world riêng. Kết quả từ trang luôn là dữ liệu lạ: sai kiểu, số không hữu hạn, chuỗi quá dài thì bỏ | W: trang không thấy `webkit.messageHandlers.<tên>`. S: dữ liệu sai bị bỏ, không sập |
| M2 | Chữ gõ biến thành mã chạy trong trang | Cao | Truyền chữ qua `arguments`, cấm ghép chuỗi vào mã | W: `');alert(1)//` ra đúng nguyên văn |
| M3 | Trang đọc trộm phím, tọa độ của khung hay cửa sổ khác | Cao | Không dùng `postMessage`; gọi thẳng khung qua `WKJSHandle`. Ghi nguồn của khung lúc focus, so lại trước mỗi lần gõ; đổi trang, khung hay cửa sổ thì hủy chữ đang chờ | W: `khung.html`, nhật ký của trang cha phải trống. S: khung đổi nguồn thì chữ bị bỏ |
| M4 | Trang giả desktop, thanh địa chỉ, hộp mật khẩu; nặng nhất khi toàn màn hình | Cao | Địa chỉ lấy từ `webView.url`, luôn hiện tên miền thật, tên lạ hiện `xn--`. iPhone luôn hiện tên miền đang nhận chữ. Vào toàn màn hình thì app vẽ dòng "tên miền, Esc để thoát" ở lớp con trỏ | S: `google.com@evil.vn`, tên rất dài, chữ Cyrillic. W: toàn màn hình có dòng báo, Esc thoát được |
| M5 | Chuyển hướng tới scheme lạ | Cao | Chỉ cho `https`, `http`, `about:blank`; `blob:`/`data:` chỉ trong khung con hoặc để tải. Còn lại hủy (`tel:`, `itms-services:`, `file:`…). App không gọi `UIApplication.open` | S: bảng scheme, có chữ hoa, chuyển hướng từ máy chủ, iframe, `window.open` |
| M6 | File tải về có tên nguy hiểm, ghi đè file khác | Cao | Chỉ lấy phần tên cuối; bỏ `/`, `\`, ký tự điều khiển, ký tự đảo chiều, dấu chấm đầu; tối đa 200 byte; trùng thì thêm số. Lưu ở thư mục riêng, kiểm đường dẫn cuối | S: `../../ghi-chu.txt`, `a\u202Efdp.exe`, tên rỗng, 300 ký tự có dấu, tên trùng |
| M7 | File HTML/SVG tải về chạy script, đọc file khác | Trung bình | Không mở HTML/SVG đã tải trong app | S: bảng loại file ra trình xem |
| M8 | Trang bật camera, micro, vị trí | Cao | Trả `.deny` và báo người dùng. Không cài hàm này thì iOS mặc định hỏi | S: gọi thẳng hàm ủy quyền, luôn ra `.deny` |
| M9 | Rê chuột bị coi là cú bấm: WebKit coi mọi lệnh JavaScript của app là thao tác người dùng | Trung bình | Chỉ cho mở cửa sổ và toàn màn hình trong lúc xử lý một cú nhấp, mỗi nhấp một cửa sổ, tính vào FR-013 | W: `window.open` và toàn màn hình khi rê bị chặn; một nhấp gọi 5 lần chỉ mở một |
| M10 | Mật khẩu Google gõ qua ô ẩn trên iPhone bị lưu, ghi log hay vào gợi ý bàn phím | Cao | Ô mật khẩu dùng **`UITextField` riêng** có `isSecureTextEntry`, tắt tự sửa và gợi ý. Ô mã 2 bước cũng dùng ô này. Giữ chế độ này tới khi rời ô, kể cả khi trang bấm "Hiện mật khẩu" (đổi `type` thành `text`). Không đọc giá trị ô mật khẩu từ trang về app. Rời ô, rút cáp, vào nền thì xóa chữ. Chặn bàn phím bên thứ ba bằng `shouldAllowExtensionPointIdentifier` | S: loại ô ra thuộc tính bàn phím; đổi `type` giữa chừng vẫn che; sau mỗi tình huống thì ô rỗng. S: gõ mật khẩu mẫu rồi quét thư mục dữ liệu của app, không thấy chuỗi đó |
| M11 | Cookie đăng nhập rời khỏi máy | Cao | App không đọc cookie: không dùng `httpCookieStore`; tải file bằng `WKDownload`, không chép cookie sang `URLSession`. Chia sẻ file chỉ mở `Documents`. `isInspectable` không bật trong Release. Không đồng bộ, không gửi báo lỗi kèm dữ liệu | Cổng 5. S: `Documents` không có dữ liệu web. T: chưa rõ cookie có vào bản sao lưu iPhone không (mục 8) |
| M12 | Lộ Apple ID, chứng chỉ, mật khẩu qua repo, log hay file đính kèm CI | Cao | CI không secret, không tài khoản thật; `contents: read`; không `pull_request_target`; action ghim SHA; `persist-credentials: false`. `.gitignore` chặn `*.p12 *.cer *.mobileprovision *.ipa`. Bật secret scanning, push protection. `Test.xcresult` chỉ chứa trang mẫu | Cổng 4 và 5 |
| M13 | Giao Apple ID cho công cụ cài bên thứ ba | Trung bình | Chỉ tải Sideloadly từ trang chính thức, nên dùng Apple ID phụ. Không ai trong dự án hỏi mật khẩu | T: người khác đọc lại hướng dẫn |

Chặn bàn phím bên thứ ba (M10) nghĩa là chỉ gõ được bằng bàn phím của Apple, đã có Telex. Phải chấp nhận: trang luôn thấy chuột và phím trong chính nó, như mọi trình duyệt. Ai cầm iPhone đã mở khóa thì dùng được phiên Google; muốn thu hồi thì đăng xuất thiết bị từ trang tài khoản Google.

## 5. Cổng chất lượng trước khi giao `.ipa`

Thiếu một mục là không giao.

1. Test G, S, W đạt trên **đúng commit** tạo ra `.ipa`. Simulator treo thì được chạy lại; test **trượt** thì phải tìm nguyên nhân, không chạy lại cho qua. Không bỏ qua test.
2. Mỗi test mới đã được thấy **trượt** khi chưa có code hoặc khi cố ý làm hỏng code đó.
3. `.ipa` có đúng `Payload/*.app`, `arm64`, iOS tối thiểu 27.0, không có `embedded.mobileprovision`. Kèm SHA-256.
4. Quét file git theo dõi: không file ký, khóa riêng, Apple ID, đường dẫn máy cá nhân.
5. Quét mã nguồn: không thư viện ngoài, không `httpCookieStore`, không bật `isInspectable`; không `print`/`NSLog`/`Logger` nào in chữ gõ, URL hay tên file.
6. Người khác người viết đã đọc lại mọi thay đổi chạm vào M1 đến M12.
7. Bản giao ghi rõ: commit, thay đổi chính, phần **chưa** test tự động, bài kiểm tay của giai đoạn.
8. Từ giai đoạn 1: giai đoạn trước đã có kết luận "đi tiếp"; cài đè bản cũ thì còn đăng nhập, bố cục và ghi chú.

Bản giao để thử là bản **chờ kiểm tay**. Chỉ gọi giai đoạn là "đạt" khi có kết quả tay.

## 6. Task theo thứ tự

Test đi cùng commit với code (nguyên tắc I, II), nên người làm phần nào viết test phần đó; dòng ghi "(lõi)" hay "(app)" là do phần đó viết, kiểm thử duyệt danh sách ca. Đường dẫn theo `research/build-install.md`, điều phối chốt lại. ‖ là làm song song được trong nhóm.

| Task | File sẽ tạo | Phụ thuộc | Xong khi | ‖ |
|---|---|---|---|---|
| **US1** K01 Quét repo và mã nguồn | `scripts/quet-bao-mat.sh`, sửa `.gitignore` | Workflow CI | File `.p12` giả ở nhánh thử làm CI đỏ | ‖ |
| K02 Kiểm tay vòng 1 | `specs/001-iphone-dex/ket-qua/giai-doan-0.md` | App thử một web view, K01 | B1, B2 có kết luận. **Google chặn cả hai cách thì dừng** | |
| K03 Trang mẫu, bộ phục vụ hai nguồn | `AppTests/TrangMau/*.html`, `AppTests/PhucVuTrangMau.swift` | Project app | 8 trang nạp được, hai nguồn khác nhau thật | ‖ |
| K04 Test iframe khác nguồn, viết trước tiên | `AppTests/KhungTests.swift` | K03, script web | `khung.html` đạt, kể cả M3 | |
| K05 Test nhấp, cuộn, gõ, shadow, video | `AppTests/ConTroWebTests.swift` (app) | K04 | Mục 2 đạt, hoặc ghi rõ là không hỗ trợ | ‖ |
| K06 Test chính sách web | `AppTests/ChinhSachWebTests.swift` | K03, trình duyệt | M1, M2, M4, M5, M8, M9, cấu hình FR-022 | ‖ |
| K07 Test ô nhập và mật khẩu | `AppTests/ONhapTests.swift` | Phần nhập liệu | M10, M11 | ‖ |
| K08 Test màn hình ngoài | `AppTests/ManHinhNgoaiTests.swift` (app) | Vòng đời scene | FR-001, FR-007 đến FR-009 phần S | ‖ |
| K09 Test con trỏ | `DesktopCoreTests` (lõi) | Không | 4 mép, đổi cỡ màn hình, giá trị 0 và rất lớn | ‖ |
| K10 Kiểm tay vòng 2 | thêm vào `giai-doan-0.md` | K02 đến K09, mục 5 | Có kết luận theo mục 3. **Chưa "đi tiếp" thì không làm K11 trở đi** | |
| **US2** K11 Test cửa sổ | `DesktopCoreTests` (lõi) | K10 | FR-010, FR-011, FR-013 | ‖ |
| K12 Test rút/cắm | thêm vào `ManHinhNgoaiTests.swift` | K10 | FR-012; rút khi đang kéo thì kết thúc sạch | ‖ |
| K13 Kiểm tay giai đoạn 1 | `ket-qua/giai-doan-1.md` | K11, K12 | SC-004 phần cửa sổ, SC-005; có cuộc gọi đến | |
| **US3** K14 Test phím tắt | `DesktopCoreTests` (lõi) | K13 | Tổ hợp phím đúng lệnh; phím thường vẫn vào trang | |
| K15 Kiểm tay giai đoạn 2 | `ket-qua/giai-doan-2.md` | K14 | FR-014, FR-015, Telex trên bàn phím rời | |
| **US4** K16 Test ghi chú | `AppTests/GhiChuTests.swift` (app) | K15 | FR-018; tắt đột ngột mất không quá 2 giây | ‖ |
| K17 Test file, tải xuống | `AppTests/FileTests.swift` | K15 | FR-017, FR-019, M6, M7 | ‖ |
| K18 Test tab | `AppTests/TabTests.swift` (app) | K15 | FR-016; tab ẩn không nhận phím | ‖ |
| K19 Kiểm tay giai đoạn 3 | `ket-qua/giai-doan-3.md` | K16 đến K18 | SC-004 đủ ghi chú; video có hình, tiếng | |
| **US5** K20 Test bố cục | `DesktopCoreTests` (lõi) | K19 | JSON hỏng, thiếu trường, màn hình nhỏ hơn; ghi chú không bị đụng | |
| K21 Kiểm tay cuối | `ket-qua/giai-doan-4.md` | K20 | SC-001 đến SC-007 đo lại trên bản cuối | |

File trong `ket-qua/` là public: không ghi email, tên người, số máy hay ảnh có thông tin riêng.

## 7. Mâu thuẫn và lỗ hổng cần sửa

| # | Vấn đề | Đề xuất sửa |
|---|---|---|
| 1 | FR-022 bắt buộc, nhưng kết quả do Google quyết. Tài liệu Google nêu tên WKWebView trong lỗi `disallowed_useragent` | Đưa thử nghiệm B2 lên trước mọi việc khác. FR-022 ghi thêm: "bị Google chặn thì dừng và hỏi người dùng" |
| 2 | Không rõ đăng nhập qua "Mở trên iPhone" có đạt FR-022 không (kịch bản 7 ghi "trong trình duyệt của desktop") | Tính là đạt nếu sau đó desktop dùng được bình thường. Cần người dùng xác nhận |
| 3 | Phương án dự phòng SFSafariViewController không chia sẻ dữ liệu web với app, nên desktop vẫn **chưa** đăng nhập. Màn này phải present, nên có thể làm desktop mất | Bản thiết kế ghi rõ: cách này chỉ dùng Google trên iPhone, không đạt FR-022 |
| 4 | SC-007 không tính việc Google tự bắt đăng nhập lại | Thêm "trừ khi Google yêu cầu xác minh lại", ghi vào kết quả |
| 5 | Nghiên cứu dùng một `UITextView` cho mọi ô. Tài liệu Apple chỉ nói che chữ với `UITextField` | Thêm một `UITextField` cho mật khẩu và mã 2 bước (M10) |
| 6 | Hai nghiên cứu gõ chữ khác nhau: `display-input.md` nạp chữ có sẵn và gửi cả ô, `web-cursor.md` chỉ gửi phần thay đổi | Trang web: chỉ gửi phần thay đổi, không đọc nội dung ô về app. Ô của app (ghi chú): gửi cả ô |
| 7 | `UIApplicationSupportsMultipleScenes`: một file ghi `true`, một file ghi `false` | Dùng `true`, kiểm ở B3 |
| 8 | FR-021 cấm "ghi lại địa chỉ trang", US5 lại bắt nhớ địa chỉ của cửa sổ | "Không ghi vào log, không gửi đi. Địa chỉ cửa sổ đang mở được lưu trong máy, mất khi đóng cửa sổ" |
| 9 | Giai đoạn 0 đòi 3 trang, SC-002 đòi 9/10 trang. SC-003 không nói đo mấy lần. SC-004 gồm ghi chú nhưng giai đoạn 3 mới có | Dùng ngưỡng ở mục 3; SC-004 đo hai lần, ở giai đoạn 1 và 3 |
| 10 | Tiếng Việt và cử chỉ thuộc US1 nhưng thiết kế để ở giai đoạn 2 | Chuyển vào giai đoạn 0; giai đoạn 2 chỉ còn thiết bị Bluetooth |
| 11 | Không có yêu cầu cho `select`, chọn file, `alert`, camera | Thêm FR: "Hộp của trang PHẢI hiện ở nơi thao tác được" và "Bản đầu từ chối camera, micro, vị trí và báo rõ" |
| 12 | FR-013 không nói tab có tính không. 6 cửa sổ × 5 tab là 30 trang | "Tối đa 6 trang web hoạt động, tính cả tab. Tab ẩn vượt mức được ngủ, mở thì nạp lại" |
| 13 | iOS mặc định chặn `http://` trong app, spec không nhắc | Không nới. Gõ tên miền thì dùng `https`; trang chỉ có `http` hiện lỗi rõ |
| 14 | US4 cho mất 2 giây, thiết kế nói "lưu ngay khi sửa" | Giữ 2 giây; lưu sau tối đa 1 giây và khi app vào nền |
| 15 | Có đăng nhập Google nhưng không có cách xóa dữ liệu web | Thêm nút "Xóa dữ liệu web" ở US4, có hỏi lại |
| 16 | `common.cpython-315.pyc` đã commit, chứa đường dẫn máy (không có tên người) | Bỏ khỏi git, thêm `__pycache__/` vào `.gitignore` |

## 8. Chưa kiểm chứng

- Google có cho đăng nhập trong app này không, và sự kiện nhấp do script tạo có bị Google coi là bất thường không. Đây là rủi ro lớn nhất.
- Bàn phím iPhone có gõ được vào trang khi màn hình rời đang hiện không, con nháy có hiện không; Telex của Apple sửa chữ theo kiểu nào.
- Chuỗi `WKJSHandle` → khung khác nguồn → gõ chữ: API có trong tài liệu Apple, chưa ai trong dự án chạy.
- Cookie và dữ liệu web có nằm trong bản sao lưu iCloud/Finder của iPhone không, và có loại ra được không. `isSecureTextEntry` có tắt hẳn việc bàn phím học chữ không: tài liệu Apple chỉ nói về sao chép, ghi màn hình và che chữ.
- `fixture://` có cư xử như `https` với iframe khác nguồn không. Nếu không thì dùng hai cổng máy chủ cục bộ. Script của app có chạy trong iframe `sandbox` cấm script không. Không chạy thì báo "không nhận", không coi là lỗi.
- `simctl io screenConfig` trên máy build GitHub; simulator trên image hiện tại còn lỗi treo đã được báo. Không chạy được thì FR-001 và một phần FR-012 chuyển sang T.
- Chạm thật ở "Mở trên iPhone" có nhảy sang app YouTube, Gmail đã cài không.
- Trang MDN ở B6: ngày 2026-12-27 đã xem bằng trình duyệt trên PC, khung thử nằm ở nguồn `mdnplay.dev`, bên trong shadow DOM. MDN có thể đổi.
- Ngưỡng 7 trang và 150 ms là lựa chọn của tôi, chưa có số đo. 10 trang chọn theo hiểu biết chung; người dùng nên thay bằng trang mình hay dùng.
