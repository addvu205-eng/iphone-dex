import Testing
import UIKit
import WebKit
@testable import IphoneDex

/// Chờ tối đa 20 giây cho tới khi điều kiện đúng.
@MainActor func waitUntil(_ condition: () -> Bool) async throws {
    for _ in 0..<200 where !condition() { try await Task.sleep(for: .milliseconds(100)) }
    try #require(condition())
}

@MainActor private func find<T: UIView>(_ type: T.Type, in view: UIView) -> T? {
    view as? T ?? view.subviews.lazy.compactMap { find(type, in: $0) }.first
}

@MainActor @Test func moAppRoiMoTrangWeb() async throws {
    var navigation: UINavigationController? {
        UIApplication.shared.connectedScenes
            .compactMap { ($0.delegate as? PhoneSceneDelegate)?.window?.rootViewController as? UINavigationController }.first
    }
    try await waitUntil { navigation?.topViewController is PhoneViewController }
    let phone = try #require(navigation?.topViewController)
    let button = try #require(find(UIButton.self, in: phone.view))
    button.sendActions(for: .primaryActionTriggered)
    try await waitUntil { navigation?.topViewController?.view is WKWebView }
}
