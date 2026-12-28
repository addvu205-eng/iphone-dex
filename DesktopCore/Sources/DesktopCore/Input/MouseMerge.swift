/// Một con chuột tới app bằng hai đường: GameController (thẳng) và AssistiveTouch.
/// Loại sự kiện nào đã đến thẳng thì từ đó bỏ đường kia; loại nào chưa thì vẫn nhận, vì iPhone có khi chỉ cho di mà không cho nút.
public struct MouseMerge: Sendable {
    private enum Kind: Hashable { case move, button(PointerButton) }
    private var direct: Set<Kind> = []
    /// Nút đang giữ, và có phải đường thẳng báo không.
    private var held: [PointerButton: Bool] = [:]

    public init() {}

    public var isHolding: Bool { !held.isEmpty }

    /// `false`: đường kia đã gửi rồi, bỏ qua.
    public mutating func accept(_ input: PointerInput, isDirect: Bool) -> Bool {
        let kind: Kind
        switch input {
        case .move: kind = .move
        case .scroll: return true  // chỉ có một đường
        case .down(let button), .up(let button): kind = .button(button)
        case .cancel:
            let count = held.count
            held = held.filter { $0.value != isDirect }
            return held.count < count
        }
        if isDirect { direct.insert(kind) } else if direct.contains(kind) { return false }
        switch input {
        case .down(let button):
            // Cú nhấp đầu tiên tới bằng cả hai đường. Cùng một đường báo lại nghĩa là lần nhả trước bị mất.
            let old = held.updateValue(isDirect, forKey: button)
            return old == nil || old == isDirect
        case .up(let button): return held.removeValue(forKey: button) != nil
        default: return true
        }
    }
}
