# Giao diện desktop

Bố cục theo macOS 27, đo từ ảnh chụp thật và bản mẫu bấm được. Mọi số nhân với `u = min(rộng / 1440, cao / 810) × cỡ giao diện` (Lớn 1,2; Vừa 1; Nhỏ 0,85; Nhỏ nhất 0,7). `WKWebView.pageZoom` cũng bằng `u`.

| Phần | Số đo |
|---|---|
| Thanh menu | Cao 29, trong suốt, chữ 13 trắng (dải trên của hình nền luôn đủ sẫm); trái: biểu tượng của app mình, tên app đậm, menu; phải: pin, giờ `CN 27 thg 12  09:41` |
| Mặt desktop | Dưới mọi cửa sổ: lịch tháng 164×164 cách mép trái 16; thư mục Tải về, Ghi chú ở mép phải, nhấp đúp để mở |
| Cửa sổ | Bo góc 18, viền mảnh, bóng nhẹ; app nào mở ra cũng phóng to: sát hai mép, từ dưới thanh menu tới tận đáy, không bo góc, không viền. Thu lại (nút xanh, nhấp đúp hoặc kéo thanh tiêu đề) thì còn 1040×680 (web), 800×510 (file), 960×560 (ghi chú), 860×620 (xem file), 760×540 (cài đặt), so le 28, và được nhớ cho lần sau. Cửa sổ lưu từ bản cũ được phóng to một lần khi mở bản mới |
| Nội dung khi phóng to | Cột Cài đặt rộng tối đa 640, dòng chữ Ghi chú tối đa 760, đều nằm giữa; lưới File tự thêm cột; trang PDF dọc rộng tối đa 900 |
| Thanh công cụ cửa sổ | Cao 52, là vùng nắm kéo; chữ tiêu đề 15 đậm vừa |
| Ba nút | Trái, cách mép 19; tròn 14, cách nhau 9: đóng, thu nhỏ, phóng to. Vùng nhấp tối thiểu 24. Cửa sổ không dùng thì nút xám |
| Nhóm nút trên thanh | Viên bo tròn cao 36, viền mảnh, mỗi nút rộng 38 |
| Thanh bên | Rộng 158 (file), 184 (ảnh); mục cao 32, bo 8 |
| Dock | Cách đáy 5, cao bằng cỡ hình + 17, bo 20; hình 50, cách nhau 8; chấm 4 dưới app đang mở; rê thì phóng tối đa 1,45 lần trong bán kính 120. Cửa sổ đang dùng phóng to thì Dock tự ẩn, con trỏ chạm đáy thì hiện đè lên cửa sổ |
| Mép đổi cỡ | Dải 8 quanh cửa sổ, góc 16 |
| Bám cạnh | Con trỏ cách mép trái, phải ≤ 10: nửa màn hình; chạm thanh menu: phóng to. Có khung xem trước |
| Con trỏ | 24, đen viền trắng |

| Màu | Sáng | Tối |
|---|---|---|
| Chữ / chữ phụ | `#1d1d1f` / `#808080` | `#ececee` / `#9a9a9f` |
| Cửa sổ / thanh bên | `#ffffff` / `#ededec` | `#1f1f21` / `#2b2b2e` |
| Mục đang chọn | `#d7d6d5` | `#47474b` |
| Màu nhấn | `#0070f5` | `#0a7bff` |

- **Kính:** `UIGlassEffect` cho Dock, menu, ô tìm nhanh, nhóm nút. "Giảm độ trong suốt" bật thì dùng nền đặc.
- **Hình:** SF Symbols cho nét. Biểu tượng app tự vẽ, nguồn SVG ở `docs/bieu-tuong`, ảnh 512 trong `App/Assets.xcassets`. Trang ghim hiện logo thật trên nền trắng, tải lúc chạy từ chính trang đó, không kèm cookie, giữ trong Caches; chưa tải được thì hiện SF Symbol. Repo không chứa biểu tượng của Apple hay logo của ai.
- **Tên:** Trình duyệt, File, Ghi chú, Xem file, Cài đặt. Không dùng tên Finder, Safari.
- **Menu:** chỉ có lệnh chạy được: đóng, thu nhỏ, phóng to, chia trái/phải, danh sách cửa sổ, chép, dán. Không có mục mờ để trưng.
- **Trợ năng:** nút có nhãn tiếng Việt; tương phản chữ ≥ 4,5:1, chữ phụ sáng `#808080` chỉ dùng cho nhãn không quan trọng, còn lại `#6b6b6b`; tôn trọng "Giảm chuyển động".
- **Màn iPhone khi chưa cắm màn hình:** thanh tab dưới của iOS với Trang chủ (ô tìm kiếm, trang hay dùng, đăng nhập Google, cách nối màn hình), File, Ghi chú, Cài đặt; thành phần chuẩn của iOS, chạm trực tiếp.
- **Màn iPhone khi đã cắm:** touchpad ở trên; hàng nút `⌨`, `Esc`, `Tab`, "Mở trên iPhone" cao tối thiểu 44 ở dưới; khi gõ vào web luôn hiện tên miền.
