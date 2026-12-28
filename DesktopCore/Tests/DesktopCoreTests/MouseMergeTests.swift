import DesktopCore
import Foundation
import Testing

private let move = PointerInput.move(delta: CGPoint(x: 1, y: 0), dt: 0.01), scroll = PointerInput.scroll(delta: CGPoint(x: 0, y: 1))

@Test func chuotChiDiThangThiNhapVaCuonQuaAssistiveTouch() {
    var merge = MouseMerge()
    #expect(merge.accept(move, isDirect: true) == true)
    #expect(merge.accept(move, isDirect: false) == false)
    // Nhấp, cuộn ngay sau khi di vẫn phải nhận
    for input in [PointerInput.down(.left), .up(.left), .down(.right), .up(.right), scroll] { #expect(merge.accept(input, isDirect: false) == true) }
}

@Test func nutDenThangThiBoDuongKia() {
    var merge = MouseMerge()
    #expect(merge.accept(.down(.left), isDirect: true) == true)
    #expect(merge.accept(.down(.left), isDirect: false) == false)
    #expect(merge.accept(.up(.left), isDirect: true) == true)
    #expect(merge.accept(.up(.left), isDirect: false) == false)
    // Từng nút một: nút phải chưa đến thẳng thì vẫn nhận
    #expect(merge.accept(.down(.right), isDirect: false) == true)
    #expect(merge.accept(scroll, isDirect: true) == true)
    #expect(merge.accept(scroll, isDirect: false) == false)
}

@Test func cuNhapDauTienQuaHaiDuongChiTinhMotLan() {
    var merge = MouseMerge()
    #expect(merge.accept(.down(.left), isDirect: false) == true)
    #expect(merge.accept(.down(.left), isDirect: true) == false)
    #expect(merge.accept(.up(.left), isDirect: false) == false)
    #expect(merge.accept(.up(.left), isDirect: true) == true)
}

@Test func matLanNhaKhongLamMatCuNhapSau() {
    var merge = MouseMerge()
    #expect(merge.accept(.down(.left), isDirect: true) == true)
    #expect(merge.accept(.down(.left), isDirect: true) == true)
    #expect(merge.accept(.up(.left), isDirect: true) == true)
    #expect(merge.accept(.up(.left), isDirect: true) == false)
}

@Test func bietDangGiuNutDuToiBangDuongNao() {
    for isDirect in [true, false] {
        var merge = MouseMerge()
        #expect(!merge.isHolding)
        #expect(merge.accept(.down(.left), isDirect: isDirect) == true)
        #expect(merge.isHolding)
        #expect(merge.accept(.up(.left), isDirect: isDirect) == true)
        #expect(!merge.isHolding)
    }
}

@Test func huyChiBoNutCuaDuongDo() {
    var merge = MouseMerge()
    #expect(merge.accept(.cancel, isDirect: false) == false)
    #expect(merge.accept(.down(.left), isDirect: true) == true)
    #expect(merge.accept(.cancel, isDirect: false) == false)
    #expect(merge.accept(.cancel, isDirect: true) == true)
    #expect(merge.accept(.up(.left), isDirect: true) == false)
}
