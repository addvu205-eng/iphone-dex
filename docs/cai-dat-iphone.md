# Cài app lên iPhone 15 từ máy Windows

Cần: iPhone 15 (iOS 27), dây cáp nối máy tính, file `IphoneDex.ipa`, một Apple ID. Nên dùng **Apple ID phụ**, vì bạn phải nhập nó vào Sideloadly, một phần mềm bên thứ ba. Đừng gửi mật khẩu hay mã xác minh cho ai, kể cả người làm app này.

## iPhone nào dùng được

App cần **iOS 27 trở lên**, tức iPhone 11 trở lên và iPhone SE đời 2, 3. Không có bản cho iPad.

| iPhone | Ra desktop trên màn hình rời |
|---|---|
| 15, 16, 17 (cả Plus, Pro, Pro Max), 18 Pro, 18 Pro Max, Duo | Được, qua USB-C hoặc hub HDMI |
| 16e, 17e | Không, cổng USB-C không xuất hình |
| Air | Nhiều khả năng không: [thông số của Apple](https://www.apple.com/iphone-air/specs/) chỉ ghi sạc và USB 2 |
| 11 đến 14, SE đời 2 và 3 | Cần đầu chuyển Lightning sang HDMI của Apple, tối đa 1080p; chưa thử |

Theo [Apple](https://support.apple.com/en-us/105099), chưa thử trên máy thật. Máy ảo đã chạy: iPhone 17, iPhone SE đời 3, iPhone Duo.

## Chuẩn bị (chỉ làm một lần)

1. Máy có iTunes hoặc iCloud cài từ Microsoft Store thì gỡ đi. Bản đó không dùng được với Sideloadly.
2. Vào [sideloadly.io](https://sideloadly.io/), tải và cài ba thứ theo link trên trang: **iTunes bản web**, **iCloud bản web**, **Sideloadly** (Windows 64-bit).
3. Khởi động lại máy tính.
4. Cắm iPhone vào máy tính, mở khóa, mở iTunes. iPhone hỏi thì bấm **Tin cậy** và nhập mật mã.

## Cài app

1. Mở Sideloadly. Tên iPhone phải hiện ở ô thiết bị.
2. Kéo `IphoneDex.ipa` vào cửa sổ Sideloadly.
3. Nhập Apple ID, bấm **Start**. Nhập mật khẩu và mã xác minh khi được hỏi.
4. Chờ tới chữ **Done**.

## Mở app lần đầu (chỉ làm một lần)

1. iPhone: **Cài đặt → Quyền riêng tư & Bảo mật → Chế độ nhà phát triển**, bật lên. Máy khởi động lại, mở khóa rồi xác nhận bật. Mục này chỉ hiện sau khi đã cài app ở trên.
2. **Cài đặt → Cài đặt chung → VPN & Quản lý thiết bị**, bấm vào Apple ID vừa dùng, bấm **Tin cậy**.
3. Mở **iPhone DeX**.

## Dùng app

1. **Đăng nhập Google trước, ngay trên iPhone.** Mở app khi chưa cắm màn hình, bấm "Đăng nhập Google trên iPhone", chạm và gõ như bình thường, xong bấm "Xong". Google báo lỗi thì dừng, chụp màn hình gửi lại, đừng thử quá 2 lần.
2. Chưa cắm màn hình thì dùng ngay trên iPhone: tìm và mở trang web, xem file, viết ghi chú, đổi cài đặt. Mọi thứ dùng chung với desktop.
3. Cắm hub vào iPhone, nối HDMI sang màn hình. Desktop tự hiện, iPhone thành touchpad; đang xem trang nào thì trang đó mở lại từ địa chỉ của nó trên màn hình rời.

Màn hình dùng được: màn rời 21 đến 34 inch, màn di động 12 đến 18 inch, TV, miễn là có cổng HDMI vào. Chữ to hay nhỏ quá thì đổi ở **Cài đặt → Cỡ giao diện**. Laptop thường **không** làm màn hình cho iPhone được: cổng HDMI của hầu hết laptop chỉ xuất hình ra.

| Muốn | Làm trên iPhone |
|---|---|
| Di con trỏ, nhấp | Một ngón di, chạm một cái |
| Nhấp phải | Chạm hai ngón |
| Cuộn | Hai ngón vuốt |
| Kéo cửa sổ, bôi đen chữ | Chạm một cái rồi chạm lại và giữ kéo ngay |
| Chia đôi màn hình | Kéo cửa sổ sát mép trái hoặc phải |
| Gõ chữ | Nhấp vào ô trên màn hình, bàn phím tự hiện; nút `⌨` ẩn hoặc hiện lại |
| Trang không chịu nhận con trỏ | "Mở trên iPhone", chạm trực tiếp, xong bấm "Xong" |

Bàn phím rời: `⌘K` tìm nhanh, `⌥Tab` đổi cửa sổ, `⌘W` đóng, `⌘M` thu nhỏ, `⌘T` tab mới, `⌘L` thanh địa chỉ, `⌘R` tải lại, `⌘N` cửa sổ hoặc ghi chú mới, `⌘,` cài đặt.

### Nối chuột Bluetooth

iPhone chỉ nhận chuột khi bật **AssistiveTouch**. Ghép chuột trong mục Bluetooth thôi thì chưa đủ.

1. Bật chuột, giữ nút ghép đôi (thường ở mặt dưới) tới khi đèn nháy.
2. Trong app, bấm **Cách nối chuột Bluetooth** (dưới touchpad), hoặc **Cài đặt → Cách nối chuột** khi chưa cắm màn hình, rồi bấm **Mở Cài đặt**. Tự tìm thì vào **Cài đặt → Trợ năng → Cảm ứng → AssistiveTouch** của iPhone.
3. Bật công tắc **AssistiveTouch**.
4. Cũng ở trang đó, chạm **Thiết bị → Thiết bị Bluetooth**, chọn tên chuột.
5. Di chuột, thấy một chấm tròn chạy theo trên iPhone là được. Quay lại **iPhone DeX**.

Chuột cắm dây hoặc USB qua hub: chỉ cần bước 3.

| Thấy gì | Làm gì |
|---|---|
| Không thấy tên chuột | Tắt Bluetooth trên máy tính từng dùng chuột đó, rồi làm lại bước 1. Nhiều người dùng báo Magic Mouse của Apple không ghép được với iPhone |
| Có chấm tròn trên iPhone nhưng con trỏ trên màn hình rời đứng yên | Vuốt tắt hẳn app rồi mở lại; vẫn vậy thì chụp **Cài đặt → Con trỏ và chuột** trong desktop gửi lại |
| Nhấp phải lại hiện menu của AssistiveTouch | Trang AssistiveTouch → **Thiết bị** → tên chuột, đổi việc của nút phải |

Chưa cắm màn hình rời thì chuột điều khiển ngay iPhone, chấm tròn thay cho ngón tay. Đang bấm "Mở trên iPhone" cũng vậy, bấm "Xong" thì chuột về lại màn hình rời.

File tải về và ghi chú nằm trong app Tệp của iPhone, mục **Trên iPhone → iPhone DeX**.

## Cập nhật bản mới

Khi có file `IphoneDex.ipa` bản mới, bạn **cài đè** lên bản cũ:

1. **Đừng xóa app cũ** trên iPhone. Xóa app là mất ghi chú, phiên đăng nhập và cài đặt.
2. Tải file `IphoneDex.ipa` bản mới về máy tính Windows.
3. Cắm iPhone vào máy tính, mở Sideloadly, làm lại đúng mục **Cài app** với **đúng Apple ID cũ** và giữ nguyên các tùy chọn mặc định (không đổi Bundle ID).
4. Chờ tới chữ **Done** rồi mở lại **iPhone DeX**. Không cần bật lại Chế độ nhà phát triển hay Tin cậy nếu vẫn dùng đúng Apple ID đó.

Theo [Sideloadly FAQ](https://sideloadly.io/faq), cài đè bằng cùng Apple ID và cùng Bundle ID sẽ giữ nguyên dữ liệu của app. *Chưa thử trực tiếp bước cài đè này trên iPhone 15 chạy iOS 27 — nên chép sao lưu ghi chú quan trọng từ app Tệp trước lần cập nhật đầu tiên.*

## Hết 7 ngày

Apple ID miễn phí chỉ cho app tự cài chạy **7 ngày**. Hết hạn, bấm vào app sẽ không mở được hoặc tự đóng ngay.

- **Gia hạn thủ công:** **đừng xóa app cũ**, cắm iPhone vào máy tính, mở Sideloadly và cài đè lại `IphoneDex.ipa` bằng **đúng Apple ID cũ** (giống mục **Cập nhật bản mới**).
- **Tự gia hạn (Automatic Refresh của Sideloadly):** theo [sideloadly.io](https://sideloadly.io/) và [Sideloadly FAQ](https://sideloadly.io/faq), Sideloadly có phần mềm chạy nền (Sideloadly Daemon, biểu tượng ở khay hệ thống Windows) tự ký lại app vài ngày một lần trước khi hết hạn:
  1. Lúc cài app trong Sideloadly, giữ bật tùy chọn tự gia hạn (**Automatic Refresh**, mặc định đã bật).
  2. Nếu muốn tự gia hạn qua Wi-Fi mà không cần cắm dây: cắm iPhone một lần, mở **iTunes → chọn iPhone → Tóm tắt (Summary) → đánh dấu "Sync with this iPhone over Wi-Fi" → Apply**.
  3. Để tự gia hạn chạy được: **máy tính Windows phải đang bật** (Sideloadly Daemon đang chạy nền), và iPhone **cùng mạng Wi-Fi** hoặc **đang cắm dây** vào máy tính.
  4. Khi bạn cài đè bản `IphoneDex.ipa` mới bằng cùng Apple ID và vẫn bật tự gia hạn, Sideloadly tự cập nhật lịch gia hạn sang bản mới.

*Chưa kiểm chứng tự gia hạn thực tế trên iPhone 15 với iOS 27. Nếu gần hết 7 ngày mà app chưa tự gia hạn (ví dụ máy tính tắt lâu hoặc Wi-Fi không thấy iPhone), cứ cắm dây và cài đè thủ công bằng cùng Apple ID.*

## Khi gặp lỗi

| Thấy gì | Làm gì |
|---|---|
| Sideloadly không thấy iPhone | Cài lại iTunes và iCloud bản web, khởi động lại máy tính, mở khóa iPhone và bấm Tin cậy, thử dây hoặc cổng khác |
| Lỗi có chữ `anisette` | Trong Advanced Options của Sideloadly, chọn Local Anisette, hoặc thử lại sau |
| `maximum number of installed apps` | Apple chỉ cho 3 app tự cài mỗi máy: gỡ bớt một app tự cài khác |
| `maximum App ID limit` | Chờ vài ngày rồi thử lại |
| `valid provisioning profile … not found` | Bật ngày giờ tự động trên cả máy tính và iPhone |
| App bấm vào không mở | Làm lại phần "Mở app lần đầu"; quá 7 ngày thì cài lại |

Lỗi khác: chụp màn hình, che Apple ID, rồi gửi lại.

Nguồn: [Apple: dùng chuột với AssistiveTouch](https://support.apple.com/vi-vn/guide/iphone/iph96b21954/27.0/ios/27.0), [Sideloadly](https://sideloadly.io/), [Sideloadly FAQ](https://sideloadly.io/faq), [Apple: Chế độ nhà phát triển](https://developer.apple.com/documentation/xcode/enabling-developer-mode-on-a-device). Chưa thử trên máy thật; kết quả ghi ở `specs/001-iphone-dex/ket-qua/`.
