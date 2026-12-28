import Foundation

public enum ColorScheme: String, Codable, CaseIterable, Sendable { case system, light, dark }

public struct DesktopPreferences: Codable, Equatable, Sendable {
    public var wallpaperID = ""
    public var colorScheme = ColorScheme.system
    public var cursorSensitivity = 1.0 { didSet { cursorSensitivity = cursorSensitivity.clamped(0.4, 2.5) } }
    public var dockIconSize = 50.0 { didSet { dockIconSize = dockIconSize.clamped(32, 58) } }
    public var dockAutoHide = false
    public var dockMagnify = true
    /// `nil` trong file của bản cũ; để bắt buộc thì bố cục đã lưu bị coi là hỏng.
    private var uiScale: Double?
    /// Cỡ giao diện: app không biết màn hình bao nhiêu inch nên để người dùng chọn.
    public var scale: Double {
        get { (uiScale ?? 1).clamped(0.7, 1.2) }
        set { uiScale = newValue }
    }
    public init() {}
}

public struct DesktopLayout: Codable, Equatable, Sendable {
    public static let maxWebPages = 6
    public enum Failure: Error { case version(Int), frame }

    /// Bản 2: app mở ra là phóng to.
    public var schemaVersion = 2
    public var screenSize: CGSize
    public var windows: [DesktopWindow]
    public var preferences: DesktopPreferences

    public init(state: DesktopState, preferences: DesktopPreferences) {
        screenSize = state.screenSize
        windows = state.windows
        self.preferences = preferences
    }

    public func encoded() throws -> Data { try JSONEncoder().encode(self) }

    /// Ném lỗi khi file hỏng; nơi gọi giữ lại file hỏng và mở desktop trống.
    public init(decoding data: Data) throws {
        self = try JSONDecoder().decode(Self.self, from: data)
        guard (1...2).contains(schemaVersion) else { throw Failure.version(schemaVersion) }
        let rects = windows.flatMap { [$0.frame, $0.restoreFrame] }
        guard rects.allSatisfy({ $0.width > 0 && $0.height > 0 && ($0.minX + $0.minY + $0.width + $0.height).isFinite }) else {
            throw Failure.frame
        }
        // Gán lại để chạy phép kẹp trong didSet
        preferences.cursorSensitivity = preferences.cursorSensitivity.clamped(0.4, 2.5)
        preferences.dockIconSize = preferences.dockIconSize.clamped(32, 58)
        var web = 0
        windows = windows.reversed().filter { window in
            guard window.kind == .web else { return true }
            web += 1
            return web <= Self.maxWebPages
        }.reversed()
        if schemaVersion == 1 {
            // Bản cũ mở app trong cửa sổ nhỏ: phóng to một lần, từ lần ghi sau thì theo người dùng
            schemaVersion = 2
            for i in windows.indices { windows[i].maximizeOnce() }
        }
    }

    /// Desktop như lần trước, ở đúng cỡ màn hình đã lưu; gọi `setScreen` sau đó sẽ co theo màn hình mới.
    public var state: DesktopState {
        var state = DesktopState(windows: windows)
        state.sensitivity = preferences.cursorSensitivity
        state.assumeScreen(screenSize, scale: preferences.scale)
        return state
    }
}
