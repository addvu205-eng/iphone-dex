import Testing
import UIKit
@testable import IphoneDex

extension AppTests {
    /// Chỉ để đo, không ghép vào bản chính.
    @Test func thuWiki() async throws {
        let ban = try Ban()
        defer { ban.dong() }
        for (i, viewport) in ["app", "app"].enumerated() {
            let browser = try #require(ban.desktop.open(.web, "https://vi.wikipedia.org/") as? BrowserView)
            let web = browser.current.webView
            if viewport != "app" { browser.current.viewport = viewport }
            let start = Date()
            for _ in 0..<25 {
                try await Task.sleep(for: .seconds(1))
                let state = try? await web.evaluateJavaScript("JSON.stringify([document.readyState, document.body?.innerText.length, visualViewport.width, document.documentElement.clientWidth, [...document.querySelectorAll('#mp-tfa a, #mp-tfa p, #mp-tfa')].slice(0, 6).map(x => { const r = document.createRange(), t = [...x.childNodes].find(n => n.nodeType === 3 && n.data.trim()); if (!t) return 0; r.selectNodeContents(t); return [x.localName, r.getClientRects()[0]?.height] })])") as? String
                print("DO \(i) \(viewport) \(Int(Date().timeIntervalSince(start)))s tải \(web.isLoading) \(web.estimatedProgress) \(state ?? "không trả lời")")
                if !web.isLoading, web.estimatedProgress == 1 { break }
            }
            try await Task.sleep(for: .seconds(2))
            try ban.chup("wiki-\(i)")
            for item in ban.desktop.state.windows { ban.desktop.close(item.id) }
        }
    }
}
