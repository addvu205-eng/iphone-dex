# Tasks: iPhone DeX

**Đầu vào**: [plan.md](./plan.md), [spec.md](./spec.md), [research.md](./research.md), [data-model.md](./data-model.md), [contracts/](./contracts/)

**Cách đọc**: `[P]` làm song song được. `[USn]` là story. Chữ đậm là vai chịu trách nhiệm; **BẠN** là người dùng làm trên iPhone. `sau T…` là phải chờ. Mã như `N04`, `W03`, `K06` là dòng chi tiết trong `areas/`.

**Quy định**: mỗi task một commit, test nằm cùng commit với code. Test phải được thấy trượt trước khi có code.

**Cách làm thật (27/12/2026)**: người dùng muốn nhận app một lần khi đã xong. Vì vậy code cả năm story làm liền một mạch, các bước kiểm tay của **BẠN** gộp vào [một danh sách](../../docs/kiem-tren-iphone.md) làm sau khi cài. Hai bản thử nhanh T020 và T042 không làm riêng, bản đầy đủ trả lời luôn các câu hỏi đó.

## Phase 1: Khung dự án

- [x] T001 **BUILD** Chặn file ký, file sinh và `.ipa` trong `.gitignore` (S1)
- [x] T002 [P] **LOI** Gói `DesktopCore` trống và một test trong `DesktopCore/Package.swift`; sau T001 (S2)
- [x] T003 [P] **BUILD** `project.yml`, `App/AppDelegate.swift`, `App/PhoneSceneDelegate.swift`, `AppTests/SmokeTests.swift`, bật nhiều scene; sau T001 (S3)
- [x] T004 [P] **KIEM** Quét file cấm, log và API cấm (FR-021) trong `scripts/quet-bao-mat.sh`; sau T001 (K01)
- [x] T005 **BUILD** CI ba job `core`, `app-test`, `ipa`, chạy cả T004 và `tests/test_ke_hoach.py`, trong `.github/workflows/ci.yml`; sau T002, T003, T004 (S4)

## Phase 2: Nền chung

- [x] T006 [P] **BUILD** Hướng dẫn cài cho người không chuyên trong `docs/cai-dat-iphone.md`; sau T005 (F1)
- [x] T007 [P] **NHAP** Kiểu sự kiện chung theo `contracts/events.md` và test `TextEdit` trong `DesktopCore/Sources/DesktopCore/Input/InputEvent.swift`; sau T002 (N01)
- [ ] T008 **BẠN** Cài app trống lên iPhone 15, ghi vào `specs/001-iphone-dex/ket-qua/giai-doan-0.md`; sau T006 (F2)
- [x] T009 [P] **KIEM** Trang mẫu hai nguồn trong `AppTests/TrangMau/` và `AppTests/TrangTests.swift`; sau T003 (K03)

**Cổng**: app trống mở được trên iPhone.

## Phase 3: User Story 1 - Dùng web trên màn hình rời (P1)

**Mục tiêu**: desktop riêng, con trỏ, một trang web, gõ tiếng Việt, đăng nhập Google.

**Tự kiểm**: bài thử US1 trong `spec.md`, chỉ dùng iPhone làm touchpad và bàn phím.

### Vòng 1: Google

- [x] T010 [P] [US1] **NHAP** Màn iPhone gốc: hướng dẫn cắm màn hình (FR-009), chỗ chứa trang web, trong `App/Input/PhoneViewController.swift`; sau T003
- [x] T011 [P] [US1] **WEB** Trang web tối thiểu, chưa có script, kho cookie lưu lâu dài (FR-022), không nhảy sang app khác, trong `App/Apps/Browser/WebTab.swift` và `App/Apps/Browser/PageScript.swift`; sau T003 (W01)
- [ ] T012 [US1] **GIÁM ĐỐC** Ghép và giao `.ipa` vòng 1, ghi commit và SHA-256 vào `specs/001-iphone-dex/ket-qua/giai-doan-0.md`; sau T008, T010, T011
- [ ] T013 [US1] **BẠN** Đăng nhập Google bằng chạm trên iPhone, tắt hẳn rồi mở lại (B1, B2), ghi vào `specs/001-iphone-dex/ket-qua/giai-doan-0.md`; sau T012

**Cổng**: Google chặn cả hai cấu hình thì **dừng, hỏi người dùng**.

### Vòng 2: desktop

- [x] T014 [P] [US1] **LOI** Con trỏ, gia tốc, kẹp biên (FR-003), một cửa sổ, `data-model.md` `DesktopState.screenSize`, `DesktopState.cursor`, trong `DesktopCore/Sources/DesktopCore/DesktopState.swift`; sau T013
- [x] T015 [P] [US1] **NHAP** Vòng đời màn hình ngoài (FR-001), không tự khóa (FR-008), che khi khóa máy (FR-025), trong `App/ExternalDisplay/ExternalSceneDelegate.swift`; sau T013 (N02)
- [x] T016 [P] [US1] **NHAP** Cử chỉ touchpad (FR-002) và trợ năng trong `DesktopCore/Sources/DesktopCore/Input/Touchpad.swift` và `App/Input/TouchpadView.swift`; sau T007, T013 (N03)
- [x] T017 [P] [US1] **NHAP** Bàn phím, Telex (FR-006), ô bảo mật và tên miền đang nhận chữ (FR-026) trong `App/Input/KeyboardInput.swift`; sau T007, T013 (N04)
- [x] T018 [P] [US1] **NHAP** Nhấp và cuộn view của app trong `App/Input/NativePointer.swift`; sau T007, T013 (N05)
- [x] T019 [US1] **LOI** Desktop nền trơn, một cửa sổ, con trỏ trên cùng, tỉ lệ `u`, trong `App/DesktopUI/DesktopViewController.swift` và `App/DesktopUI/CursorView.swift`; sau T014, T018
- [ ] T020 [US1] **NHAP** Bản thử nhanh ở nhánh riêng, không ghép: màn hình ngoài, một trang web, bàn phím, một tấm kính, trong `App/ExternalDisplay/`; sau T015, T017 (N06, W02)
- [ ] T021 [US1] **BẠN** Chạy bản thử nhanh: desktop có hiện, bàn phím và focus có sống chung, Telex, kính; ghi vào `specs/001-iphone-dex/ket-qua/giai-doan-0.md`; sau T020
- [x] T022 [P] [US1] **WEB** Tìm phần tử, nhấp, nhấp phải, hover, kéo, qua iframe và shadow (FR-005) trong `App/Apps/Browser/page.js`; sau T009, T013 (W03)
- [x] T023 [P] [US1] **WEB** Thanh địa chỉ và tìm kiếm (FR-004), lùi, tiến, tải lại trong `App/Apps/Browser/BrowserView.swift` và `DesktopCore/Sources/DesktopCore/Names.swift`; sau T013 (W04)
- [x] T024 [US1] **WEB** Cuộn, không cuộn đôi, trong `App/Apps/Browser/page.js`; sau T022 (W05)
- [x] T025 [US1] **WEB** Gõ chữ và phím trong `App/Apps/Browser/page.js`; sau T021, T024 (W06)
- [x] T026 [P] [US1] **WEB** Hộp hỏi trên iPhone (FR-023), từ chối quyền và `http` (FR-024), popup, lỗi mạng, trang bị tắt, trong `App/Input/PhonePrompts.swift` và `App/Apps/Browser/WebTab.swift`; sau T023 (W07)
- [x] T027 [US1] **WEB** Mở trên iPhone (FR-007), toàn màn hình trong `App/Apps/Browser/BrowserView.swift`; sau T019, T026 (W08)
- [x] T028 [P] [US1] **KIEM** Test chính sách web và ô mật khẩu theo M1 đến M5, M8 đến M11 trong `AppTests/WebTabTests.swift` và `AppTests/TrangTests.swift`; sau T017, T025, T026 (K06, K07)
- [x] T029 [US1] **NHAP** Ghép touchpad, bàn phím, desktop, trình duyệt trong `App/Input/PhoneViewController.swift`; sau T015, T016, T025, T027 (N07)
- [ ] T030 [US1] **GIÁM ĐỐC** Qua cổng chất lượng, giao `.ipa` vòng 2, ghi vào `specs/001-iphone-dex/ket-qua/giai-doan-0.md`; sau T028, T029
- [ ] T031 [US1] **BẠN** Kiểm B3 đến B11 (SC-001, SC-002, SC-003, SC-006, SC-007), ghi vào `specs/001-iphone-dex/ket-qua/giai-doan-0.md`; sau T030

**Cổng**: theo bảng "Đi tiếp hay dừng lại". Chưa đạt thì không làm Phase 4.

## Phase 4: User Story 2 - Nhiều cửa sổ, thanh menu và Dock (P2)

**Mục tiêu**: desktop dùng như máy tính, bố cục macOS.

**Tự kiểm**: hai trang cạnh nhau, thu nhỏ rồi mở lại từ Dock, rút và cắm lại cáp, mọi thứ còn nguyên.

- [x] T032 [US2] **LOI** Kéo, đổi cỡ, bám cạnh, thu nhỏ, phóng to (FR-010), giới hạn 6 trang (FR-013), `data-model.md` `DesktopWindow.frame`, `DesktopWindow.preMinimizeState`, `DesktopState.topInset`, `DesktopState.liveWebPages`, trong `DesktopCore/Sources/DesktopCore/DesktopState.swift`; sau T031 (T4)
- [x] T033 [P] [US2] **LOI** Khung cửa sổ, ba nút, khung xem trước (FR-027) trong `App/DesktopUI/DesktopWindowView.swift`; sau T031 (T5)
- [x] T034 [P] [US2] **LOI** Thanh menu, pin, giờ (FR-011) trong `App/DesktopUI/MenuBarView.swift`; sau T031
- [x] T035 [P] [US2] **LOI** Dock, phóng khi rê, chấm app đang mở (FR-011) trong `App/DesktopUI/DockView.swift`; sau T031
- [x] T036 [US2] **LOI** Ghép nhiều cửa sổ, báo quá 6 trang trong `App/DesktopUI/DesktopViewController.swift`; sau T032, T033, T034, T035 (T6)
- [x] T037 [P] [US2] **WEB** Liên kết mở cửa sổ mới, đếm trang sống trong `App/Apps/Browser/BrowserView.swift`; sau T032 (W10)
- [x] T038 [P] [US2] **WEB** Chọn chữ, thanh trượt trong `App/Apps/Browser/page.js`; sau T031 (W11)
- [x] T039 [US2] **NHAP** Rút cáp khi đang kéo hoặc gõ (FR-012) trong `App/ExternalDisplay/ExternalSceneDelegate.swift`; sau T036 (N08)
- [x] T040 [US2] **WEB** Rút cáp, thu nhỏ khi đang gõ, kéo, toàn màn hình (FR-012) trong `App/Apps/Browser/BrowserView.swift`; sau T036, T037 (W12)
- [ ] T041 [US2] **BẠN** 10 lần rút cắm (SC-004 phần cửa sổ), 30 phút với 4 trang rồi thử 6 trang (SC-005), ghi vào `specs/001-iphone-dex/ket-qua/giai-doan-1.md`; sau T039, T040 (K13, W13)

## Phase 5: User Story 3 - Chuột và bàn phím rời (P3)

**Mục tiêu**: làm việc không cần chạm iPhone.

**Tự kiểm**: lặp lại bài US1, US2 chỉ bằng chuột và bàn phím Bluetooth.

- [ ] T042 [US3] **NHAP** Bản thử hiện số liệu chuột ở nhánh riêng, không ghép, trong `App/Input/MouseInput.swift`; sau T041 (N09)
- [ ] T043 [US3] **BẠN** Nối chuột, đọc số liệu, ghi vào `specs/001-iphone-dex/ket-qua/giai-doan-2.md`; sau T042
- [x] T044 [US3] **NHAP** Chuột: di, hai nút, cuộn (FR-014), hướng dẫn bật AssistiveTouch trong `App/Input/MouseInput.swift`; sau T043 (N10)
- [x] T045 [P] [US3] **NHAP** Phím rời, ⌥Tab, ⌘W (FR-015) trong `App/Input/KeyboardInput.swift`; sau T041 (N11)
- [x] T046 [US3] **NHAP** Nhấp đúp, chọn chữ bằng chuột trong `App/Input/NativePointer.swift`; sau T044, T045 (N12)
- [ ] T047 [US3] **BẠN** Kiểm tay, gồm Telex bằng phím rời, ghi vào `specs/001-iphone-dex/ket-qua/giai-doan-2.md`; sau T046 (K15)

## Phase 6: User Story 4 - Công cụ làm việc (P4)

**Mục tiêu**: nhiều tab, file, ghi chú, xem PDF, ảnh, video.

**Tự kiểm**: tải một PDF, vừa đọc vừa ghi chú, tắt app, mở lại, ghi chú còn nguyên.

- [x] T048 [P] [US4] **LOI** Ghi chú tự lưu, không ghi đè bằng dữ liệu hỏng (FR-018) trong `App/Apps/Notes/NotesView.swift`; sau T047 (K16)
- [x] T049 [P] [US4] **LOI** File: xem, mở, đổi tên, xóa có hỏi (FR-017) trong `App/Apps/Files/FilesView.swift`; sau T047 (K17)
- [x] T050 [P] [US4] **LOI** Xem PDF, ảnh, video (FR-019), không mở HTML và SVG, trong `App/Apps/Viewer/ViewerView.swift`; sau T047 (K17)
- [x] T051 [P] [US4] **WEB** Nhiều tab (FR-016), xóa dữ liệu web (FR-028) trong `App/Apps/Browser/BrowserView.swift`; sau T047 (W14)
- [x] T052 [P] [US4] **WEB** Tải file, tên file an toàn (FR-016) trong `App/Apps/Browser/Downloads.swift`; sau T047 (W15)
- [x] T053 [US4] **KIEM** Test tên file nguy hiểm và loại file theo M6, M7 trong `DesktopCore/Tests/DesktopCoreTests/NamesTests.swift`; sau T049, T050, T052
- [ ] T054 [US4] **BẠN** Kiểm tay, 10 lần rút cắm với ghi chú (SC-004), ghi vào `specs/001-iphone-dex/ket-qua/giai-doan-3.md`; sau T048, T051, T053 (K19)

## Phase 7: User Story 5 - Cá nhân hóa (P5)

**Mục tiêu**: desktop nhớ cách mình sắp xếp và nhìn đúng ý.

**Tự kiểm**: đổi hình nền và chế độ tối, sắp cửa sổ, tắt hẳn app, mở lại.

- [x] T055 [US5] **LOI** Đọc, ghi bố cục (FR-020), `data-model.md` `DesktopLayout.schemaVersion`, `DesktopPreferences.wallpaperID`, `DesktopPreferences.cursorSensitivity`, `DesktopPreferences.dockIconSize`, trong `DesktopCore/Sources/DesktopCore/DesktopLayout.swift`; sau T054 (T7)
- [x] T056 [P] [US5] **LOI** Hình nền tự vẽ (FR-027) trong `App/DesktopUI/Wallpaper.swift`; sau T054
- [x] T057 [P] [US5] **LOI** Tìm nhanh app, file, ghi chú, gõ không dấu (FR-029) trong `App/DesktopUI/SearchView.swift`; sau T054
- [x] T058 [US5] **LOI** Lưu file nguyên tử, giữ bản sao khi hỏng trong `App/DesktopUI/DesktopLayoutStore.swift`; sau T055 (T8)
- [x] T059 [US5] **LOI** Cài đặt: sáng/tối, hình nền, Dock, tốc độ con trỏ trong `App/Apps/Settings/SettingsView.swift`; sau T056, T058
- [ ] T060 [US5] **BẠN** Đo lại SC-001 đến SC-007 trên bản cuối, ghi vào `specs/001-iphone-dex/ket-qua/giai-doan-4.md`; sau T057, T059 (K21)

## Phase 8: Hoàn tất

- [ ] T061 [P] **KIEM** Rà trợ năng và cổng chất lượng lần cuối, ghi vào `specs/001-iphone-dex/ket-qua/giai-doan-4.md`; sau T060
- [ ] T062 [P] **BUILD** Cập nhật `docs/cai-dat-iphone.md` theo lỗi đã gặp; sau T060
- [ ] T063 **GIÁM ĐỐC** Cập nhật đồ thị `graphify-out/`, rà ponytail, giao bản cuối; sau T061, T062
- [x] T064 **NHAP** App chạm trên iPhone khi chưa cắm màn hình (FR-030): trang chủ, File, Ghi chú, Cài đặt trong `App/Phone/`, test trong `AppTests/IphoneTests.swift`; sau T059
- [x] T065 **LOI** Vừa màn hình rời 12 đến 34 inch và siêu rộng, chọn cỡ giao diện (FR-031), `data-model.md` `DesktopPreferences.scale`, trong `DesktopCore/Sources/DesktopCore/DesktopState.swift` và `App/ExternalDisplay/ExternalSceneDelegate.swift`; sau T059
- [x] T066 **WEB** Mở lại đủ tab (FR-032), ghim trang (FR-033), cỡ từng trang (FR-034), tìm trong trang (FR-035) trong `App/Apps/Browser/` và `DesktopCore/Sources/DesktopCore/DesktopLayout.swift`, test trong `AppTests/TrangTests.swift`; sau T065

## Thứ tự và song song

Khung → nền → US1 vòng 1 → US1 vòng 2 → US2 → US3 → US4 → US5. Mỗi story chờ kết quả kiểm tay của story trước.

| Lúc | Chạy cùng lúc |
|---|---|
| Khung | T002 LOI, T003 BUILD, T004 KIEM |
| US1 vòng 1 | T010 NHAP, T011 WEB, T009 KIEM |
| US1 vòng 2 | T014 LOI; T015 đến T018 NHAP, lần lượt; T022, T023 WEB, lần lượt |
| US2 | T032 đến T035 LOI, lần lượt; T038 rồi T037 WEB |
| US3 | T042, T045 NHAP |
| US4 | T048 đến T050 LOI; T051, T052 WEB |
| US5 | T055 đến T057 LOI |

## Cách triển khai

**Bản dùng được đầu tiên là hết US1.** Trước đó, T013 là điểm dừng rẻ nhất: mới viết hai file nhỏ đã biết Google có cho vào không.
