# Kiểm nhanh

| Việc | Cách chạy | Đạt khi |
|---|---|---|
| Kiểm tài liệu kế hoạch | `python tests/test_ke_hoach.py` | `OK` |
| Test lõi | Job `core` của CI, hoặc `swift test --package-path DesktopCore` nếu máy có Swift | Mọi test đạt |
| Test app | Job `ios` trên runner `xcode-27` | Mọi test đạt, không bỏ qua |
| Lấy app | Tải `IphoneDex.ipa` từ lần chạy có cả hai job `core` và `ios` xanh | Đúng commit, có SHA-256 |
| Cài | `docs/cai-dat-iphone.md` (T006) | App mở được |

Bài thử trên iPhone 15, theo thứ tự:

1. **Vòng 1**: B1, B2 trong `areas/kiem-thu-bao-mat.md` mục 3. Cần tài khoản Google phụ có xác minh 2 bước. Khoảng nửa giờ.
2. **Vòng 2**: B3 đến B11, cùng mục. Cần hub USB-C Ugreen có cổng HDMI, cáp HDMI (cắm vào phải thấy màn hình hiện giống iPhone trước đã), một điện thoại khác để quay chậm.
3. Mỗi story sau: phần "Independent Test" của `spec.md`.

Kết quả ghi vào `ket-qua/`, không ghi email, tên người hay số máy.
