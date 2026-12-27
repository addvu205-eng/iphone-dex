# Kế hoạch Build, Test tự động và Cài đặt — iPhone DeX

> Phạm vi: chỉ lập kế hoạch (chưa tạo code/workflow). Dựa trên `specs/001-iphone-dex/research/build-install.md` (2026-12-27).
> **Đã cắt (Ponytail):** bỏ cache CI, bỏ Homebrew cài XcodeGen, bỏ fastlane/App Store Connect, bỏ tài khoản Apple trả phí, bỏ Docker Swift, bỏ tạo simulator iPhone 15 thủ công.

## 1. Cấu trúc thư mục & đặc tả `project.yml` (XcodeGen)

```text
├── project.yml                  # Mô tả project; KHÔNG commit .xcodeproj
├── .gitignore                   # Chặn file sinh tự động, file ký, .ipa
├── .github/workflows/ci.yml     # CI 3 job song song
├── DesktopCore/                 # Swift package thuần (chỉ import Foundation)
│   ├── Package.swift
│   ├── Sources/DesktopCore/
│   └── Tests/DesktopCoreTests/
├── App/                         # Mã nguồn UIKit; Info.plist do XcodeGen sinh (gitignore)
│   ├── AppDelegate.swift
│   ├── PhoneSceneDelegate.swift
│   ├── ExternalDisplay/  DesktopUI/  Input/  Apps/
└── AppTests/                    # Test simulator (gồm WKWebView thật + trang mẫu)
```

Cú pháp `packages.path`, `info.properties`, `scheme.testTargets` [ĐÃ KIỂM CHỨNG](https://github.com/yonaskolb/XcodeGen/blob/master/Docs/ProjectSpec.md); toàn bộ `project.yml` chưa chạy thử trên XcodeGen thật (**CHƯA RÕ** — kiểm ngay ở Setup). Các khóa cần đặt:

- **Gốc:** `name: IphoneDex`; `options.deploymentTarget.iOS: "27.0"`; `settings.SWIFT_VERSION: "6.0"`; `packages.DesktopCore.path: DesktopCore`. Trong `DesktopCore/Package.swift` chỉ khai báo thư viện thuần `Foundation` (không khóa nền tảng chỉ iOS) để `swift test` chạy được trên Linux và Windows (**SUY LUẬN**).
- **Target `IphoneDex`:** `type: application`, `platform: iOS`, `sources: [App]`, `dependencies: [{ package: DesktopCore }]`, `scheme.testTargets: [IphoneDexTests]`.
  - `PRODUCT_BUNDLE_IDENTIFIER: app.iphonedex` — chọn một lần cố định, không chứa tên cá nhân; code không được ghi cứng bundle ID vì Sideloadly tự đổi khi ký bằng Apple ID miễn phí [ĐÃ KIỂM CHỨNG](https://sideloadly.io/faq), phải đọc `Bundle.main.bundleIdentifier` (**SUY LUẬN**).
  - `TARGETED_DEVICE_FAMILY: "1"` — chỉ iPhone (ngoài phạm vi iPad).
  - `info.path: App/Info.plist` (sinh lúc build, đưa vào `.gitignore`) và `info.properties`:
    - `UILaunchScreen: {}` — dùng màn hình khởi động chuẩn iOS (**SUY LUẬN**).
    - `UIFileSharingEnabled: true` và `LSSupportsOpeningDocumentsInPlace: true` — để người dùng sao lưu ghi chú `.txt` trong `Documents` qua app Tệp (**SUY LUẬN**).
    - `UIApplicationSceneManifest`: `UIApplicationSupportsMultipleScenes: false`, `UISceneConfigurations.UIWindowSceneSessionRoleApplication` gồm `UISceneConfigurationName: Phone` và `UISceneDelegateClassName: $(PRODUCT_MODULE_NAME).PhoneSceneDelegate`. Vòng đời scene là bắt buộc khi build bằng SDK 27, nếu thiếu app không mở được [ĐÃ KIỂM CHỨNG](https://developer.apple.com/documentation/technotes/tn3187-migrating-to-the-uikit-scene-based-life-cycle.md). Cảnh màn hình ngoài đăng ký bằng code (`UISceneAccessory.externalNonInteractive`); giữ `UIApplicationSupportsMultipleScenes: false` có chạy được với màn hình ngoài không là **CHƯA RÕ (phải thử trên máy thật)** ở Giai đoạn 0.
- **Target `IphoneDexTests`:** `type: bundle.unit-test`, `platform: iOS`, `sources: [AppTests]`, `dependencies: [{ target: IphoneDex }]`, `settings.GENERATE_INFOPLIST_FILE: YES`.

## 2. GitHub Actions trên `xcode-27`

Runner `xcode-27` (arm64, GA) miễn phí cho repo public (`-xlarge` tính phí) [ĐÃ KIỂM CHỨNG](https://docs.github.com/en/billing/concepts/product-billing/github-actions), gói Free tối đa 5 job macOS đồng thời [ĐÃ KIỂM CHỨNG](https://docs.github.com/en/actions/reference/limits). Mặc định là Xcode 27.1 nên bắt buộc đặt `DEVELOPER_DIR=/Applications/Xcode_27.2.app/Contents/Developer` [ĐÃ KIỂM CHỨNG](https://github.com/actions/runner-images/blob/main/images/macos/xcode-27-arm64-Readme.md). `ubuntu-latest` có sẵn Swift 6.4.3 cùng nhánh 6.4 với Xcode 27.2 [ĐÃ KIỂM CHỨNG](https://github.com/actions/runner-images), dùng cho job `core` để tránh hàng đợi macOS và bắt ngay lỗi lỡ `import UIKit` (**SUY LUẬN**).

| Job (chạy song song) | Runner | Timeout | Dự kiến (**SUY LUẬN**) | Mục tiêu |
|---|---|---|---|---|
| `core` | `ubuntu-latest` | 10 phút | 1–2 phút | Test `DesktopCore` + quét file cấm trong repo |
| `app-test` | `xcode-27` | 40 phút | 6–15 phút (khi image ổn) | Build & test app + `WKWebView` trên simulator |
| `ipa` | `xcode-27` | 20 phút | 2–6 phút | Build Release không ký & đóng gói `IphoneDex.ipa` |

**Lệnh chính xác trong workflow:**
- **Cài XcodeGen 2.49.1** (`app-test` và `ipa`, vì `xcode-27` không cài sẵn [ĐÃ KIỂM CHỨNG](https://github.com/actions/runner-images/blob/main/images/macos/xcode-27-arm64-Readme.md)):
  ```bash
  curl -sSfL -o xcodegen.zip https://github.com/yonaskolb/XcodeGen/releases/download/2.49.1/xcodegen.zip
  echo "85a9fc411a8d0c1679093b9cd56f6cc4d6b360758eb8a0819cc730e10730f63b  xcodegen.zip" | shasum -a 256 -c
  unzip -q xcodegen.zip && ./xcodegen/bin/xcodegen generate
  ```
- **Job `core`:** `swift test --package-path DesktopCore`
- **Job `app-test`:** build xong mới bật simulator (`iPhone 17`, iOS 27.2 có sẵn trên runner [ĐÃ KIỂM CHỨNG](https://github.com/actions/runner-images/blob/main/images/macos/xcode-27-arm64-Readme.md)), không tắt ký vì simulator tự ký ad-hoc (**SUY LUẬN**), tắt test song song để tránh lỗi nhân bản simulator 27.2 [ĐÃ KIỂM CHỨNG](https://developer.apple.com/documentation/xcode-release-notes/xcode-27_2-release-notes.md):
  ```bash
  DEST='platform=iOS Simulator,name=iPhone 17,OS=27.2'
  xcodebuild build-for-testing -project IphoneDex.xcodeproj -scheme IphoneDex -destination "$DEST" -derivedDataPath build
  xcodebuild test-without-building -project IphoneDex.xcodeproj -scheme IphoneDex -destination "$DEST" -derivedDataPath build -parallel-testing-enabled NO -resultBundlePath build/Test.xcresult
  ```
- **Job `ipa`:** build Release không ký (đã dùng thực tế trên `xcode-27` ở repo công khai [ĐÃ KIỂM CHỨNG](https://github.com/lxm20060513-svg/qingliao-ios)):
  ```bash
  xcodebuild build -project IphoneDex.xcodeproj -scheme IphoneDex -configuration Release -destination 'generic/platform=iOS' -derivedDataPath build CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGNING_IDENTITY=""
  mkdir -p Payload && cp -R build/Build/Products/Release-iphoneos/IphoneDex.app Payload/ && zip -qry IphoneDex.ipa Payload
  ```

**Bảo mật, ghim SHA & artifact:**
- Trigger chỉ `push` và `pull_request` (cấm `pull_request_target` / `workflow_run` chạy code PR), không chèn `${{ github.event.* }}` vào `run:`, không dùng secret nào.
- Quyền tối thiểu: `permissions: { contents: read }` ở cấp workflow; `actions/checkout` đặt `persist-credentials: false`.
- Ghim full SHA (tra qua GitHub API ngày 2026-12-27):
  - `actions/checkout@3d3c42e5aac5ba805825da76410c181273ba90b1 # v7.0.1` [ĐÃ KIỂM CHỨNG](https://github.com/actions/checkout/commit/3d3c42e5aac5ba805825da76410c181273ba90b1)
  - `actions/upload-artifact@cf430e030ddbb5b0abf93d22962f4752f3646cd9 # v7.0.2` [ĐÃ KIỂM CHỨNG](https://github.com/actions/upload-artifact/commit/cf430e030ddbb5b0abf93d22962f4752f3646cd9)
- Artifact: `IphoneDex.ipa` với `archive: false`, `retention-days: 14`; `build/Test.xcresult` chỉ upload `if: failure()`, `retention-days: 7`. **Chỉ giao `.ipa` khi cả 3 job đều xanh.**
- **Rủi ro lớn nhất của CI:** image `xcode-27` hiện tại (`20261216.0451`) có lỗi simulator treo/quá giờ; bản sửa đã merge 2026-12-25 nhưng chưa phát hành [ĐÃ KIỂM CHỨNG](https://github.com/actions/runner-images/issues/15553) ([issue 15374](https://github.com/actions/runner-images/issues/15374)). Cách giảm nhẹ: tách `app-test` khỏi `ipa`, build trước khi mở simulator, đặt timeout, chạy lại job khi treo, kiểm số image ở bước `Set up job`; không bỏ qua test.

## 3. Đóng gói `.ipa` không ký & lỗi hay gặp khi Sideloadly ký lại

- Cấu hình `Release` tránh sinh `NAME.debug.dylib` như bản Debug (`ENABLE_DEBUG_DYLIB`) [ĐÃ KIỂM CHỨNG](https://developer.apple.com/documentation/xcode/build-settings-reference.md). Nén đúng cấu trúc gốc `Payload/IphoneDex.app` thành `IphoneDex.ipa` (**SUY LUẬN**).
- `.ipa` không ký không mang entitlement [ĐÃ KIỂM CHỨNG](https://github.com/lxm20060513-svg/qingliao-ios); app chỉ dùng `WKWebView`, `GameController` và `Documents` nên không cần entitlement (**SUY LUẬN**). Việc `.ipa` này cài được lên iPhone 15 iOS 27 là **CHƯA RÕ (phải thử trên máy thật)** ngay đầu Giai đoạn 0.
- **Lỗi hay gặp khi Sideloadly ký lại:**
  1. `Guru Meditation` / `Anisette failed`: thường do iTunes/iCloud bản Microsoft Store, lệch giờ PC–iPhone, hoặc chưa hoàn tất 2FA [ĐÃ KIỂM CHỨNG](https://sideloadly.io/) → gỡ bản Store, cài bản web, bật giờ Tự động, đăng nhập iTunes 1 lần hoặc chuyển Local/Remote Anisette.
  2. `Maximum number of installed apps` / hết hạn mức App ID: Apple ID miễn phí giới hạn tối đa 3 app sideload mỗi máy và 10 App ID trong 7 ngày [ĐÃ KIỂM CHỨNG](https://developer.apple.com/help/account/basics/about-your-developer-account) → giữ nguyên Bundle ID, cài đè thay vì đổi ID hay cài thừa app khác.
  3. Lỗi đóng gói / ghi cứng Bundle ID: zip sai thư mục gốc (không phải `Payload/`) hoặc code tự so sánh Bundle ID gốc trong khi Sideloadly đổi Bundle ID [ĐÃ KIỂM CHỨNG](https://sideloadly.io/faq) → chỉ dùng `Bundle.main.bundleIdentifier` (**SUY LUẬN**).
  4. Cài xong nhưng không mở được: chưa bật Chế độ nhà phát triển, chưa Tin cậy chứng chỉ, hoặc thiếu `UIApplicationSceneManifest` trên iOS 27 [ĐÃ KIỂM CHỨNG](https://developer.apple.com/documentation/technotes/tn3187-migrating-to-the-uikit-scene-based-life-cycle.md).

## 4. Vòng làm việc nhanh trên Windows

- `DesktopCore` chỉ `import Foundation` (có sẵn `CGPoint`/`CGSize`/`CGRect` trong `swift-corelibs-foundation` [ĐÃ KIỂM CHỨNG](https://github.com/swiftlang/swift-corelibs-foundation/blob/main/Sources/Foundation/NSGeometry.swift)), nên test được trực tiếp trên Windows 11.
- **Chi phí cài (tùy chọn):** Swift 6.4.4 chính thức tải ~2,1 GB [ĐÃ KIỂM CHỨNG](https://www.swift.org/install/windows/) (dung lượng sau cài **CHƯA RÕ**). Máy hiện đã có VS Build Tools 2022 (MSVC 14.44), Windows SDK 22621 & 26100, trống C: 140 GB, D: 92 GB; cần bật Windows Developer Mode rồi chạy `winget install --id Swift.Toolchain -e --source winget`. Dùng Build Tools thay cho VS Community đủ để chạy `swift test` (**SUY LUẬN**).
- **Chạy được trên Windows (vài giây):** `swift test --package-path DesktopCore` (cửa sổ, con trỏ, gia tốc, đọc/ghi JSON bố cục).
- **Bắt buộc chờ GitHub Actions (`xcode-27`, ~6–15 phút):** biên dịch UIKit/WebKit, test `WKWebView` + script nhấp trên simulator, đóng gói `.ipa`.
- **Bắt buộc thử tay trên iPhone 15 thật:** `UISceneAccessory` màn hình rời, độ trễ con trỏ, phát video, gõ tiếng Việt, `GCMouse`, cài đè Sideloadly giữ dữ liệu.

## 5. Quy trình nhiều agent & tránh xung đột `project.yml`

- **Nhánh:** mỗi phần một nhánh riêng (`feat/build-ci`, `feat/desktop-core`, `feat/external-display`, `feat/desktop-ui`, `feat/input`, `feat/apps`); mỗi agent chỉ sửa file thuộc phần mình (`constitution.md`).
- **Thứ tự ghép vào `main`:** (1) Khung build/CI + app trống xanh cả 3 job → (2) `DesktopCore` → (3) Các vùng UIKit (`ExternalDisplay`, `DesktopUI`, `Input`, `Apps`) ghép song song qua PR sau khi hợp đồng chung chốt qua điều phối → (4) Cập nhật `graphify-out/` sau mỗi đợt ghép.
- **Khi nào CI chạy:** tự động trên `push` và `pull_request` tới `main`. Chỉ đẩy lên GitHub khi người dùng đồng ý (`constitution.md`).
- **Tránh xung đột `project.yml`:** khai báo `sources: [App]` và `sources: [AppTests]` theo thư mục để XcodeGen tự nạp mọi file `.swift` mới trong các thư mục con mà không cần sửa `project.yml` [ĐÃ KIỂM CHỨNG](https://github.com/yonaskolb/XcodeGen/blob/master/Docs/ProjectSpec.md). Không commit `.xcodeproj` và `App/Info.plist`. Chỉ agent Build/Điều phối được sửa `project.yml` và `ci.yml`.
- **Tuân thủ `AGENTS.md`:** mỗi thay đổi tạo đúng 1 commit git kèm test liên quan; chỉ giao cho người dùng khi cả 3 job CI đều đạt (hạng mục chỉ thử được trên iPhone thật ghi vào checklist kiểm tra tay).

## 6. Hướng dẫn cài lên iPhone 15 (cho người không biết kỹ thuật)

*(Khuyến nghị dùng Apple ID phụ để sideload, tách khỏi tài khoản chính.)*

1. **Chuẩn bị trên Windows (1 lần):** gỡ iTunes/iCloud bản Microsoft Store nếu có; tải iTunes và iCloud **bản web** theo link tại [sideloadly.io](https://sideloadly.io/) rồi cài Sideloadly (0.80.0+ hỗ trợ iOS 27+) [ĐÃ KIỂM CHỨNG](https://sideloadly.io/).
2. **Ghép nối:** cắm cáp iPhone 15 vào PC, mở khóa iPhone, mở iTunes, chọn **Tin cậy (Trust)** trên iPhone.
3. **Cài app:** tải `IphoneDex.ipa` từ lần chạy GitHub Actions có đủ 3 job xanh, kéo vào Sideloadly, nhập Apple ID, bấm **Start** (nhập mã 2FA nếu hỏi).
4. **Bật Chế độ nhà phát triển (1 lần):** trên iPhone vào **Cài đặt → Quyền riêng tư & Bảo mật → Chế độ nhà phát triển** → bật → khởi động lại → nhập mật mã [ĐÃ KIỂM CHỨNG](https://developer.apple.com/documentation/xcode/enabling-developer-mode-on-a-device.md). *(Mục này chỉ hiện sau khi đã ghép nối bước 2–3.)*
5. **Tin cậy chứng chỉ (1 lần):** **Cài đặt → Cài đặt chung → VPN & Quản lý thiết bị** → chọn email Apple ID → **Tin cậy**.
6. **Lỗi hay gặp cho người dùng:** báo `Anisette` / `Guru Meditation` → gỡ iTunes/iCloud bản Microsoft Store, cài bản web và bật giờ Tự động; không thấy **Chế độ nhà phát triển** → làm bước 2–3 trước; báo quá 3 app → gỡ bớt app sideload khác (chi tiết kỹ thuật ở Mục 3).
7. **Ký lại sau 7 ngày:** Apple ID miễn phí hết hạn sau 7 ngày [ĐÃ KIỂM CHỨNG](https://developer.apple.com/help/account/basics/about-your-developer-account). Trước ngày thứ 7, làm lại bước 3 bằng **cùng Apple ID**, **không xóa app** (hoặc bật tự làm mới Wi-Fi trong Sideloadly khi PC bật và cùng mạng).
8. **Dữ liệu sau khi ký lại:** khi cập nhật/cài đè bằng cùng Bundle ID và Apple ID, iOS thay gói `.app`, dữ liệu container thường được giữ lại nhưng đường dẫn tuyệt đối của container đổi [ĐÃ KIỂM CHỨNG](https://developer.apple.com/library/archive/technotes/tn2285/_index.html) ([Sideloadly FAQ](https://sideloadly.io/faq)). Dự kiến ghi chú `.txt`, bố cục JSON (chỉ lưu đường dẫn tương đối) và cookie web còn nguyên (**SUY LUẬN**), nhưng **CHƯA RÕ (phải thử trên máy thật)** bằng bài thử: tạo ghi chú → cài đè → mở lại. Xóa app hoặc đổi Apple ID sẽ mất toàn bộ dữ liệu (**SUY LUẬN**).

## 7. An toàn repo public

- **Cấm commit:** Apple ID/mật khẩu/mã 2FA; chứng chỉ & hồ sơ ký (`.p12`, `.cer`, `.mobileprovision`, `.key`, `.pem`); `.ipa` đã ký (chứa Apple ID/UDID); `.xcodeproj`, `App/Info.plist`, `.xcresult`, và mọi log phím gõ/URL (`constitution.md` mục V).
- **Cách chặn nhiều lớp:**
  1. `.gitignore` chặn `*.xcodeproj/`, `App/Info.plist`, `build/`, `Payload/`, `*.ipa`, `*.xcresult`, `*.p12`, `*.mobileprovision`, `*.cer`, `*.key`, `*.pem`, `.build/`, `.swiftpm/`, `xcodegen/`, `xcodegen.zip`.
  2. Bật **Secret Scanning & Push Protection** (miễn phí cho repo public [ĐÃ KIỂM CHỨNG](https://docs.github.com/en/code-security/secret-scanning)).
  3. Bước kiểm tra trong job `core`: làm hỏng CI nếu phát hiện file cấm (`*.p12`, `*.mobileprovision`, `*.ipa`) trong cây git (**SUY LUẬN**).
  4. Không lưu secret nào trên GitHub Actions.

## 8. Danh sách task có thứ tự (Setup & Foundational)

| ID | Giai đoạn | Việc cần làm | File tạo / sửa | Phụ thuộc | Tiêu chí xong | Song song |
|---|---|---|---|---|---|---|
| S1 | Setup | Hoàn thiện `.gitignore` chống lộ file ký & file sinh | `.gitignore` | Không | `git check-ignore` chặn đủ mẫu cấm | Không |
| S2 | Setup | Tạo gói `DesktopCore` khung tối thiểu + 1 test mẫu | `DesktopCore/Package.swift`, `Sources/...`, `Tests/...` | S1 | `swift test --package-path DesktopCore` đạt | Với S3 |
| S3 | Setup | Tạo `project.yml`, app khung scene tối thiểu + 1 test | `project.yml`, `App/AppDelegate.swift`, `App/PhoneSceneDelegate.swift`, `AppTests/SmokeTests.swift` | S1 | `xcodegen generate` sạch (chạy sau S2), đủ khóa `Info.plist` | Với S2 |
| S4 | Setup | Tạo workflow CI 3 job song song + quét file cấm | `.github/workflows/ci.yml` | S2, S3 | Push nhánh thử: 3 job xanh, tải được `.ipa` | Không |
| F1 | Foundational | Viết hướng dẫn cài & checklist thử tay Giai đoạn 0 | `docs/cai-dat-iphone.md` | S4 | Đủ từng bước Windows/iPhone & lỗi thường gặp | Với F2, F3 |
| F2 | Foundational | Thử cài `.ipa` khung trống lên iPhone 15 qua Sideloadly | Không tạo code (ghi kết quả kiểm thử) | S4 | Mở được app; xác nhận cài đè giữ ghi chú `Documents` | Với F1, F3 |
| F3 | Foundational | *(Tùy chọn)* Cài Swift 6.4.4 trên Windows 11 | Không tạo file trong repo | S2 | `swift test --package-path DesktopCore` xanh cục bộ | Với F1, F2 |

## 9. Phối hợp với các phần khác

- **Cần từ các phần khác:**
  - `ExternalDisplay`: chốt `UIApplicationSupportsMultipleScenes` (`false` hay `true`) và tên class delegate/scene configuration nếu cần thêm vào `Info.plist`.
  - `Input` & `Apps`: báo trước mọi khóa quyền `Info.plist` (Bluetooth, mạng cục bộ, camera…) hoặc entitlement phát sinh (nếu cần entitlement, phải đổi phương án build không ký).
  - `DesktopCore` & `Apps`: không ghi cứng Bundle ID (dùng `Bundle.main.bundleIdentifier`); bố cục JSON chỉ lưu đường dẫn tương đối để sống sót qua cài đè.
  - `ExternalDisplay`, `DesktopUI`, `Input`, `Apps`: đặt mã trong thư mục con dưới `App/` và test dưới `AppTests/` để tránh sửa `project.yml`.
- **Cung cấp cho các phần khác:** cấu trúc thư mục & `project.yml` tự quét mã nguồn; pipeline CI 3 job (`core`, `app-test`, `ipa`) xuất `.ipa` không ký; quy trình nhánh/ghép và hướng dẫn cài đặt Sideloadly trên iPhone 15.
