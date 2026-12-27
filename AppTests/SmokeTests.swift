import Testing
import UIKit
import WebKit
@testable import IphoneDex

extension AppTests {
    @Test func moAppThayHuongDanVaMoDuocTrang() async throws {
        try await waitUntil { Session.phone?.view.window != nil }
        let phone = try #require(Session.phone)
        let button = try #require(find(UIButton.self, in: phone.view) { $0.configuration?.title?.hasPrefix("Đăng nhập Google") == true })
        button.sendActions(for: .primaryActionTriggered)
        try await waitUntil { find(WKWebView.self, in: phone.view) != nil }
        #expect(!phone.canType)
        phone.closePage()
        #expect(find(WKWebView.self, in: phone.view) == nil)
        #expect(WebTab.liveCount == 0)
    }

    @Test func chonCheDoManHinh() {
        let sizes = [CGSize(width: 720, height: 480), CGSize(width: 1280, height: 720), CGSize(width: 1920, height: 1080), CGSize(width: 3840, height: 2160)]
        #expect(ExternalSceneDelegate.bestMode(sizes, preferred: sizes[0]) == 2)
        #expect(ExternalSceneDelegate.bestMode(sizes, preferred: sizes[3]) == 2)
        #expect(ExternalSceneDelegate.bestMode(sizes, preferred: sizes[1]) == 1)
        #expect(ExternalSceneDelegate.bestMode([sizes[3]], preferred: sizes[3]) == nil)
    }

    /// Hộp hỏi bị bỏ rơi hay trả lời hai lần đều làm WebKit dừng app.
    @Test func hopHoiTraLoiDungMotLan() {
        var replies: [Bool] = []
        do {
            let answer = PhonePrompts.Answer(false) { replies.append($0) }
            answer(true)
            answer(false)
        }
        do { _ = PhonePrompts.Answer(false) { replies.append($0) } }
        #expect(replies == [true, false])
    }
}
