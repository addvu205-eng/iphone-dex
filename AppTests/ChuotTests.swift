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
        for isDirect in [true, false] {
            mouse.receive(.down(.right), isDirect: isDirect)
            mouse.attach()
            #expect(seen.last == .cancel && !mouse.isWorking && mouse.status == "Chưa thấy chuột")
        }
    }

    @Test func banhXeVanCuonKhiDiVaNhapDenThang() {
        let mouse = MouseInput()
        var seen: [PointerInput] = []
        mouse.onInput = { seen.append($0) }
        for input in [sang, .down(.left), .up(.left)] { mouse.receive(input, isDirect: true) }
        mouse.receive(.scroll(delta: CGPoint(x: 0, y: 5)), isDirect: false)
        #expect(seen.last == .scroll(delta: CGPoint(x: 0, y: 5)))
    }

    @Test func banhXeDangTroiKhongNuotCuNhap() throws {
        let gestures = try #require(MousePad().gestureRecognizers)
        let clicks = try #require(gestures.first { String(describing: type(of: $0)) == "MouseClicks" })
        let wheel = try #require(gestures.first { $0 is UIPanGestureRecognizer })
        #expect(!clicks.canBePrevented(by: wheel))
    }

    @Test func chuotTatKhiHopHoiDangMoThiThaCuaSo() async throws {
        try await waitUntil { Session.phone?.view.window != nil }
        guard GCMouse.mice().isEmpty else { return }
        let ban = try Ban()
        let phone = try #require(Session.phone), connected = Session.isConnected
        defer {
            Session.isConnected = connected
            ban.dong()
        }
        Session.isConnected = true
        phone.closePage()
        try await waitUntil { phone.canType }
        ban.desktop.open(.files)
        let frame = try #require(ban.desktop.state.windows.last).frame
        ban.di(CGPoint(x: frame.maxX - 60, y: frame.minY + 12))
        phone.mouse.receive(.down(.left), isDirect: false)
        #expect(ban.desktop.state.isDragging)

        PhonePrompts.alert("Hỏi", "Trang web hỏi khi đang kéo cửa sổ")
        #expect(!phone.canType)
        phone.mouse.attach()
        #expect(!ban.desktop.state.isDragging)
        try await waitUntil { phone.presentedViewController?.isBeingPresented == false }
        phone.dismiss(animated: false)
        try await waitUntil { phone.canType }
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

    @Test func chuDangGhepDuocChotTruocKhiRoiO() throws {
        let keyboard = KeyboardInput()
        let field = try #require(find(UITextView.self, in: keyboard))
        let marked = "việt", end = NSRange(location: marked.utf16.count, length: 0)
        var edits: [TextEdit] = [], keys: [KeyPress] = []
        let web = WebTextTarget(kind: .text, host: "mau.test")
        keyboard.setTarget(.web(web, onEdit: { edit, _ in edits.append(edit) }, onKey: { keys.append($0) }))
        field.setMarkedText(marked, selectedRange: end)
        keyboard.press(KeyPress(key: .tab))
        #expect(edits.map(\.insert) == [marked] && keys == [KeyPress(key: .tab)])

        // Nhấp chỗ khác: ô của app phải biết chữ đã đổi thì mới lưu
        let view = DesktopTextView()
        var changes = 0
        keyboard.setTarget(.native(view, onChange: { changes += 1 }, onKey: { _ in false }))
        field.setMarkedText(marked, selectedRange: end)
        keyboard.commit()
        #expect(field.markedTextRange == nil && view.text == marked && changes > 0)
    }

    @Test func nutReturnOOMatKhauGuiEnter() throws {
        let keyboard = KeyboardInput()
        var keys: [KeyPress] = []
        keyboard.setTarget(.web(WebTextTarget(kind: .password, host: "mau.test"), onEdit: { _, _ in }, onKey: { keys.append($0) }))
        let secure = try #require(find(UITextField.self, in: keyboard))
        #expect(secure.delegate?.textFieldShouldReturn?(secure) == false)
        #expect(keys == [KeyPress(key: .enter)])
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
