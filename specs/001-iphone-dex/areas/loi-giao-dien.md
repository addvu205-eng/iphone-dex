# Kế hoạch phần Lõi cửa sổ & Giao diện Desktop (`DesktopCore` + `DesktopUI`)

Phạm vi: US1 (Giai đoạn 0), US2 (Giai đoạn 1), US5 (Giai đoạn 4). Chỉ dùng Swift + API công khai iOS 27, không thư viện ngoài.

## 1. Mô hình dữ liệu `DesktopCore` (Swift thuần, chỉ `import Foundation`, không `UIKit`)

Dùng `Point(x: Double, y: Double)`, `Size(width: Double, height: Double)`, `Rect(x: Double, y: Double, width: Double, height: Double)` để build/test thuần Swift không phụ thuộc UIKit/CoreGraphics.

| Kiểu | Trường & kiểu | Ràng buộc |
|---|---|---|
| `DesktopWindow` | `id: UUID`, `kind: WindowKind` (`.web`, `.notes`, `.files`, `.viewer`), `title: String`, `contentRef: String?`, `frame: Rect`, `restoreFrame: Rect`, `presentation: WindowPresentation`, `preMinimizeState: WindowPresentation` | `id` duy nhất; `frame.size` và `restoreFrame.size >= 320×240` (trừ khi `workArea` nhỏ hơn); `preMinimizeState != .minimized`; không ghi log `contentRef` (FR-021). |
| `CursorState` | `position: Point`, `sensitivity: Double` | `position` luôn kẹp trong `[0, W] × [0, H]` (FR-003); `sensitivity` kẹp `[0.4, 2.5]` (mặc định `1.0`). |
| `DesktopState` | `screenSize: Size`, `taskbarHeight: Double`, `windows: [DesktopWindow]`, `activeWindowID: UUID?`, `cursor: CursorState`, `activeDrag: DragSession?` | `screenSize > 0×0`; `taskbarHeight >= 0` (`0` ở US1, `48` ở US2+); `workArea = Rect(0, 0, W, max(0, H - taskbarHeight))`; mảng `windows` là z-order (cuối = trên cùng); số `.web <= 6`; `activeWindowID` là `nil` hoặc cửa sổ không `.minimized` ở cuối nhóm đang hiện; `activeDrag` (`move` hoặc `resize(ResizeEdge)`) nội bộ, không lưu JSON. |
| `DesktopLayout` | `schemaVersion: Int`, `windows: [DesktopWindow]`, `activeWindowID: UUID?`, `preferences: DesktopPreferences` | `schemaVersion == 1`; `preferences` gồm `wallpaperID: String`, `colorScheme: ColorScheme` (`.system`, `.light`, `.dark`), `cursorSensitivity: Double`. JSON hỏng/sai phiên bản → desktop trống, không đụng thư mục Ghi chú. |

**Chuyển trạng thái `WindowPresentation` (`normal`, `minimized`, `maximized`, `snappedLeft`, `snappedRight`):**
- `normal` → `maximized` / `snappedLeft` / `snappedRight`: lưu `restoreFrame = frame`, tính `frame` theo `workArea`.
- Giữa `maximized` / `snappedLeft` / `snappedRight`: giữ nguyên `restoreFrame` gốc (không ghi đè), chỉ tính lại `frame` theo `workArea`.
- `maximized` / `snappedLeft` / `snappedRight` → `normal`: khôi phục `frame = clamped(restoreFrame)` (hoặc khi kéo thanh tiêu đề vượt `8pt`, giữ tỉ lệ ngang con trỏ).
- Bất kỳ (khác `minimized`) → `minimized`: lưu `preMinimizeState = presentation`; nếu đang active thì chuyển `activeWindowID` cho cửa sổ không thu nhỏ trên cùng kế tiếp (hoặc `nil`).
- `minimized` → khôi phục: trở về `preMinimizeState` (dùng `restoreFrame` đã kẹp nếu `normal`, hoặc tính lại theo `workArea` nếu `maximized`/`snapped*`), đưa lên cuối mảng và đặt `activeWindowID`. Gọi lặp cùng trạng thái là no-op.

## 2. Giao diện công khai của `DesktopCore` (không phần thân)

```swift
// === Kiểu lõi (US1 dùng tối thiểu; chú thích US2/US5 cho phần mở rộng) ===
public struct Point: Codable, Equatable, Sendable { public var x: Double; public var y: Double }
public struct Size: Codable, Equatable, Sendable { public var width: Double; public var height: Double }
public struct Rect: Codable, Equatable, Sendable { public var x, y, width, height: Double }
public enum WindowKind: String, Codable, Equatable, Sendable { case web, notes, files, viewer } // US1: .web
public enum WindowPresentation: String, Codable, Equatable, Sendable { case normal, minimized, maximized, snappedLeft, snappedRight } // US1: .normal
public enum DesktopError: Error, Equatable, Sendable { case webWindowLimitReached(max: Int) }
public struct CursorState: Equatable, Sendable { public var position: Point; public var sensitivity: Double }
public struct DesktopWindow: Codable, Equatable, Sendable {
    public let id: UUID; public let kind: WindowKind; public var title: String; public var contentRef: String?
    public var frame: Rect; public var restoreFrame: Rect; public var presentation: WindowPresentation; public var preMinimizeState: WindowPresentation
}
public enum ResizeEdge: Equatable, Sendable { case left, right, top, bottom, topLeft, topRight, bottomLeft, bottomRight } // US2
public enum SnapZone: Equatable, Sendable { case left, right, maximize } // US2
public enum HitTarget: Equatable, Sendable {
    case desktop                                         // US1
    case windowTitleBar(UUID)                            // US1 (nút trong tiêu đề do UIKit hitTest)
    case windowContent(UUID, localPoint: Point)          // US1
    case taskbar                                         // US2
    case windowResize(UUID, ResizeEdge)                  // US2
}
public struct DesktopState: Equatable, Sendable {
    public static let maxWebWindows: Int                 // 6
    public static let minWindowSize: Size                // 320x240
    public static let titleBarHeight: Double             // 44
    public var screenSize: Size; public var taskbarHeight: Double; public var workArea: Rect { get }
    public var windows: [DesktopWindow]; public var activeWindowID: UUID?; public var cursor: CursorState
    // === US1 (Giai đoạn 0: 1 cửa sổ web + con trỏ) ===
    public init(screenSize: Size, taskbarHeight: Double = 0)
    public mutating func moveCursor(delta: Point, dt: Double) -> Point
    public mutating func setCursorSensitivity(_ value: Double)
    public mutating func setScreenSize(_ newSize: Size)
    public mutating func openWindow(kind: WindowKind, title: String, contentRef: String?, frame: Rect? = nil) throws -> DesktopWindow
    public func hitTest(at point: Point) -> HitTarget
    // === US2 (Giai đoạn 1: nhiều cửa sổ, kéo, đổi cỡ, bám cạnh, taskbar) ===
    public mutating func focusWindow(id: UUID)
    public mutating func closeWindow(id: UUID)
    public mutating func setPresentation(_ presentation: WindowPresentation, for id: UUID)
    public mutating func toggleFromTaskbar(id: UUID)
    public mutating func cycleActiveWindow()             // hỗ trợ thêm phím tắt US3
    public mutating func updateWindowMeta(id: UUID, title: String?, contentRef: String?)
    public mutating func beginDragMove(windowID: UUID, at point: Point)
    public mutating func beginResize(windowID: UUID, edge: ResizeEdge, at point: Point)
    public mutating func updateDrag(to point: Point) -> SnapZone?
    public func snapRect(for zone: SnapZone) -> Rect
    public mutating func endDrag()
    public mutating func cancelActiveDrag()
    // === US5 (Giai đoạn 4: bố cục JSON & tùy chọn) ===
    public func makeLayout(preferences: DesktopPreferences) -> DesktopLayout
    public static func encodeLayout(_ layout: DesktopLayout) throws -> Data
    public static func decodeLayoutOrEmpty(from data: Data, screenSize: Size, taskbarHeight: Double = 48) -> (state: DesktopState, preferences: DesktopPreferences, didRecoverFromCorruption: Bool)
}
// === US5: kiểu bổ sung ===
public enum ColorScheme: String, Codable, Equatable, Sendable { case system, light, dark }
public struct DesktopPreferences: Codable, Equatable, Sendable { public var wallpaperID: String; public var colorScheme: ColorScheme; public var cursorSensitivity: Double }
public struct DesktopLayout: Codable, Equatable, Sendable { public var schemaVersion: Int; public var windows: [DesktopWindow]; public var activeWindowID: UUID?; public var preferences: DesktopPreferences }
```

## 3. `DesktopUI` (UIKit)

**Cây view và z-order trong `DesktopViewController` (1 `UIWindow` trên màn hình ngoài):**
1. `wallpaperView` (`UIImageView`, z=0): nền đơn sắc (US1) hoặc hình nền đã chọn (US5); áp `overrideUserInterfaceStyle` từ `ColorScheme`.
2. `windowsContainerView` (`UIView`, z=1): chứa các `DesktopWindowView` đúng thứ tự `DesktopState.windows` (subview cuối trên cùng). Mỗi `DesktopWindowView` gồm `titleBarView` (cao `44pt`, vùng nắm kéo di chuyển; các nút `36×36pt` cách mép tối thiểu `4pt`: `Mở trên iPhone` cho `.web`, và từ US2 thêm `_`, `□`, `✕`), viền active `2pt`, và `contentContainerView` nhúng `UIView` do `Apps` cấp. Không tạo 8 subview viền đổi cỡ: `DesktopCore.hitTest` tính trực tiếp dải `8pt` (`4pt` ngoài + `4pt` trong) và góc chữ L `16pt` (chỉ khi `.normal`), không chồng nút `titleBarView`.
3. `snapPreviewView` (`UIView`, z=2): khung bán trong suốt theo `DesktopState.snapRect(for:)`, ẩn lúc thường.
4. `taskbarView` (`DesktopTaskbarView`, z=3, cao `48pt`, ẩn ở US1): trái là nút app (`Web`, `File`, `Ghi chú`), giữa là `UIScrollView` + `UIStackView` nút cửa sổ mở (nổi bật active, làm mờ thu nhỏ), phải là pin (`UIDevice.current.isBatteryMonitoringEnabled = true`, `batteryLevel`) và giờ (`HH:mm`). Banner báo lỗi (vd. quá 6 web) gắn ngay trên taskbar, tự ẩn sau 3s.
5. `cursorView` (`CursorView`, z=4, `isUserInteractionEnabled = false`): luôn `bringSubviewToFront`, vẽ mũi tên `24×24pt` lõi đen viền trắng (nổi trên cả nền sáng/tối), hotspot `(0, 0)`.

**Điều phối nhấp:** `DesktopViewController` gọi `DesktopCore.hitTest(at: cursor.position)`:
- Trúng `.taskbar` hoặc `.windowTitleBar`: chuyển tọa độ cục bộ và gọi `UIView.hitTest(_:with:)`; nếu trúng `UIControl` thì gọi `sendActions(for: .touchUpInside)` (không trùng lặp hình học nút trong `DesktopCore`); nếu `.windowTitleBar` không trúng nút thì `focusWindow` + `beginDragMove`.
- Trúng `.windowResize`: `focusWindow` + `beginResize`. Khi kéo chỉ cập nhật `frame` cửa sổ đang kéo và `snapPreviewView`, không relayout toàn cây.
- Trúng `.windowContent`: `focusWindow` rồi chuyển tọa độ cục bộ cho `Apps` (web chạy script; UIKit tự viết gọi `hitTest` + `sendActions`).

**Sơ đồ desktop `1920×1080` (vùng làm việc `1920×1032`, đọc rõ ở 1.5–2m):**
```text
+-----------------------------------------------------------------------+ 0
|  +--- YouTube (44pt, chữ 16pt) ---- [iPhone] [_] [□] [✕] ---+         |
|  |  (nội dung app con; mặc định 1120x720, tối thiểu 320x240; |         |
|  |   dải đổi cỡ 8pt 4 cạnh, góc chữ L 16pt; nút cách mép 4pt)|         |
|  |                                                ➤ (24pt)   |         |
|  +-----------------------------------------------------------+         |
|                                               [Banner quá 6 web]       |
+-----------------------------------------------------------------------+ 1032
| [Web] [File] [Ghi chú] | [YouTube*] [Ghi chú] |          85%  09:41    | 48pt
+-----------------------------------------------------------------------+ 1080
```
- **Kích thước tối thiểu đọc từ xa:** chữ tiêu đề, taskbar, pin, giờ, cảnh báo `>= 16pt` (nhãn phụ `>= 14pt`); nút điều khiển `36×36pt` (vùng hit `40×40pt`); con trỏ `24×24pt`; viền active `2pt`.
- **Trợ năng:** mọi nút cửa sổ/taskbar/pin/giờ đặt `isAccessibilityElement = true`, `accessibilityLabel` tiếng Việt, `accessibilityTraits` (`.button`, `.selected`); Dynamic Type qua `UIFontMetrics` (cỡ sàn `16pt`, cắt đuôi không tràn); tương phản `>= 4.5:1` cả sáng/tối; tôn trọng `UIAccessibility.isReduceMotionEnabled` (tắt animation); phát `UIAccessibility.post(notification: .announcement, ...)` khi chạm giới hạn 6 web.

## 4. Quy tắc cốt lõi

- **Bám cạnh & đổi cỡ:** kéo thanh tiêu đề vào `x <= 16` → `.left` (`0,0,W/2,H_work`); `x >= W - 16` → `.right` (`W/2,0,W/2,H_work`); `y <= 12` (khi không trúng trái/phải) → `.maximize` (`0,0,W,H_work`). Thả tay mới chốt; kéo cửa sổ đang bám/phóng to vượt `8pt` sẽ tách về `.normal` theo `restoreFrame.size`, giữ tỉ lệ ngang con trỏ. Chỉ cho đổi cỡ khi `.normal`, kẹp kích thước trong `[min(320, W), W] × [min(240, H_work), H_work]`.
- **Giới hạn khi đổi màn hình (`setScreenSize`):** bỏ qua nếu `W <= 0` hoặc `H <= 0`; kẹp con trỏ vào `[0, W]×[0, H]`; tính lại `frame` cửa sổ `maximized`/`snapped*` theo `workArea` mới; thu nhỏ `restoreFrame` và `frame` của cửa sổ `normal` về `<= workArea` (giữ `>= 320×240` nếu `workArea` đủ) và kẹp trọn vào `[0, max(0, W - w)] × [0, max(0, H_work - h)]`. Khi kéo tay, luôn giữ `y` tiêu đề trong `[0, max(0, H_work - 44)]` và tối thiểu `80pt` bề ngang nằm trong màn hình.
- **Tối đa 6 cửa sổ web (FR-013):** đếm mọi cửa sổ `kind == .web` (gồm cả `.minimized` vì `WKWebView` vẫn giữ trong RAM). Đủ 6 thì `openWindow(.web)` ném `webWindowLimitReached(max: 6)`, không sửa `windows`, không tự đóng cửa sổ cũ; loại cửa sổ khác không tính vào hạn mức.
- **Gia tốc con trỏ:** bỏ qua nếu `delta` không hữu hạn (`NaN`/`Inf`). `dtClamped = min(max(dt, 0.004), 0.1)`, tốc độ `v = hypot(dx, dy) / dtClamped`. `v <= 200` → `gain = 0.85`; `v >= 1200` → `gain = 2.4`; ở giữa nội suy tuyến tính `0.85 → 2.4`. `position = clamped(position + delta * gain * sensitivity)` trong `[0, W]×[0, H]`. (`shortcut:` đường cong 3 đoạn tuyến tính, hiệu chỉnh hệ số sau khi thử trên iPhone 15.)

## 5. Danh sách test và ca biên

| Quy tắc | Ca test & ca biên (Đầu vào → Kết quả mong đợi) |
|---|---|
| Bám cạnh & đổi cỡ | Kéo tới `(16, 500)` → `.left`; `(17, 500)` → `nil`; `(1904, 500)` → `.right`; `(1903, 500)` → `nil`; `(500, 12)` → `.maximize`; `(500, 13)` → `nil`; góc `(10, 8)` → `.left` (ưu tiên cạnh ngang). Thả `.left` → `(0,0,960,1032)`, giữ `restoreFrame`; kéo lại `9pt` → về `.normal`, kích thước `restoreFrame`. Đổi cỡ nhỏ hơn `320×240` → kẹp `320×240`; đổi cỡ khi `.maximized` → bỏ qua. `cancelActiveDrag()` giữa lúc kéo → hủy drag, không snap. |
| Đổi màn hình | `1920×1080 → 1280×720`: cửa sổ `(1500,800,600,500)` → kẹp trọn trong `1280×672`; `.snappedRight` → `(640,0,640,672)`; con trỏ `(1900,1070)` → `(1280,720)`. Màn hình siêu nhỏ `300×200` → co vừa `workArea`, không kích thước âm. `setScreenSize(0×0)` → bỏ qua, không crash. |
| Tối đa 6 web | Mở `.web` thứ 6 → thành công. Mở `.web` thứ 7 (dù 2 cửa sổ đang `.minimized`) → ném `webWindowLimitReached(max: 6)`, giữ nguyên 6 cửa sổ. Mở `.notes` thứ 7 → thành công. Đóng 1 `.web` rồi mở lại `.web` → thành công. |
| Gia tốc con trỏ | `delta = (0,0)` hoặc `(NaN, 1)` → đứng yên, không `NaN`. `dt = 0` / `-1` → dùng `0.004`. `v = 100` → `gain = 0.85`; `v = 700` → `gain = 1.625`; `v = 2000` → `gain = 2.4`. Vượt 4 biên → kẹp `[0,W]×[0,H]`. `sensitivity = 0.1` / `5.0` → kẹp `0.4` / `2.5`. |
| Trạng thái & Z-order | Nhấp cửa sổ sau → chuyển về cuối mảng, đổi `activeWindowID`. `.snappedLeft` → `.maximized` → `.normal` → về đúng `restoreFrame` ban đầu. `toggleFromTaskbar`: đang `.minimized` → khôi phục `preMinimizeState`; đang active → thu nhỏ và chuyển focus cho cửa sổ kế dưới (hoặc `nil`); đang mở nhưng không active → đưa lên trên. `hitTest` điểm chồng → trả cửa sổ trên cùng, bỏ qua `.minimized`; điểm cách mép trong `5pt` → không trúng `windowResize`. |
| Lưu/khôi phục JSON | Round-trip giữ cửa sổ, z-order, `preferences`. JSON rác / `schemaVersion = 99` → desktop trống + `didRecoverFromCorruption = true`. JSON có 8 `.web` → giữ 6 `.web` đầu. Khôi phục lên màn hình nhỏ hơn → mọi cửa sổ kẹp trọn trong `workArea`. |

## 6. Danh sách task theo thứ tự (US1 → US2 → US5)

| Task | US | File sẽ tạo / sửa | Phụ thuộc | Song song | Tiêu chí xong |
|---|---|---|---|---|---|
| T1 | US1 | `Packages/DesktopCore/Package.swift`, `Sources/DesktopCore/Geometry.swift`, `DesktopModels.swift` | Không | Có (với các vùng khác) | `swift build` đạt, không import UIKit. |
| T2 | US1 | `Sources/DesktopCore/DesktopState.swift`, `Tests/DesktopCoreTests/DesktopCoreUS1Tests.swift` | T1 | Không | `swift test` đạt con trỏ, gia tốc, kẹp biên, 1 cửa sổ web, hit-test tối thiểu, giới hạn 6 web. |
| T3 | US1 | `Sources/DesktopUI/CursorView.swift`, `DesktopViewController.swift`, `Tests/DesktopUITests/DesktopUIUS1Tests.swift` | T2 | Có (với Input, ExternalDisplay, Apps) | Nền đơn sắc + 1 cửa sổ web (có nút `Mở trên iPhone`) + con trỏ trên cùng, `taskbarHeight = 0`; test simulator đạt. |
| T4 | US2 | `Sources/DesktopCore/WindowOperations.swift`, `Snapping.swift`, `Tests/DesktopCoreTests/DesktopCoreUS2Tests.swift` | T2 + GĐ0 đạt máy thật | Có (với UI tĩnh T5) | `swift test` đạt 100% bám cạnh, đổi cỡ, chuyển trạng thái, đổi màn hình, hủy kéo, taskbar toggle. |
| T5 | US2 | `Sources/DesktopUI/DesktopWindowView.swift` (kèm `SnapPreviewView`) | T3, T4 | Có (với T6) | Thanh tiêu đề 44pt, nút đủ, viền active 2pt, VoiceOver; test simulator đạt. |
| T6 | US2 | `Sources/DesktopUI/DesktopTaskbarView.swift`, cập nhật `DesktopViewController.swift`, `Tests/DesktopUITests/DesktopUIUS2Tests.swift` | T3, T4, T5 | T5//T6 phần view trước khi ghép | Taskbar 48pt, thu nhỏ/mở lại, banner quá 6 web, rút/cắm lại giữ nguyên cửa sổ; test simulator đạt. |
| T7 | US5 | `Sources/DesktopCore/DesktopLayoutCodec.swift`, `Tests/DesktopCoreTests/DesktopCoreUS5Tests.swift` | T4 | Có (với US3/US4) | `swift test` đạt round-trip, JSON hỏng, sai phiên bản, vượt 6 web, đổi màn hình. |
| T8 | US5 | `Sources/DesktopUI/DesktopLayoutStore.swift`, cập nhật `DesktopViewController.swift`, `Tests/DesktopUITests/DesktopUIUS5Tests.swift` | T6, T7 | Không | Ghi nguyên tử `Application Support/desktop-layout.json` (tách biệt `Documents`/Ghi chú), áp hình nền & sáng/tối. |

## 7. Giao tiếp giữa các phần

- **Cần từ `ExternalDisplay`:** gắn `DesktopViewController` làm root của `UIWindow` ngoài; gọi `handleDisplayConnected(size:)`, `handleDisplaySizeChanged(size:)`, `handleDisplayDisconnected()` (gọi `cancelActiveDrag()` và giữ sống `DesktopState` + view nội dung trong bộ nhớ).
- **Cần từ `Input`:** sự kiện chuẩn hóa trên `@MainActor` (gốc trên-trái, đơn vị points, `dt` giây): `pointerMoved(delta:dt:)`, `pointerDown(button:)`, `pointerUp(button:)`, `scroll(delta:)`, `keyCommand(_:)`.
- **Cần từ `Apps` (Trình duyệt / File / Ghi chú / Viewer):** cung cấp `UIView` theo `WindowKind`/`contentRef`, callback đổi `title`/`contentRef`, cổng `dispatchWebPointer(windowID:event:localPoint:)` và `presentOnPhone(windowID:)`, giữ sống `WKWebView` khi detach màn hình ngoài (FR-012) và giữ nguyên trạng thái khi "Mở trên iPhone" (FR-007).
- **Cung cấp cho họ:** `DesktopViewController` sẵn gắn màn hình ngoài; bộ hàm nhận sự kiện trỏ/phím cho `Input`; các kiểu công khai của `DesktopCore` cùng callback đổi `activeWindowID` và đóng cửa sổ cho `Apps`.

## 8. Điều chưa chắc (chưa kiểm chứng) & phần đã cắt

**Chưa kiểm chứng (cần đo trên iPhone 15 + iOS 27 thật):**
1. `UIView.hitTest` + `sendActions(for: .touchUpInside)` trên scene `externalNonInteractive` khi `displayScale` khác iPhone (chưa kiểm chứng).
2. Hệ số gia tốc con trỏ (`0.85 → 2.4`, `200/1200 pt/s`) và cỡ chữ tối thiểu `16pt` ở khoảng cách ngồi 1.5–2m (chưa kiểm chứng).
3. VoiceOver / Dynamic Type có đọc đúng `accessibilityElements` trên màn hình ngoài `externalNonInteractive` ở iOS 27 không (chưa kiểm chứng).
4. Giới hạn 6 `WKWebView` chạy đồng thời (tính cả cửa sổ thu nhỏ) có chịu được 30 phút không bị iOS thu hồi RAM theo SC-005 không (chưa kiểm chứng).
5. Tháo/gắn lại `DesktopViewController` khi rút/cắm cáp có làm trắng `WKWebView` hoặc mất ngữ cảnh render không (chưa kiểm chứng).

**Đã cắt theo Ponytail:** bỏ protocol/repository trừu tượng cho `DesktopState`/`LayoutStore`, bỏ `WindowControlButton` trùng lặp layout nút trong `DesktopCore`, bỏ `CursorState.isVisible` và `savedScreenSize` không dùng, bỏ nhiều màn hình ngoài/bám 4 góc/nhiều workspace/tùy chỉnh đường cong gia tốc, bỏ thư viện ngoài.
