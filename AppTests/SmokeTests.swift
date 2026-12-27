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
        // Màn 27 inch 2K, 34 inch siêu rộng, màn di động 16 inch: đúng độ phân giải của màn
        for size in [CGSize(width: 2560, height: 1440), CGSize(width: 3440, height: 1440), CGSize(width: 2560, height: 1600)] {
            #expect(ExternalSceneDelegate.bestMode(sizes + [size], preferred: size) == 4)
        }
        // Lớn quá thì lấy mode nhỏ hơn cùng tỉ lệ, không kéo méo hình
        let wide = [CGSize(width: 1920, height: 1200), CGSize(width: 2560, height: 1080), CGSize(width: 5120, height: 2160)]
        #expect(ExternalSceneDelegate.bestMode(wide, preferred: wide[2]) == 1)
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
