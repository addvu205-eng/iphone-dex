#if canImport(CoreGraphics)
import CoreGraphics  // iOS: CGPoint chỉ Equatable khi có dòng này
#endif
import Foundation

// Kiểu sự kiện chung theo contracts/events.md. Không ghi log TextEdit hay KeyPress.

public enum PointerButton: Sendable { case left, right }

public enum PointerInput: Equatable, Sendable {
    /// `delta` chưa gia tốc.
    case move(delta: CGPoint, dt: Double)
    case down(PointerButton), up(PointerButton)
    /// Dương: xuống, phải.
    case scroll(delta: CGPoint)
    /// Bỏ thao tác dở, không tính là nhấp.
    case cancel
}

public struct KeyModifiers: OptionSet, Sendable {
    public let rawValue: Int
    public init(rawValue: Int) { self.rawValue = rawValue }
    public static let shift = Self(rawValue: 1)
    public static let control = Self(rawValue: 2)
    public static let option = Self(rawValue: 4)
    public static let command = Self(rawValue: 8)
}

public struct PointerEvent: Equatable, Sendable {
    public enum Phase: Sendable { case move, down, up, cancel }
    public var phase: Phase
    public var button: PointerButton?
    public var clickCount: Int
    public var modifiers: KeyModifiers
    /// Tọa độ trong view nội dung.
    public var point: CGPoint

    public init(phase: Phase, button: PointerButton?, clickCount: Int, modifiers: KeyModifiers, point: CGPoint) {
        self.phase = phase
        self.button = button
        self.clickCount = clickCount
        self.modifiers = modifiers
        self.point = point
    }
}

/// Phần chữ thay đổi: xóa `deleteCount` ở cuối rồi chèn `insert`.
public struct TextEdit: Equatable, Sendable {
    /// Đơn vị UTF-16 như JavaScript, luôn rơi đúng biên `Character`.
    public var deleteCount: Int
    /// Dạng NFC.
    public var insert: String

    /// `nil` khi không đổi.
    public init?(from old: String, to new: String) {
        let old = old.precomposedStringWithCanonicalMapping
        let new = new.precomposedStringWithCanonicalMapping
        guard old != new else { return nil }
        let same = zip(old, new).prefix { $0 == $1 }.count
        deleteCount = old.dropFirst(same).utf16.count
        insert = String(new.dropFirst(same))
    }
}

public enum Key: Equatable, Sendable {
    case enter, tab, escape, backspace, delete, left, right, up, down, home, end
    case character(Character)
}

public struct KeyPress: Equatable, Sendable {
    public var key: Key
    public var modifiers: KeyModifiers

    public init(key: Key, modifiers: KeyModifiers = []) {
        self.key = key
        self.modifiers = modifiers
    }
}

public enum TextKind: String, Sendable { case text, multiline, email, url, number, password, code }

public struct WebTextTarget: Equatable, Sendable {
    public var kind: TextKind
    /// Lấy từ khung phía Swift, không lấy từ trang.
    public var host: String

    public init(kind: TextKind, host: String) {
        self.kind = kind
        self.host = host
    }
}
