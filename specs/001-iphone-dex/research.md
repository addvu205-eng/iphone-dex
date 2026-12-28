# Quyết định và căn cứ

Nguồn và cách kiểm nằm trong `research/` và `areas/`. File này chỉ ghi điều đã chốt.

## Đã chốt

| # | Quyết định | Lý do | Đã bỏ |
|---|---|---|---|
| 1 | Swift 6 cho toàn bộ app | Màn hình ngoài, WKWebView, bàn phím, kính đều là API Apple | Rust cho lõi: thêm lớp nối và bước build, app không nhanh hơn. Flutter, React Native: vẫn phải viết plugin Swift cho mọi phần khó |
| 2 | `UIApplicationSupportsMultipleScenes = true` | Với `false` UIKit không tạo quá một scene | `false` trong `areas/build-cai-dat.md` |
| 3 | Dùng `CGPoint`, `CGSize`, `CGRect` của Foundation trong `DesktopCore` | Có sẵn trên Linux và Windows, khỏi chuyển kiểu. Trên iOS phải thêm `import CoreGraphics` (trong `#if canImport`) thì mới so sánh được | `Point`, `Size`, `Rect` tự viết trong `areas/loi-giao-dien.md` |
| 4 | Một cửa vào: `DesktopViewController.send(_: PointerInput)` | Một luồng sự kiện, dễ test | Bốn hàm `pointerMoved/Down/Up/scroll` |
| 5 | `CursorView` là view trên cùng của desktop | iPhone không có Fullscreen API; app tự làm toàn màn hình trong chính cửa sổ web nên không có cửa sổ hệ thống nào che con trỏ | `UIWindow` riêng |
| 6 | Web chỉ nhận phần chữ thay đổi, gửi ngay cả khi đang soạn dấu | Không đọc nội dung ô về app; chữ hiện tức thì | Chờ chốt chữ rồi mới gửi |
| 7 | `TextEdit.deleteCount` đếm UTF-16, tính theo biên `Character`, chữ NFC | Swift và JavaScript hiểu như nhau | Đếm theo `Character` |
| 8 | Thanh địa chỉ và Ghi chú đều là `UITextView` của app, dùng `KeyboardTarget.native` | Một đường cho mọi ô của app | `addressChanged`, `TextTarget.initialText` của `areas/trinh-duyet.md` |
| 9 | Mật khẩu và mã 2 bước dùng `UITextField` bảo mật riêng; không chặn bàn phím bên thứ ba toàn app | iOS tự đổi sang bàn phím hệ thống ở ô bảo mật | Biện pháp chặn toàn app ở M10 |
| 10 | Khóa iPhone thì che desktop | Gmail không nằm lại trên màn hình khi rời máy. Hệ quả: video cũng bị che | Để nguyên |
| 11 | 6 trang web sống, tính cả tab, popup, cửa sổ thu nhỏ; đủ thì từ chối | Cho tab ngủ sẽ mất chữ trong form | Tab ngủ |
| 12 | Hộp hỏi, chọn file hiện trên iPhone; danh sách chọn và menu nhấp phải vẽ tại con trỏ | Hộp hỏi cần chạm và bàn phím thật; menu mà phải nhìn xuống iPhone thì không còn là desktop | Mọi thứ trên iPhone |
| 13 | Nhấp liên kết sang tên miền khác thì hủy rồi `load` lại | Nếu không iOS mở app YouTube, Gmail và desktop biến mất | Để mặc định |
| 14 | Đăng nhập Google lần đầu bằng chạm thật qua "Mở trên iPhone" | Sự kiện do script tạo dễ bị coi là bất thường | Bắt buộc đăng nhập bằng con trỏ |
| 15 | Khung chính `accounts.google.com` giữ UA mặc định (`customUserAgent = nil`) và `.desktop`; trang desktop khác đặt hằng `Safari/605.1.15 IphoneDeX/1.0` (ngoại lệ `customUserAgent` duy nhất ở `WebTab.swift`); bản di động để mặc định | Đo curl 28/12/2026: `google.com/?hl=vi` desktop mặc định ra trang cũ 95 KB (`class="lsb"`), thêm `Safari/605.1.15 IphoneDeX/1.0` ra trang mới 230 KB (không còn `lsb`), YouTube/Facebook/Bing/VnExpress/Shopee đều 200; bản di động mặc định đã 239 KB. Không đặt `applicationNameForUserAgent` để `accounts.google.com` luôn nhận đúng UA mặc định thật từ WebKit | `Version/27.0 Safari/605.1.15 IphoneDeX/1.0` (Facebook trả HTTP 400); `customUserAgent` ở file khác hoặc giả danh trình duyệt khác (`Chrome/`, `Firefox/`, `Edg/`, `OPR/`) |
| 16 | Không nới `http` | An toàn mặc định của iOS | `NSAllowsArbitraryLoadsInWebContent` |
| 17 | Giao diện theo bố cục macOS, tỉ lệ `u = min(rộng / 1440, cao / 810) × cỡ giao diện` người dùng chọn, vì iOS không cho biết màn hình bao nhiêu inch | Chữ 13 pt thành khoảng 17 px ở 1080p, đọc được từ xa | Taskbar kiểu Windows 48 pt trong `areas/loi-giao-dien.md` |
| 18 | Kính dùng `UIGlassEffect` (iOS 26+), nét dùng SF Symbols, chữ dùng font hệ thống | Đúng thứ macOS 27 dùng, có sẵn | Tự vẽ kính. Đưa ảnh, icon, hình nền của Apple vào repo |
| 19 | Phím tắt US3 thử với web và thanh địa chỉ, thử lại với Ghi chú ở US4 | Ghi chú thuộc US4 | Dời Ghi chú lên |
| 20 | Không cài Swift trên máy người dùng | Job Linux của CI đủ nhanh | Tải 2,1 GB |
| 21 | Thử bằng hub Ugreen loại HDMI 4K 60 Hz, ra màn hình qua HDMI | Người dùng chọn ngày 2026-12-27. Chưa biết mẫu cụ thể, chưa thử thật. Kiểm trước khi có app: cắm vào, màn hình phải hiện giống iPhone | Acer UC503: chỉ 4K 30 Hz. Cáp USB-C cắm thẳng: để dành khi hub không lên hình |
| 22 | Giữ danh sách 10 trang thử chung | Người dùng chưa có việc dùng cụ thể | Chọn theo thói quen của người dùng |

Người dùng giao quyết định 10 và 14 cho giám đốc ngày 2026-12-27; giữ nguyên cả hai.

## Phải thử trên máy

Xếp theo mức có thể làm đổi hướng đi.

| Điều chưa biết | Thử ở | Nếu không được |
|---|---|---|
| Google có cho đăng nhập không | T013 | Dừng, hỏi người dùng |
| `.ipa` không ký cài được lên iPhone 15 | T008 | Sửa cách đóng gói |
| Desktop riêng hiện trên màn hình rời | T021 | Dừng, bàn lại |
| Trang giữ focus khi iPhone giữ bàn phím | T021 | Script tự phát `focus`, tự vẽ dấu nháy; vẫn hỏng thì dừng |
| Telex của iOS sửa chữ kiểu nào | T021 | Luồng gửi phần thay đổi đúng với cả hai kiểu |
| Kính có vẽ đúng trên màn hình rời | T021 | `UIBlurEffect` |
| Độ trễ con trỏ | T031 | Sửa tối đa 2 vòng |
| Hub có ra 60 Hz ở độ phân giải của màn hình (iPhone 15 xuất tối đa 60 Hz) | T021 | Đo lại ở 1080p trước khi sửa code |
| Chuột còn gửi dịch chuyển khi con trỏ iOS chạm mép | T043 | FR-014 không đạt bằng API công khai, báo người dùng |
| 6 trang web có vừa bộ nhớ | T041 | Hạ con số |
