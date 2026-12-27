# Nghiên cứu: build, test và cài đặt không cần Mac

Ngày tra: 2026-12-27. Chưa chạy thử lệnh nào dưới đây trên dự án này.
Nhãn: **VERIFIED** (có nguồn), **INFERRED** (suy ra, chưa thử), **UNKNOWN** (chưa biết).

## Quyết định

1. Ba job song song: `core` trên `ubuntu-latest`; `app-test` và `ipa` trên `xcode-27`.
2. Chọn Xcode bằng biến môi trường `DEVELOPER_DIR=/Applications/Xcode_27.2.app/Contents/Developer`, không cần `sudo xcode-select`.
3. XcodeGen: tải bản zip 2.49.1 và kiểm SHA-256. Không dùng cache.
4. `.ipa` build Release, không ký, không entitlement, không extension. Sideloadly ký trên PC.
5. Test simulator trên `iPhone 17`, iOS 27.2 (không có sẵn iPhone 15), build xong mới mở simulator.
6. `DesktopCore` chỉ `import Foundation`, để test được trên Linux và Windows.
7. Bundle ID chọn một lần, không đổi. Luôn cài đè bằng cùng Apple ID, không xóa app.

### Lệnh

```bash
# Cài XcodeGen (job app-test và ipa)
curl -sSfL -o xcodegen.zip https://github.com/yonaskolb/XcodeGen/releases/download/2.49.1/xcodegen.zip
echo "85a9fc411a8d0c1679093b9cd56f6cc4d6b360758eb8a0819cc730e10730f63b  xcodegen.zip" | shasum -a 256 -c
unzip -q xcodegen.zip && ./xcodegen/bin/xcodegen generate

# core
swift test --package-path DesktopCore

# app-test: build trước, chạy sau. Không tắt ký: simulator tự ký ad-hoc, không cần tài khoản
DEST='platform=iOS Simulator,name=iPhone 17,OS=27.2'
xcodebuild build-for-testing    -project IphoneDex.xcodeproj -scheme IphoneDex -destination "$DEST" -derivedDataPath build
xcodebuild test-without-building -project IphoneDex.xcodeproj -scheme IphoneDex -destination "$DEST" -derivedDataPath build \
  -parallel-testing-enabled NO -resultBundlePath build/Test.xcresult

# ipa
xcodebuild build -project IphoneDex.xcodeproj -scheme IphoneDex -configuration Release \
  -destination 'generic/platform=iOS' -derivedDataPath build \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY=""
mkdir -p Payload && cp -R build/Build/Products/Release-iphoneos/IphoneDex.app Payload/
zip -qry IphoneDex.ipa Payload
```

### `project.yml` tối thiểu

```yaml
name: IphoneDex
options: { deploymentTarget: { iOS: "27.0" } }
settings: { SWIFT_VERSION: "6.0" }
packages:
  DesktopCore: { path: DesktopCore }
targets:
  IphoneDex:
    type: application
    platform: iOS
    sources: [App]
    dependencies: [{ package: DesktopCore }]
    settings:
      PRODUCT_BUNDLE_IDENTIFIER: app.iphonedex   # ví dụ; không chứa tên người
      TARGETED_DEVICE_FAMILY: "1"
    info:
      path: App/Info.plist      # XcodeGen sinh ra, cho vào .gitignore
      properties:
        UILaunchScreen: {}
        UIFileSharingEnabled: true
        LSSupportsOpeningDocumentsInPlace: true
        UIApplicationSceneManifest:
          UIApplicationSupportsMultipleScenes: false
          UISceneConfigurations:
            UIWindowSceneSessionRoleApplication:
              - UISceneConfigurationName: Phone
                UISceneDelegateClassName: $(PRODUCT_MODULE_NAME).PhoneSceneDelegate
    scheme: { testTargets: [IphoneDexTests] }
  IphoneDexTests:
    type: bundle.unit-test
    platform: iOS
    sources: [AppTests]
    dependencies: [{ target: IphoneDex }]
    settings: { GENERATE_INFOPLIST_FILE: YES }
```

Cảnh màn hình ngoài đăng ký bằng code, không cần khai trong manifest. Nếu giữ `UIApplicationSupportsMultipleScenes: false`, phải thử trên máy thật ở giai đoạn 0 (**UNKNOWN**: tài liệu không nói rõ).

### Khung CI

| Job | Runner | `timeout-minutes` | Ước lượng (INFERRED) |
|---|---|---|---|
| `core` | `ubuntu-latest` | 10 | 1-2 phút |
| `app-test` | `xcode-27` | 40 | 6-15 phút khi image ổn |
| `ipa` | `xcode-27` | 20 | 2-6 phút |

- Trigger `push` và `pull_request`; không dùng `pull_request_target`. `permissions: { contents: read }`, checkout với `persist-credentials: false`, không secret nào.
- Ghim action theo SHA (**VERIFIED** qua GitHub API ngày tra):
  - `actions/checkout@3d3c42e5aac5ba805825da76410c181273ba90b1` (v7.0.1)
  - `actions/upload-artifact@cf430e030ddbb5b0abf93d22962f4752f3646cd9` (v7.0.2)
- `.ipa`: `archive: false` (tải về là `.ipa`, không bị bọc zip), `retention-days: 14`. `Test.xcresult`: chỉ tải lên khi test hỏng, giữ 7 ngày.
- Chỉ cài `.ipa` lấy từ lần chạy xanh cả ba job.

### Cài lên iPhone 15 (cho người mới)

1. Trên PC: gỡ iTunes/iCloud bản Microsoft Store nếu có; cài iTunes và iCloud **bản web** theo link ở sideloadly.io, rồi cài Sideloadly.
2. Cắm cáp, mở khóa iPhone, mở iTunes, bấm **Trust / Tin cậy** trên iPhone.
3. Tải `.ipa` từ GitHub Actions, kéo vào Sideloadly, nhập Apple ID, bấm Start. Nhập mã 2FA nếu hỏi.
4. iPhone: Cài đặt > Quyền riêng tư & Bảo mật > **Chế độ nhà phát triển** > bật > khởi động lại > xác nhận và nhập mật mã. Mục này chỉ hiện sau khi đã ghép nối; chưa thấy thì làm bước 2-3 trước.
5. Cài đặt > Cài đặt chung > VPN & Quản lý thiết bị > chọn email Apple ID > Tin cậy.
6. Trước 7 ngày: cài đè lại y như bước 3, hoặc bật tự làm mới trong Sideloadly (PC phải bật, iPhone nối cáp hoặc cùng Wi-Fi).

Nên dùng một Apple ID phụ cho việc này (đề xuất, không bắt buộc).

## Lý do

**Runner**
- `xcode-27` là arm64, đã GA. VERIFIED: https://github.com/actions/runner-images và issue 15397. Runner tiêu chuẩn miễn phí cho repo public; bản `-xlarge` thì tính tiền. VERIFIED: https://docs.github.com/en/billing/concepts/product-billing/github-actions
- Gói Free chạy tối đa 5 job macOS cùng lúc. VERIFIED: https://docs.github.com/en/actions/reference/limits
- Mặc định là Xcode **27.1**, nên phải chọn 27.2. Simulator 27.2: iPhone 17, 17e, 18 Pro, 18 Pro Max, Air, Duo. Không có XcodeGen trong danh sách cài sẵn. VERIFIED: https://github.com/actions/runner-images/blob/main/images/macos/xcode-27-arm64-Readme.md
- `ubuntu-latest` có sẵn Swift 6.4.3, cùng nhánh 6.4 với Xcode 27.2. VERIFIED: Ubuntu2604-Readme.md cùng repo và ghi chú phát hành Xcode 27.2. Chạy `core` ở đây tránh hàng đợi macOS và phát hiện ngay nếu lỡ dùng UIKit (INFERRED).
- `CGPoint/CGSize/CGRect` có trong Foundation ngoài Apple. VERIFIED: https://github.com/swiftlang/swift-corelibs-foundation/blob/main/Sources/Foundation/NSGeometry.swift

**Build không ký**
- Các cờ trên không có trong trang Build Settings của Apple, nhưng repo công khai đang dùng thành công, có cả trên `xcode-27`. VERIFIED: https://github.com/lxm20060513-svg/qingliao-ios (build-ios.yml), https://github.com/hoangnd107/ios-swiftui-app-template
- Release tránh `NAME.debug.dylib` mà bản Debug sinh ra. VERIFIED (cài đặt `ENABLE_DEBUG_DYLIB`): https://developer.apple.com/documentation/xcode/build-settings-reference.md
- IPA không ký **không mang entitlement**; app cần HealthKit, App Group... phải ký ad-hoc kèm entitlement trước. VERIFIED (ghi chú trong workflow qingliao-ios). App này dùng WKWebView, GameController và file trong Documents nên không cần (INFERRED).
- Với Apple ID miễn phí, Sideloadly đặt một bundle ID riêng. VERIFIED: https://sideloadly.io/faq. Vì vậy code không được ghi cứng bundle ID; dùng `Bundle.main.bundleIdentifier` (INFERRED).
- Build bằng SDK 27 mà không theo vòng đời scene thì app không mở được, nên manifest là bắt buộc. VERIFIED: TN3187, https://developer.apple.com/documentation/technotes/tn3187-migrating-to-the-uikit-scene-based-life-cycle.md
- Cú pháp `packages.path`, `info.properties`, `scheme.testTargets`: VERIFIED: https://github.com/yonaskolb/XcodeGen/blob/master/Docs/ProjectSpec.md. Cả file `project.yml` chưa chạy thử.

**Thời gian và cache**
- Đo từ repo tương tự: cài XcodeGen bằng brew 5-10 giây; app nhỏ build 19-36 giây trên runner macOS khác; app lớn hơn 351 giây trên `xcode-27`; chờ hàng đợi từ 3 giây đến hơn 5 phút. VERIFIED (GitHub API). Dự án không có thư viện ngoài nên cache không đáng (INFERRED).

**Dữ liệu khi ký lại**
- Khi app được cập nhật, gói `.app` bị thay hết, dữ liệu trong container "may be preserved", và đường dẫn tuyệt đối tới container thay đổi. VERIFIED: https://developer.apple.com/library/archive/technotes/tn2285/_index.html. Vậy file bố cục JSON chỉ lưu đường dẫn tương đối.
- Muốn giữ dữ liệu phải cài đè với cùng bundle ID và cùng Apple ID. VERIFIED: https://sideloadly.io/faq. Khi đó ghi chú, bố cục, cookie web còn nguyên (INFERRED). Xóa app hoặc đổi Apple ID thì coi như mất (INFERRED).
- Hai khóa chia sẻ file trong `project.yml` để người dùng chép ghi chú ra ngoài qua app Tệp (INFERRED).
- Tài khoản miễn phí: hồ sơ hết hạn sau 7 ngày, tối đa 3 app mỗi máy, 10 App ID trong 7 ngày. VERIFIED: https://developer.apple.com/help/account/basics/about-your-developer-account
- Developer Mode: VERIFIED: https://developer.apple.com/documentation/xcode/enabling-developer-mode-on-a-device.md. Sideloadly 0.80.0 ghi hỗ trợ iOS 27+ và cần iTunes/iCloud bản web. VERIFIED: https://sideloadly.io/

**Swift trên Windows (vòng test nhanh, tùy chọn)**
- Swift 6.4.4 được hỗ trợ chính thức, có Swift Package Manager; bộ cài tải khoảng 2,1 GB. VERIFIED: https://www.swift.org/install/windows/ và header của file tải.
- Máy này: chưa có Swift, iTunes, iCloud, Sideloadly. Đã có VS Build Tools 2022 (MSVC 14.44), Windows SDK 22621 và 26100, còn trống C: 140 GB, D: 92 GB. VERIFIED (chỉ đọc).
- Nếu đồng ý cài: bật Developer Mode của Windows (swift.org yêu cầu; máy này có vẻ chưa bật), rồi `winget install --id Swift.Toolchain -e --source winget`. Build Tools thay cho bản Community chắc là đủ (INFERRED).
- Chỉ test được `DesktopCore`. Phần UIKit/WebKit vẫn phải qua CI.

## Phương án khác

| Phương án | Vì sao không chọn |
|---|---|
| `brew install xcodegen` | Chạy được và ngắn hơn, nhưng không ghim phiên bản |
| Chạy `core` trên `xcode-27` | Được, nhưng tốn suất macOS và chịu lỗi image |
| `macos-26` cho simulator | Chỉ có Xcode 26.x, không build được cho iOS 27 |
| `xcodebuild archive` thay cho `build` | Kết quả tương đương cho mục đích này |
| Docker `swift:6.4` trên PC | Tải khoảng 1,4 GB, Docker đang tắt; Swift gốc gọn hơn khi dùng hằng ngày |
| Apple Developer trả phí (99 USD/năm) | Ký 1 năm, không cần lúc này; xét lại nếu ký hằng tuần quá phiền |

## Chưa rõ

1. **Rủi ro lớn nhất: simulator trên image `xcode-27` hiện tại (20261216.0451) đang lỗi.** Simulator khởi động xong vẫn chiếm hết máy; job test treo, mất runner hoặc quá giờ, có báo cáo cả với iOS 27.2. Bản sửa đã merge 2026-12-25 nhưng **chưa phát hành**. Nhóm bảo trì cho biết trong thử nghiệm của họ, lỗi giảm từ khoảng 4/10 xuống 1/100. VERIFIED: https://github.com/actions/runner-images/issues/15553, https://github.com/actions/runner-images/issues/15374
   - Cách xử lý: tách `app-test` khỏi `ipa`, build trước khi mở simulator, đặt timeout, chạy lại job khi treo, xem số image ở bước "Set up job". Không bỏ qua test.
   - Tắt test song song vì nhân bản simulator 27.2 có thể lỗi. VERIFIED: https://developer.apple.com/documentation/xcode-release-notes/xcode-27_2-release-notes.md
2. `.ipa` của dự án có cài được qua Sideloadly lên iPhone 15 iOS 27 không: UNKNOWN, thử ngay đầu giai đoạn 0 bằng app trống.
3. Ghi chú có còn sau khi cài đè không: UNKNOWN trên máy thật. Kiểm tra: tạo ghi chú, cài đè, mở lại.
4. Dung lượng Swift sau khi cài trên Windows: UNKNOWN.
5. Tạo simulator iPhone 15 bằng `simctl create` trên Xcode 27.2: UNKNOWN, không cần cho giai đoạn 0.
