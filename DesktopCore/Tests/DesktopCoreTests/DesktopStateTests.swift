@testable import DesktopCore
import Foundation
import Testing

private let size = CGSize(width: 1000, height: 640)

/// Màn hình 1440×900, thanh menu 29, Dock 85: vùng làm việc 1440×786.
private func desktop(_ kinds: WindowKind...) -> DesktopState {
    var state = DesktopState()
    state.setScreen(CGSize(width: 1440, height: 900), topInset: 29, bottomInset: 85)
    for kind in kinds { state.open(kind, title: "\(kind)", size: size) }
    return state
}

/// Đưa con trỏ tới đúng điểm, đi chậm để hệ số luôn là 0,85.
private func point(_ state: inout DesktopState, to target: CGPoint) {
    let gain = 0.85 * state.unit
    let delta = CGPoint(x: (target.x - state.cursor.x) / gain, y: (target.y - state.cursor.y) / gain)
    state.moveCursor(by: delta, dt: 1e6)
}

private func near(_ a: CGRect, _ b: CGRect) -> Bool {
    abs(a.minX - b.minX) + abs(a.minY - b.minY) + abs(a.width - b.width) + abs(a.height - b.height) < 0.01
}

@Test func conTroKhongRaNgoaiManHinh() {
    var state = desktop()
    for delta in [CGPoint(x: -1e9, y: -1e9), CGPoint(x: 1e9, y: 1e9), CGPoint(x: CGFloat.nan, y: 1), CGPoint(x: CGFloat.infinity, y: 0)] {
        for dt in [0.016, 0, -1, .nan] {
            state.moveCursor(by: delta, dt: dt)
            #expect((0...1440).contains(state.cursor.x) && (0...900).contains(state.cursor.y))
        }
    }
}

@Test func diNhanhThiXaHon() {
    var (slow, fast) = (desktop(), desktop())
    slow.moveCursor(by: CGPoint(x: 10, y: 0), dt: 1)
    fast.moveCursor(by: CGPoint(x: 10, y: 0), dt: 0.001)
    #expect(abs(slow.cursor.x - 728.5) < 0.01)
    #expect(abs(fast.cursor.x - 744) < 0.01)
    slow.sensitivity = 99
    #expect(slow.sensitivity == 2.5)
}

@Test func lopCuaSoVaCuaSoDangDung() throws {
    var state = desktop(.web, .notes, .files)
    let ids = state.windows.map(\.id)
    #expect(state.activeWindowID == ids[2])
    state.focus(ids[0])
    #expect(state.windows.map(\.id) == [ids[1], ids[2], ids[0]])
    state.minimize(ids[0])
    #expect(state.activeWindowID == ids[2])
    state.cycle()
    #expect(state.activeWindowID == ids[1])
    state.close(ids[1])
    state.minimize(ids[2])
    #expect(state.activeWindowID == nil)
    // Điểm giữa màn hình không trúng cửa sổ đã thu nhỏ
    #expect(state.hitTest(CGPoint(x: 720, y: 400)) == .desktop)
}

@Test func thuNhoRoiMoLaiVeDungTrangThai() throws {
    var state = desktop(.web)
    let id = state.windows[0].id
    let original = state.windows[0].frame
    state.toggle(id, .snappedLeft)
    #expect(state.windows[0].frame == CGRect(x: 0, y: 29, width: 720, height: 786))
    state.toggle(id, .maximized)
    state.minimize(id)
    state.minimize(id)
    #expect(state.windows[0].preMinimizeState == .maximized)
    state.focus(id)
    #expect(state.windows[0].frame == state.maximizedArea)
    state.toggle(id, .maximized)
    #expect(state.windows[0].presentation == .normal)
    #expect(state.windows[0].frame == original)
}

@Test func doiCoKhongNhoHonMucToiThieu() throws {
    var state = desktop(.web)
    let id = state.windows[0].id
    let frame = state.windows[0].frame
    #expect(state.hitTest(CGPoint(x: frame.minX, y: frame.midY)) == .resize(id, .left))
    #expect(state.hitTest(CGPoint(x: frame.minX, y: frame.maxY - 10)) == .resize(id, [.left, .bottom]))
    #expect(state.hitTest(CGPoint(x: frame.midX, y: frame.midY)) == .window(id))

    point(&state, to: CGPoint(x: frame.minX, y: frame.midY))
    state.beginDrag(id, edges: .left)
    point(&state, to: CGPoint(x: frame.minX + 50, y: frame.midY))
    #expect(near(state.windows[0].frame, CGRect(x: frame.minX + 50, y: frame.minY, width: 950, height: 640)))
    point(&state, to: CGPoint(x: 1440, y: frame.midY))
    #expect(abs(state.windows[0].frame.width - 320) < 0.01)
    #expect(abs(state.windows[0].frame.maxX - frame.maxX) < 0.01)
    state.endDrag()
    #expect(state.windows[0].presentation == .normal)
}

@Test func keoChamMepThiBamCanhVaKeoRaThiVeCoCu() throws {
    var state = desktop(.web)
    let id = state.windows[0].id
    let original = state.windows[0].frame
    let grip = CGPoint(x: original.minX + 250, y: original.minY + 20)
    point(&state, to: grip)
    state.beginDrag(id)
    #expect(state.snapPreview == nil)
    point(&state, to: CGPoint(x: 0, y: 400))
    #expect(state.snapPreview == CGRect(x: 0, y: 29, width: 720, height: 786))
    state.endDrag()
    #expect(state.windows[0].presentation == .snappedLeft)
    #expect(state.snapPreview == nil)

    // Nắm ở 1/4 chiều rộng, kéo ra: con trỏ vẫn ở 1/4 của cửa sổ cỡ cũ
    point(&state, to: CGPoint(x: 180, y: 40))
    state.beginDrag(id)
    point(&state, to: CGPoint(x: 184, y: 40))
    #expect(state.windows[0].presentation == .snappedLeft)
    point(&state, to: CGPoint(x: 600, y: 200))
    #expect(state.windows[0].presentation == .normal)
    #expect(abs(state.windows[0].frame.width - 1000) < 0.01)
    #expect(abs((600 - state.windows[0].frame.minX) / 1000 - 0.25) < 0.01)
    state.endDrag()
}

@Test func thanhTieuDeLuonVoiToi() {
    var state = desktop(.web)
    let id = state.windows[0].id
    point(&state, to: CGPoint(x: state.windows[0].frame.minX + 5, y: state.windows[0].frame.minY + 5))
    state.beginDrag(id)
    point(&state, to: CGPoint(x: 1425, y: 900))
    #expect(state.windows[0].frame.minX <= 1360)
    #expect(state.windows[0].frame.minY <= 815 - 52)
    // Rút cáp giữa lúc kéo: cửa sổ ở nguyên, không còn kẹt kéo
    let frame = state.windows[0].frame
    state.cancelDrag()
    point(&state, to: CGPoint(x: 100, y: 100))
    #expect(state.windows[0].frame == frame)
    #expect(!state.isDragging)
}

@Test func doiManHinhThiCuaSoVanTrongVungNhin() {
    var state = desktop(.web, .notes, .files)
    state.toggle(state.windows[2].id, .maximized)
    let before = state
    state.setScreen(CGSize(width: 1440, height: 900), topInset: 29, bottomInset: 85)
    #expect(state == before)
    state.setScreen(CGSize(width: 0, height: 900))
    #expect(state == before)

    state.setScreen(CGSize(width: 720, height: 300), topInset: 29, bottomInset: 85)
    #expect(state.windows[2].frame == state.maximizedArea)
    for window in state.windows.prefix(2) { #expect(state.shows(window.frame)) }
    #expect((0...720).contains(state.cursor.x))
}

/// Các cỡ màn hình rời hay gặp, từ 12 inch 3:2 tới siêu rộng 34 inch, ở mọi cỡ giao diện.
@Test(arguments: [(1366, 768), (1920, 1080), (1920, 1200), (2160, 1440), (2560, 1440), (2560, 1600), (2560, 1080), (3440, 1440), (1280, 1024)], [0.7, 0.85, 1, 1.2])
func vuaMoiManHinh(_ screen: (Int, Int), _ scale: Double) {
    var state = DesktopState()
    state.setScreen(CGSize(width: screen.0, height: screen.1), scale: scale, topInset: 29, bottomInset: 83)
    // Đủ chỗ cho mọi thứ, chữ 13 không nhỏ hơn 8 điểm
    #expect(state.screenSize.width / state.unit >= 1199 && state.screenSize.height / state.unit >= 674)
    #expect(13 * state.unit > 8)
    let id = state.open(.web, title: "", size: CGSize(width: 1040, height: 680))
    #expect(state.shows(state.window(id)!.frame))
}

/// Phóng to là phủ từ dưới thanh menu tới tận đáy, đổi màn hình, đổi cỡ giao diện hay mở lại app vẫn vậy.
@Test(arguments: [(1366, 768), (1920, 1200), (2560, 1440), (2560, 1080), (3440, 1440), (1280, 1024)], [0.7, 1, 1.2])
func phongToPhuTanDay(_ screen: (Int, Int), _ scale: Double) throws {
    var state = desktop(.web)
    let id = state.windows[0].id, ratio = state.windows[0].frame.width / state.unit
    state.toggle(id, .maximized)
    #expect(state.windows[0].frame == CGRect(x: 0, y: 29, width: 1440, height: 871))
    let size = CGSize(width: screen.0, height: screen.1)
    func covers(_ state: DesktopState) -> Bool {
        let frame = state.windows[0].frame
        return state.windows[0].presentation == .maximized
            && near(frame, CGRect(x: 0, y: 29 * state.unit, width: size.width, height: size.height - 29 * state.unit))
    }
    state.setScreen(size, scale: scale, topInset: 29, bottomInset: 80)
    #expect(covers(state))
    var preferences = DesktopPreferences()
    preferences.scale = scale
    var again = try DesktopLayout(decoding: DesktopLayout(state: state, preferences: preferences).encoded()).state
    again.setScreen(size, scale: scale, topInset: 29, bottomInset: 80)
    #expect(covers(again))
    // Kéo thanh tiêu đề: về cỡ vừa, con trỏ vẫn nằm trên cửa sổ
    point(&again, to: CGPoint(x: size.width * 0.7, y: 40 * again.unit))
    again.beginDrag(id)
    point(&again, to: CGPoint(x: size.width * 0.6, y: 200 * again.unit))
    let frame = again.windows[0].frame
    #expect(again.windows[0].presentation == .normal && frame.contains(again.cursor))
    #expect(abs(frame.width / again.unit - ratio) < 0.01 && frame.width < size.width)
}

@Test func manSieuRongKhongPhongToVaCuaSoGiuCho() {
    var state = DesktopState()
    state.setScreen(CGSize(width: 1920, height: 1080), topInset: 29, bottomInset: 83)
    let id = state.open(.files, title: "", size: CGSize(width: 800, height: 500)), old = state.window(id)!.frame, unit = state.unit
    // Rộng thêm mà cao như cũ: chữ và cửa sổ giữ cỡ, vẫn nằm giữa
    state.setScreen(CGSize(width: 2560, height: 1080), topInset: 29, bottomInset: 83)
    var now = state.window(id)!.frame
    #expect(state.unit == unit && abs(now.width - old.width) < 0.01 && abs(now.midX - 1280) < 0.01)
    // Chọn cỡ nhỏ: cửa sổ nhỏ theo, tâm không đổi
    state.setScreen(CGSize(width: 2560, height: 1080), scale: 0.7, topInset: 29, bottomInset: 83)
    now = state.window(id)!.frame
    #expect(abs(now.width - old.width * 0.7) < 0.01 && abs(now.midX - 1280) < 0.01)
}

private extension DesktopState {
    /// So từng mép: `CGRect.contains` trên Linux trượt chỉ vì sai số làm tròn.
    func shows(_ rect: CGRect) -> Bool {
        rect.minX >= workArea.minX - 0.01 && rect.minY >= workArea.minY - 0.01 && rect.maxX <= workArea.maxX + 0.01 && rect.maxY <= workArea.maxY + 0.01
    }
}
