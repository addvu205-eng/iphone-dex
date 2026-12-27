import UIKit

final class ExternalSceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?
    private var observer: (any NSObjectProtocol)?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options: UIScene.ConnectionOptions) {
        guard let scene = scene as? UIWindowScene else { return }
        let screen = scene.screen
        screen.overscanCompensation = .none
        // Phải đổi trước khi có cửa sổ
        if let mode = Self.bestMode(screen.availableModes.map(\.size), preferred: screen.preferredMode?.size) { screen.currentMode = screen.availableModes[mode] }
        let window = UIWindow(windowScene: scene)
        self.window = window
        let desktop = Session.desktop
        // Màn hình cũ có thể chưa kịp nhả desktop
        desktop.view.window?.rootViewController = nil
        window.rootViewController = desktop
        window.isHidden = false  // không thành key: bàn phím ở lại iPhone
        observer = NotificationCenter.default.addObserver(forName: UIScreen.modeDidChangeNotification, object: screen, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { if let window = self?.window { window.frame = window.windowScene?.screen.bounds ?? window.frame } }
        }
        window.layoutIfNeeded()  // có cỡ rồi mới mở được trang chuyển từ iPhone sang
        Session.isConnected = true
    }

    func sceneDidDisconnect(_ scene: UIScene) {
        observer.map(NotificationCenter.default.removeObserver)
        guard window?.rootViewController === Session.desktop else { return }
        window?.rootViewController = nil
        window = nil
        Session.desktop.disconnected()
        Session.isConnected = false
    }

    /// `nil`: giữ mode hệ thống chọn. Đúng độ phân giải của màn hình thì nét nhất, tới cỡ 3440×1440 hay 2880×1800.
    /// Màn 4K vẽ quá nặng, vài adapter lại xin 720×480 nên bé và mờ: khi đó lấy mode lớn nhất tới 1200 dòng, ưu tiên đúng tỉ lệ để hình không méo.
    static func bestMode(_ sizes: [CGSize], preferred: CGSize?) -> Int? {
        if let preferred, preferred.height >= 720, preferred.width * preferred.height <= 5_200_000 { return sizes.firstIndex(of: preferred) }
        let usable = sizes.indices.filter { (720...1200).contains(sizes[$0].height) }
        let shaped = usable.filter { i in preferred.map { abs(sizes[i].width / sizes[i].height - $0.width / $0.height) < 0.05 } ?? false }
        return (shaped.isEmpty ? usable : shaped).max { sizes[$0].width * sizes[$0].height < sizes[$1].width * sizes[$1].height }
    }
}
