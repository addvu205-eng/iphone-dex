# Học từ iDesk

Đọc ngày 2026-12-27, bản `81f6756` của https://github.com/Kryvanta/iDesk (Swift, desktop cho iPhone trên màn hình rời, đã phát hành 1.0.0).

**Giấy phép AGPL-3.0:** chỉ học cách làm, không chép code. Chép thì cả dự án này phải theo AGPL.

| Họ gặp | Mình làm |
|---|---|
| Vài adapter và TV báo 720×480 là độ phân giải ưa thích, desktop bé và mờ | Dưới 720 dòng thì chọn mode lớn nhất tới 1200 dòng, ưu tiên cùng tỉ lệ |
| Đổi mode sau khi có cửa sổ thì cửa sổ không tự đổi cỡ | Nghe `UIScreen.modeDidChangeNotification` rồi đặt lại khung cửa sổ |
| Trang thấy màn hình cảm ứng thì đưa bản điện thoại dù chuỗi nhận dạng là máy tính | Báo cho trang đúng thứ đang dùng: không cảm ứng, cỡ màn hình rời, có chuột. Không đụng trang đăng nhập Google |
| iPhone không có Fullscreen API cho phần tử; video tự mở trình phát trên iPhone | Tự làm Fullscreen API: phần tử phủ trang, cửa sổ phủ desktop |
| Chuột vừa nối có thể chưa có `mouseInput` | Thử lại vài lần |
| Chuột báo tới 1000 lần/giây | Cộng dồn, mỗi lượt main thread xử lý một lần; nút bấm thì xử lý phần dồn trước |
| Không biết trước iPhone có đưa chuột cho `GCMouse` không | Có màn đếm sự kiện để biết đường nào chạy; `GCMouse` chạy thì bỏ qua đường AssistiveTouch |
| Popup đăng nhập cần `window.opener` | Trả web view tạo từ đúng cấu hình WebKit đưa (đã có trong kế hoạch) |
| Con trỏ đổi hình bàn tay, chữ I | Thêm: trang trả kiểu con trỏ khi rê |
| Vuốt hai ngón có quán tính | Thêm quán tính cuộn, `Reduce Motion` thì tắt |

**Không theo:** API riêng tư của UIKit, chạy `.ipa` của app khác, phát hình qua mạng, chặn quảng cáo.

**Khác biệt có lợi cho mình:** từ iOS 27, app phải gọi `registerSceneAccessory` mới có màn hình riêng (tài liệu Apple). iDesk chưa có lời gọi này; mình đã có trong thiết kế.
