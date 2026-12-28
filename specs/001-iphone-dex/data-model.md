# Mô hình dữ liệu

Tất cả nằm trong `DesktopCore`, dùng `CGPoint`, `CGSize`, `CGRect`. Đơn vị là point của màn hình rời; số đo giao diện nhân với `u` (xem `contracts/ui.md`).

## DesktopWindow

| Trường | Kiểu | Ràng buộc |
|---|---|---|
| `id` | `UUID` | Duy nhất |
| `kind` | `web, notes, files, viewer, settings` | Không đổi sau khi tạo |
| `title` | `String` | |
| `contentRef` | `String?` | URL (`web`) hoặc đường dẫn tương đối trong `Documents`. Không ghi log |
| `frame`, `restoreFrame` | `CGRect` | Rộng ≥ 320·u, cao ≥ 240·u, trừ khi `workArea` nhỏ hơn |
| `presentation` | `normal, minimized, maximized, snappedLeft, snappedRight` | |
| `preMinimizeState` | như trên | Khác `minimized` |

```text
normal ⇄ maximized ⇄ snappedLeft/Right     vào trạng thái bám: giữ restoreFrame gốc
   └────────── bất kỳ ⇄ minimized          mở lại: về preMinimizeState, lên trên cùng
```

## DesktopState

| Trường | Kiểu | Ràng buộc |
|---|---|---|
| `screenSize` | `CGSize` | > 0; giá trị khác bị bỏ qua |
| `topInset`, `bottomInset` | `CGFloat` | US1: 0. Từ US2: 29·u và (cỡ Dock + 39)·u; Dock tự ẩn thì đáy là 0 |
| `windows` | `[DesktopWindow]` | Thứ tự là lớp, cuối mảng nằm trên cùng |
| `activeWindowID` | `UUID?` | Cửa sổ không thu nhỏ trên cùng, hoặc `nil` |
| `cursor` | vị trí, độ nhạy | Vị trí luôn trong màn hình; độ nhạy 0,4 đến 2,5 |
| `drag` | nội bộ | Không lưu |

Số trang web đang sống do `WebTab.liveCount` đếm: tối đa 6, gồm tab, popup và cửa sổ thu nhỏ.

`workArea` là màn hình trừ hai lề. Cửa sổ bám cạnh lấp nửa `workArea`; cửa sổ phóng to lấp `maximizedArea`, từ dưới thanh menu tới tận đáy màn hình.

## DesktopLayout (JSON, `Application Support/desktop-layout.json`)

| Trường | Kiểu | Ràng buộc |
|---|---|---|
| `schemaVersion` | `Int` | `2`. Đọc `1` (tới bản 36) thì phóng to mọi cửa sổ một lần, `restoreFrame` là khung cũ, rồi ghi lại thành `2`. Số khác thì coi như hỏng |
| `screenSize` | `CGSize` | Cỡ màn hình lúc lưu |
| `windows` | như trên | Quá 6 cửa sổ web: giữ 6 cửa sổ trên cùng |
| `preferences` | `DesktopPreferences` | |

Đọc hỏng: đổi tên file thành `desktop-layout.bad.json`, mở desktop trống, không chạm `Documents`.

## DesktopPreferences

| Trường | Kiểu | Ràng buộc |
|---|---|---|
| `wallpaperID` | `String` | Có trong danh sách; không thì hình đầu tiên |
| `colorScheme` | `system, light, dark` | |
| `cursorSensitivity` | `Double` | 0,4 đến 2,5 |
| `dockIconSize` | `Double` | 32 đến 58, mặc định 50 |
| `scale` | `Double` | 0,7 đến 1,2, mặc định 1; file bản cũ không có thì là 1 |
| `dockAutoHide`, `dockMagnify` | `Bool` | Mặc định `false`, `true` |

## Ghi chú

File `.txt` UTF-8 trong `Documents/Ghi chú`; tên file là tên ghi chú (chưa đặt thì lấy dòng đầu, một lần), lần sửa cuối là ngày của file. Ghi nguyên tử, chậm nhất 1 giây sau khi sửa và khi app vào nền. File không đọc được dạng UTF-8 thì chỉ xem, không ghi.
