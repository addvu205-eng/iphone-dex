# Kế hoạch triển khai: iPhone DeX

**Nhánh**: `main` | **Ngày**: 2026-12-27 | **Đặc tả**: [spec.md](./spec.md)

Chi tiết từng phần nằm trong `areas/`. Khi file này, `research.md`, `data-model.md` hoặc `contracts/` nói khác `areas/`, **bốn tài liệu này thắng**.

## Tóm tắt

App iPhone viết bằng Swift, vẽ một desktop bố cục kiểu macOS lên màn hình rời qua `UISceneAccessory.externalNonInteractive`. iPhone làm touchpad và bàn phím. Trang web chạy trong `WKWebView`; một script trong content world riêng biến con trỏ thành cú nhấp, cuộn và chữ. Giai đoạn 0 chia hai vòng để biết sớm nhất Google có cho đăng nhập không.

## Bối cảnh kỹ thuật

- **Ngôn ngữ**: Swift 6; một file JavaScript (`page.js`) chạy trong trang web
- **Phụ thuộc**: chỉ framework của Apple (UIKit, WebKit, GameController, PDFKit, AVKit, QuickLook). Công cụ build: XcodeGen 2.49.1
- **Lưu trữ**: ghi chú `.txt` trong `Documents`; bố cục JSON trong `Application Support`; dữ liệu web trong `WKWebsiteDataStore.default()`
- **Kiểm thử**: Swift Testing/XCTest. `DesktopCore` trên Linux, app trên simulator, phần còn lại kiểm tay
- **Nền tảng**: iPhone, iOS 27 trở lên. Máy phát triển là Windows, không có Mac
- **Loại dự án**: app di động, một target app và một Swift package
- **Hiệu năng**: con trỏ phản hồi trong 100 ms (SC-003); desktop hiện trong 3 giây (SC-001)
- **Giới hạn**: 6 trang web sống; chạy 30 phút với 4 cửa sổ; chỉ API công khai
- **Quy mô**: một người dùng, một thiết bị

Không còn mục "cần làm rõ" nào chặn thiết kế. Những điều chỉ iPhone thật trả lời được nằm ở `research.md`, mục "Phải thử trên máy".

## Đối chiếu nguyên tắc dự án

| Nguyên tắc | Kết quả |
|---|---|
| I. Mỗi thay đổi một commit | Đạt. Mỗi task là một commit |
| II. Test đi cùng thay đổi | Đạt. Test nằm trong cùng task với code; phần không tự động được có task kiểm tay |
| III. Giải pháp nhỏ nhất | Đạt. Không thư viện ngoài, không protocol trừu tượng, một package |
| IV. Chứng minh rủi ro trước | Đạt. Vòng 1 thử Google, vòng 2 thử màn hình, focus và bàn phím; chưa đạt thì không sang US2 |
| V. Riêng tư | Đạt. Bảng đe dọa ở `areas/kiem-thu-bao-mat.md` mục 4; CI quét file cấm |

Kiểm lại sau thiết kế: vẫn đạt, không có vi phạm phải giải trình.

## Cấu trúc

```text
project.yml                  XcodeGen; không commit .xcodeproj
.github/workflows/ci.yml     3 job: core, app-test, ipa
scripts/quet-bao-mat.sh      quét file cấm và mã nguồn
DesktopCore/                 Swift thuần, chỉ import Foundation
  Sources/DesktopCore/       trạng thái desktop, con trỏ, bám cạnh, bố cục
  Sources/DesktopCore/Input/ kiểu sự kiện chung, cử chỉ touchpad
  Tests/DesktopCoreTests/
App/
  AppDelegate.swift, PhoneSceneDelegate.swift
  ExternalDisplay/           vòng đời màn hình ngoài
  DesktopUI/                 thanh menu, Dock, khung cửa sổ, con trỏ, tìm nhanh
  Phone/                     app chạm trên iPhone khi chưa cắm màn hình
  Input/                     màn iPhone, touchpad, bàn phím, chuột
  Apps/Browser|Files|Notes|Viewer|Settings/
AppTests/                    test simulator, TrangMau/*.html
docs/cai-dat-iphone.md       hướng dẫn cài
```

**Quyết định**: một app target, vì chỉ có một app. `DesktopCore` tách riêng để test trong vài giây trên Linux và để chặn việc lỡ phụ thuộc UIKit.

## Lộ trình

| Giai đoạn | Story | Kết quả giao | Cổng đi tiếp |
|---|---|---|---|
| Khung | — | CI xanh, `.ipa` cài được | App trống mở được trên iPhone 15 |
| 0, vòng 1 | US1 | Một trang web trên iPhone | Đăng nhập Google được, tắt mở lại vẫn còn |
| 0, vòng 2 | US1 | Desktop riêng, con trỏ, gõ tiếng Việt | Bảng "Đi tiếp hay dừng lại" của `areas/kiem-thu-bao-mat.md` mục 3 |
| 1 | US2 | Nhiều cửa sổ, thanh menu, Dock | SC-004 phần cửa sổ, SC-005 |
| 2 | US3 | Chuột, bàn phím Bluetooth | FR-014, FR-015 trên máy thật |
| 3 | US4 | Tab, tải file, File, Ghi chú, Xem file | SC-004 đủ ghi chú |
| 4 | US5 | Bố cục, hình nền, chế độ tối, tìm nhanh | SC-001 đến SC-007 đo lại |

Task của US3 đến US5 là khung; giai đoạn trước đạt thì chi tiết hóa lại theo kết quả đo.

## Phân công agent

Mỗi vai một workspace Orca, mức high. Chỉ sửa file thuộc phần mình.

| Vai | Loại | Sở hữu |
|---|---|---|
| **BUILD** | agy | `project.yml`, `.github/`, `.gitignore`, `docs/cai-dat-iphone.md`, `App/AppDelegate.swift`, `App/PhoneSceneDelegate.swift` |
| **LOI** (lõi, giao diện, app nhỏ) | agy | `DesktopCore/` trừ `Input/`, `App/DesktopUI/`, `App/Apps/` trừ `Browser/` |
| **NHAP** (màn hình, nhập liệu) | Claude | `App/ExternalDisplay/`, `App/Input/`, `DesktopCore/…/Input/` |
| **WEB** (trình duyệt) | Claude | `App/Apps/Browser/` |
| **KIEM** (kiểm thử, bảo mật) | Claude | `scripts/`, `AppTests/TrangMau/`, `AppTests/PhucVuTrangMau.swift`, `ket-qua/`; duyệt mọi thay đổi chạm bảng đe dọa |
| **Giám đốc** | phiên này | `specs/`, hợp đồng chung, ghép nhánh, giao `.ipa` |

2 agy và 3 Claude, đúng tỉ lệ 4-6. Người dùng làm các task kiểm tay.

## Theo dõi độ phức tạp

Không có vi phạm.
