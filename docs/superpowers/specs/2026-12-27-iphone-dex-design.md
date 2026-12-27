# iPhone DeX: bản thiết kế

Ngày: 2026-12-27. Trạng thái: chờ duyệt.

Ký hiệu: **[Bạn]** là điều người dùng đã nói. **[Đề xuất]** là lựa chọn của Claude, sửa được.

## 1. Mục đích

- [Bạn] Trải nghiệm kiểu Samsung DeX cho iPhone, dùng với màn hình rời.
- [Bạn] Thiết bị: iPhone 15, iOS 27. Máy phát triển: Windows 11, không có Mac.
- [Đề xuất] Nhu cầu chính là lướt web nhiều cửa sổ, xem video, đọc và ghi chép. Người dùng chưa mô tả một buổi dùng cụ thể.
- [Đề xuất] Dùng cá nhân, cài bằng Sideloadly, chưa đưa lên App Store.

## 2. Phạm vi

**Mục tiêu**
- Cắm màn hình là hiện desktop có taskbar, cửa sổ kéo và đổi cỡ được, con trỏ.
- iPhone làm touchpad và bàn phím. Dùng thêm được chuột, bàn phím Bluetooth.
- Có trình duyệt, file, ghi chú, trình xem PDF/ảnh/video.

**Không làm**
- Chạy app iOS khác trong cửa sổ, hiện thông báo của app khác: iOS không cho phép.
- iPad, iOS 26 trở xuống, điều khiển PC từ xa, đồng bộ đám mây, tài khoản, quảng cáo.

**Coi là thất bại nếu**
- Con trỏ trễ thấy rõ, hoặc nhấp trượt trên các trang hay dùng.
- Rút cáp làm mất cửa sổ hoặc ghi chú.

## 3. Các hướng đã cân nhắc

| Hướng | Được | Mất |
|---|---|---|
| **A. App desktop riêng bằng Swift (đã chọn)** | Giống DeX nhất, không cần PC | Chỉ chạy web và công cụ tự làm |
| B. Điều khiển PC Windows từ xa | Có phần mềm Windows thật | PC luôn bật, phụ thuộc mạng, Moonlight đã làm tốt |
| C. Cả desktop là một trang web | Viết nhanh, test được trên Windows | Nhiều trang chặn nhúng iframe nên trình duyệt gần như vô dụng |

Đã có app cùng loại (XeOS, ProDocktive, PXS), nên ý tưởng khả thi, nhưng cũng nên dùng thử để biết mình muốn khác ở đâu.

## 4. Giao diện

Màn hình rời:

```
┌──────────────────────────────────────────────────┐
│  ┌─ YouTube ───────── _ □ ✕ ┐                    │
│  │ ← → ⟳  youtube.com       │  ┌─ Ghi chú ─ _□✕┐ │
│  │                          │  │ Việc hôm nay  │ │
│  │         (trang web)      │  │ - ...         │ │
│  │                       ➤  │  └───────────────┘ │
│  └──────────────────────────┘                    │
├──────────────────────────────────────────────────┤
│ ⊞  Web  File  Ghi chú  │ YouTube │      85%  9:41 │
└──────────────────────────────────────────────────┘
```

iPhone:

```
┌───────────────┐
│ Đã nối 1080p  │
│               │
│   touchpad    │   1 ngón: di chuột, chạm: nhấp
│               │   2 ngón: cuộn, chạm 2 ngón: nhấp phải
│               │   chạm rồi giữ và kéo: kéo thả
├───────────────┤
│ ⌨  Esc Tab ⌘  │
└───────────────┘
```

Khi chưa cắm màn hình, iPhone hiện hướng dẫn kết nối.
Màn hình iPhone không tự khóa khi đang nối.

## 5. Cấu trúc

| Phần | Việc | Phụ thuộc |
|---|---|---|
| `DesktopCore` (Swift package) | Vị trí, thứ tự, thu nhỏ, bám cạnh cửa sổ; vị trí con trỏ và gia tốc; lưu/khôi phục bố cục | Không dùng UIKit |
| `ExternalDisplay` | Đăng ký màn hình ngoài, tạo cửa sổ hệ thống trên đó | UIKit |
| `DesktopUI` | Vẽ desktop, taskbar, khung cửa sổ, con trỏ | DesktopCore, UIKit |
| `Input` | Touchpad, chuột, bàn phím, quy về một kiểu sự kiện chung | UIKit, GameController |
| `Apps` | Trình duyệt, File, Ghi chú, Xem file | WebKit, PDFKit, AVKit |

Luồng xử lý: `Input` → `DesktopCore` (di con trỏ, chọn cửa sổ) → `DesktopUI` hoặc trang web.

### Màn hình ngoài
- Dùng `UISceneAccessory.externalNonInteractive(sceneConfiguration:)` và `registerSceneAccessory(_:)`, giữ lại đối tượng đăng ký.
- Trạng thái desktop thuộc về app, không thuộc màn hình ngoài, nên rút cáp rồi cắm lại vẫn còn cửa sổ.

### Con trỏ và cú nhấp
Màn hình ngoài không nhận chạm, nên app tự xử lý:
- **Giao diện của mình:** `hitTest` tại vị trí con trỏ rồi `sendActions` trên nút tìm được.
- **Trang web:** script trong trang nhận tọa độ, tìm phần tử và phát chuỗi pointer/mouse/click, xử lý cuộn, focus và nhập chữ. Script nạp vào mọi frame để hỗ trợ iframe khác tên miền.
- Sự kiện này có `isTrusted = false`, nên một số trang (captcha, đăng nhập, thanh toán) có thể từ chối. Khi đó có nút **"Mở trên iPhone"**: đưa đúng trang đó về màn hình iPhone để chạm thật, xong trả lại desktop.

### Chuột và bàn phím Bluetooth
- `GCMouse` cho độ dịch chuyển, nút và cuộn. `GCKeyboard` hoặc `pressesBegan` cho phím.
- Theo mô tả của app PXS, chuột cần bật AssistiveTouch một lần. Phải kiểm tra trên máy thật.

### Đăng nhập Google (bắt buộc, chưa chắc làm được)
- Google chặn đăng nhập OAuth trong trình duyệt nhúng và nêu tên WKWebView. Chưa rõ chính sách này áp dụng thế nào với app là trình duyệt đầy đủ; phải thử trên máy thật.
- Thử theo thứ tự: (1) WKWebView với chế độ desktop và kho cookie lưu lâu dài; (2) khai báo app là trình duyệt tương thích Safari qua API công khai `applicationNameForUserAgent`. Không giả danh Chrome hay sản phẩm khác, vì trái chính sách Google và có thể khiến tài khoản bị cảnh báo.
- Passkey trong WKWebView cần quyền Apple cấp riêng, nên dùng mật khẩu và xác minh 2 bước.
- Nếu cả hai cách bị chặn: dừng và hỏi người dùng. Lựa chọn khi đó là mở dịch vụ Google trên màn hình iPhone bằng SFSafariViewController, hoặc hướng B (dùng trình duyệt của PC từ xa).

### Dữ liệu và lỗi
- Ghi chú là file `.txt` trong thư mục Documents, lưu ngay khi sửa, ghi kiểu nguyên tử. Bố cục là một file JSON, hỏng thì mở desktop trống và không đụng tới ghi chú.
- Trang web bị hệ thống tắt vì thiếu bộ nhớ: hiện nút tải lại trong cửa sổ.
- Giới hạn 6 cửa sổ web hoạt động cùng lúc; con số chỉnh lại sau khi đo trên iPhone 15.

### Bảo mật
- Trang web chỉ gửi được cho app các thông điệp đã định nghĩa và kiểm tra; script chạy trong content world riêng.
- Không ghi log phím gõ hay địa chỉ trang. Không thu thập dữ liệu.
- Repo là public: không commit Apple ID, chứng chỉ, file ký.

## 6. Build, test, cài đặt

- Dự án mô tả bằng `project.yml`, XcodeGen sinh project trên máy build.
- GitHub Actions, runner `xcode-27`, ghim Xcode 27.2. Các việc chạy song song:
  1. test `DesktopCore`;
  2. test app trên simulator, gồm test script nhấp trong WKWebView thật với trang mẫu;
  3. build bản cho iPhone không ký, đóng gói `.ipa`.
- Chỉ giao `.ipa` khi mọi test đạt.
- Cài: tải `.ipa`, dùng Sideloadly với Apple ID, bật Developer Mode, tin cậy chứng chỉ. Apple ID miễn phí phải ký lại sau 7 ngày.
- Không tự động test được: màn hình rời, độ trễ, chuột thật. Mỗi giai đoạn có danh sách kiểm tra tay trên iPhone.

## 7. Các giai đoạn

| # | Làm gì | Đạt khi |
|---|---|---|
| 0 | Thử nghiệm: desktop trống, con trỏ, một trang web, touchpad | Trên iPhone 15: hiện đúng màn hình rời, con trỏ mượt; nhấp, cuộn, gõ được trên Google, YouTube, Wikipedia; đăng nhập được tài khoản Google |
| 1 | Cửa sổ và taskbar | Kéo, đổi cỡ, thu nhỏ, phóng to, bám cạnh; rút cáp cắm lại không mất cửa sổ |
| 2 | Nhập liệu đầy đủ | Cử chỉ touchpad, gõ tiếng Việt, chuột và bàn phím Bluetooth |
| 3 | Ứng dụng | Trình duyệt nhiều tab, File, Ghi chú, xem PDF/ảnh/video |
| 4 | Hoàn thiện | Khôi phục bố cục, hình nền, phím tắt, chế độ tối |

Giai đoạn 0 là điểm quyết định. Nếu nhấp trên web không đủ dùng thì dừng lại bàn tiếp, chưa làm giai đoạn 1.
Mỗi giai đoạn sau có kế hoạch riêng, viết khi giai đoạn trước đã đạt.

## 8. Điều chưa kiểm chứng

| Điều | Kiểm tra ở |
|---|---|
| iPhone 15 cho app vẽ riêng lên màn hình rời qua API iOS 27 | Giai đoạn 0 |
| Sự kiện do script tạo đủ dùng trên các trang phổ biến | Giai đoạn 0 |
| Video phát được khi nhấp bằng script | Giai đoạn 0 |
| Đăng nhập tài khoản Google trong app | Giai đoạn 0 |
| `.ipa` không ký từ `xcode-27` cài được qua Sideloadly | Giai đoạn 0 |
| `GCMouse` hoạt động trên iPhone khi đang nối màn hình | Giai đoạn 2 |

## 9. Để người làm tự quyết

Màu sắc, biểu tượng, đường cong gia tốc, tên lớp, cách chia file trong từng phần.

## Nguồn

- https://developer.apple.com/documentation/uikit/presenting-content-on-a-connected-display.md
- https://developer.apple.com/documentation/gamecontroller/gcmouseinput.md
- https://github.com/actions/runner-images/blob/main/images/macos/xcode-27-arm64-Readme.md
- https://sideloadly.io/
- https://apps.apple.com/us/app/pxs-external-screen-desktop/id6756102352
