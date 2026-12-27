import UIKit

final class PhoneSceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options: UIScene.ConnectionOptions) {
        guard let scene = scene as? UIWindowScene else { return }
        window = UIWindow(windowScene: scene)
        window?.rootViewController = PhoneViewController()
        window?.makeKeyAndVisible()
    }

    func sceneDidBecomeActive(_ scene: UIScene) { Session.phone?.refresh() }

    func sceneWillResignActive(_ scene: UIScene) {
        Session.desktop.send(.cancel)
        Session.desktop.saveNow()
    }

    /// Khóa iPhone cũng đi qua đây: che desktop trước khi hệ thống chụp hình (FR-025).
    func sceneDidEnterBackground(_ scene: UIScene) {
        Session.desktop.isLocked = true
        Session.desktop.saveNow()
    }

    func sceneWillEnterForeground(_ scene: UIScene) { Session.desktop.isLocked = false }
}
