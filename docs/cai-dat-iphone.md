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

## Cài lại mỗi 7 ngày

Apple ID miễn phí chỉ cho app chạy 7 ngày. Hết hạn thì làm lại phần "Cài app" với **cùng Apple ID**. **Đừng xóa app cũ**, xóa là mất đăng nhập và ghi chú.

Muốn máy tự gia hạn: cắm iPhone, trong iTunes bật "Sync with this iPhone over Wi-Fi". Khi máy tính đang bật, cùng Wi-Fi và iPhone sáng màn hình, Sideloadly sẽ tự ký lại.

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
