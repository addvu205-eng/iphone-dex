import DesktopCore
import Foundation
import Testing

private func p(_ x: CGFloat, _ y: CGFloat = 0) -> CGPoint { CGPoint(x: x, y: y) }
private let click: [PointerInput] = [.down(.left), .up(.left)]

private func deltas(_ inputs: [PointerInput]) -> CGFloat {
    inputs.reduce(0) { if case .move(let delta, _) = $1 { $0 + delta.x } else { $0 } }
}

@Test func chamNhanhLaNhap() {
    var pad = Touchpad()
    #expect(pad.began(id: 1, at: p(0), time: 0) == [])
    #expect(pad.moved([1: p(6)], time: 0.1) == [])
    #expect(pad.ended(id: 1, time: 0.25) == click)
    // Chạm lại nhanh vẫn là nhấp, để thành nhấp đúp
    _ = pad.began(id: 2, at: p(0), time: 0.4)
    #expect(pad.ended(id: 2, time: 0.5) == click)
}

@Test func giuLauKhongPhaiNhap() {
    var pad = Touchpad()
    _ = pad.began(id: 1, at: p(0), time: 0)
    #expect(pad.ended(id: 1, time: 0.26) == [])
}

@Test func diConTro() {
    var pad = Touchpad()
    _ = pad.began(id: 1, at: p(0), time: 0)
    #expect(pad.moved([1: p(3)], time: 0.05) == [])
    let first = pad.moved([1: p(10)], time: 0.1)
    #expect(first == [.move(delta: p(10), dt: 0.1)])
    #expect(deltas(first + pad.moved([1: p(11)], time: 0.2)) == 11)
    #expect(pad.ended(id: 1, time: 0.21) == [])
    // Sau 0,25 giây, nhích một chút cũng gửi
    _ = pad.began(id: 1, at: p(0), time: 1)
    #expect(deltas(pad.moved([1: p(1)], time: 1.3)) == 1)
}

@Test func nhapRoiGiuDeKeo() {
    var pad = Touchpad()
    _ = pad.began(id: 1, at: p(0), time: 0)
    _ = pad.ended(id: 1, time: 0.1)
    _ = pad.began(id: 1, at: p(0), time: 0.35)
    #expect(pad.moved([1: p(5)], time: 1) == [])
    let start = pad.moved([1: p(9)], time: 1.1)
    #expect(start.first == .down(.left) && deltas(start) == 9)
    #expect(pad.began(id: 2, at: p(50), time: 1.2) == [])
    #expect(pad.ended(id: 1, time: 1.3) == [.up(.left)])
    // Chờ quá 0,3 giây thì chỉ là di
    _ = pad.began(id: 1, at: p(0), time: 2)
    _ = pad.ended(id: 1, time: 2.1)
    _ = pad.began(id: 1, at: p(0), time: 2.5)
    #expect(pad.moved([1: p(9)], time: 2.6).first != .down(.left))
}

@Test func haiNgonLaCuonHoacNhapPhai() {
    var pad = Touchpad()
    _ = pad.began(id: 1, at: p(0, 100), time: 0)
    _ = pad.began(id: 2, at: p(50, 100), time: 0.02)
    #expect(pad.ended(id: 1, time: 0.1) == [])
    #expect(pad.ended(id: 2, time: 0.12) == [.down(.right), .up(.right)])

    _ = pad.began(id: 1, at: p(0, 100), time: 1)
    _ = pad.began(id: 2, at: p(50, 100), time: 1)
    // Vuốt lên: cuộn xuống, nên dương
    #expect(pad.moved([1: p(0, 80), 2: p(50, 80)], time: 1.1) == [.scroll(delta: p(0, 20))])
    // Ngón còn lại không làm con trỏ nhảy, ngón thứ ba bị bỏ qua
    #expect(pad.ended(id: 1, time: 1.2) == [])
    #expect(pad.moved([2: p(90, 10)], time: 1.3) == [])
    #expect(pad.ended(id: 2, time: 1.4) == [])
    _ = pad.began(id: 3, at: p(0), time: 2)
    #expect(pad.ended(id: 3, time: 2.1) == click)
}

@Test func dangDiThemNgonThiCuon() {
    var pad = Touchpad()
    _ = pad.began(id: 1, at: p(0), time: 0)
    _ = pad.moved([1: p(20)], time: 0.1)
    _ = pad.began(id: 2, at: p(40), time: 0.2)
    #expect(pad.moved([1: p(20, -3), 2: p(40, -3)], time: 0.3) == [.scroll(delta: p(0, 3))])
}

@Test func biNgatThiHuyKhongNhap() {
    var pad = Touchpad()
    #expect(pad.cancelled() == [])
    _ = pad.began(id: 1, at: p(0), time: 0)
    _ = pad.ended(id: 1, time: 0.1)
    _ = pad.began(id: 1, at: p(0), time: 0.2)
    _ = pad.moved([1: p(30)], time: 0.3)
    #expect(pad.cancelled() == [.cancel])
    #expect(pad.ended(id: 1, time: 0.4) == [])
}
