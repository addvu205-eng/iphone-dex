import DesktopCore
import GameController
import Testing
import UIKit
@testable import IphoneDex

private let sang = PointerInput.move(delta: CGPoint(x: 40, y: 0), dt: 0.01)

extension AppTests {
    @Test func chuotDiThangVanNhapDuocQuaAssistiveTouch() {
        let mouse = MouseInput()
        var seen: [PointerInput] = []
        mouse.onInput = { seen.append($0) }
        mouse.receive(sang, isDirect: true)
        #expect(mouse.isWorking && mouse.status.hasPrefix("Đang dùng"))
        // Nhấp ngay sau khi di, trước đây bị nuốt trong 0,4 giây
        mouse.receive(.down(.left), isDirect: false)
        mouse.receive(.up(.left), isDirect: false)
        #expect(seen == [sang, .down(.left), .up(.left)])
        // Chuột tắt khi đang giữ nút thì phải thả ra, và hướng dẫn hiện lại
        guard GCMouse.mice().isEmpty else { return }
        mouse.receive(.down(.right), isDirect: true)
        mouse.attach()
        #expect(seen.last == .cancel && !mouse.isWorking && mouse.status == "Chưa thấy chuột")
    }

    @Test func chuotChiDieuKhienDesktopKhiDangNoiManHinh() async throws {
        try await waitUntil { Session.phone?.view.window != nil }
        let ban = try Ban()
        let phone = try #require(Session.phone), connected = Session.isConnected
        defer {
            phone.mouse.attach()
            Session.isConnected = connected
            ban.dong()
        }
        phone.mouse.attach()
        Session.isConnected = true
        phone.closePage()
        try await waitUntil { phone.canType }
        let help = try #require(find(UIButton.self, in: phone.view) { $0.accessibilityLabel == "Cách nối chuột Bluetooth" })
        if GCMouse.mice().isEmpty { #expect(!help.isHidden) }

        var old = ban.desktop.state.cursor
        phone.mouse.receive(sang, isDirect: true)
        #expect(ban.desktop.state.cursor.x > old.x)
        #expect(help.isHidden)

        // Rút màn hình: desktop còn đó nhưng không ai nhìn thấy
        Session.isConnected = false
        old = ban.desktop.state.cursor
        phone.mouse.receive(sang, isDirect: true)
        #expect(ban.desktop.state.cursor == old)
    }

    @Test func caiDatTrenIphoneChiCachNoiChuot() throws {
        let page = PhoneSettings()
        page.loadViewIfNeeded()
        page.viewWillAppear(false)
        let table = try #require(page.tableView)
        #expect(page.tableView(table, titleForHeaderInSection: 0) == "Chuột Bluetooth")
        #expect(page.tableView(table, titleForFooterInSection: 0)?.contains("AssistiveTouch") == true)
        #expect(page.tableView(table, numberOfRowsInSection: 0) == 2)
        for step in ["AssistiveTouch", "Trợ năng", "Cảm ứng", "Thiết bị"] { #expect(MouseInput.guide.contains(step)) }
    }
}
