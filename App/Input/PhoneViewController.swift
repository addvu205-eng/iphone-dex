import DesktopCore
import UIKit

/// Màn iPhone: hướng dẫn khi chưa nối màn hình, touchpad và bàn phím khi đã nối, và trang "Mở trên iPhone".
final class PhoneViewController: UIViewController {
    private let guide = UIScrollView()
    private let padArea = UIView()
    let touchpad = TouchpadView()
    let mouse = MouseInput()
    private let hostLabel = UILabel()
    private let hint = UILabel()
    private var accessory: UISceneAccessoryRegistration?
    private var page: PhonePage?
    private lazy var keyboardButton = make("keyboard", "Bàn phím") { [weak self] in
        guard let keyboard = self?.keyboard else { return }
        keyboard.showsKeyboard.toggle()
    }
    private lazy var pageButton = make("iphone", "Mở trên iPhone", text: "Mở trên iPhone") { Session.desktop.openOnPhone() }
    private var keyboard: KeyboardInput { Session.desktop.keyboard }

    override var prefersStatusBarHidden: Bool { Session.isConnected && page == nil }
    override var prefersHomeIndicatorAutoHidden: Bool { Session.isConnected }
    override var preferredScreenEdgesDeferringSystemGestures: UIRectEdge { Session.isConnected ? .all : [] }

    override func viewDidLoad() {
        super.viewDidLoad()
        Session.phone = self
        view.backgroundColor = .systemBackground
        buildGuide()
        buildPad()
        view.addSubview(keyboard)
        let send: (PointerInput) -> Void = { Session.desktop.send($0) }
        touchpad.onInput = send
        mouse.onInput = send
        mouse.onChange = { Session.desktop.settingsChanged() }
        keyboard.onChange = { [weak self] in self?.updateHost() }
        // Từ iOS 27 phải đăng ký thì mới có màn hình riêng; giữ kết quả thì đăng ký còn hiệu lực
        let configuration = UISceneConfiguration(name: nil, sessionRole: .windowExternalDisplayNonInteractive)
        configuration.delegateClass = ExternalSceneDelegate.self
        accessory = registerSceneAccessory(.externalNonInteractive(sceneConfiguration: configuration))
        connectionChanged()
    }

    func connectionChanged() {
        guard isViewLoaded else { return }
        UIApplication.shared.isIdleTimerDisabled = Session.isConnected
        if Session.isConnected, page?.isStandalone == true { closePage() }
        padArea.isHidden = !Session.isConnected
        guide.isHidden = Session.isConnected
        setNeedsStatusBarAppearanceUpdate()
        setNeedsUpdateOfHomeIndicatorAutoHidden()
        setNeedsUpdateOfScreenEdgesDeferringSystemGestures()
        refresh()
    }

    /// Lấy lại bàn phím sau khi hộp hỏi đóng hoặc app được mở lại.
    func refresh() {
        guard isViewLoaded, page == nil else { return }
        if Session.isConnected { keyboard.refresh() } else { view.endEditing(true) }
        updateHost()
    }

    /// Hộp hỏi hoặc trang trên iPhone đang cần bàn phím thì ô ẩn không được giành.
    var canType: Bool { Session.isConnected && page == nil && presentedViewController == nil }

    private func updateHost() {
        if let web = keyboard.webTarget {
            hostLabel.text = (web.kind == .password ? "Mật khẩu cho " : "Đang gõ vào ") + web.host
        } else {
            hostLabel.text = keyboard.isTyping ? "Đang gõ vào \(Session.desktop.activeTitle)" : nil
        }
        pageButton.isEnabled = Session.desktop.activeWeb != nil
        keyboardButton.isEnabled = keyboard.isTyping
    }

    // MARK: Touchpad

    /// Lề hẹp để đủ năm nút trên màn rộng 393 của iPhone 15.
    private static let keyInsets = NSDirectionalEdgeInsets(top: 8, leading: 8, bottom: 8, trailing: 8)
    private func make(_ symbol: String, _ name: String, text: String? = nil, _ action: @escaping () -> Void) -> UIButton {
        var configuration = UIButton.Configuration.gray()
        configuration.image = UIImage(systemName: symbol)
        configuration.title = text
        configuration.imagePadding = 6
        configuration.contentInsets = Self.keyInsets
        configuration.titleLineBreakMode = .byTruncatingTail
        configuration.cornerStyle = .large
        let button = UIButton(configuration: configuration, primaryAction: UIAction { _ in action() })
        button.accessibilityLabel = name
        return button
    }

    private func buildPad() {
        padArea.frame = view.bounds
        padArea.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(padArea)
        touchpad.backgroundColor = .secondarySystemBackground
        touchpad.round(28)
        hint.text = "Một ngón: di, chạm để nhấp\nHai ngón: cuộn, chạm để nhấp phải\nChạm rồi giữ kéo: kéo thả"
        hint.numberOfLines = 0
        hint.textAlignment = .center
        hint.font = .preferredFont(forTextStyle: .footnote)
        hint.adjustsFontForContentSizeCategory = true
        hint.textColor = .secondaryLabel
        hostLabel.font = .preferredFont(forTextStyle: .footnote)
        hostLabel.adjustsFontForContentSizeCategory = true
        hostLabel.textAlignment = .center
        // Tên miền dài thì cắt phần đầu, để luôn thấy tên miền thật ở cuối
        hostLabel.lineBreakMode = .byTruncatingHead
        let escape = key("Esc", .escape), tab = key("Tab", .tab), enter = make("return", "Enter") { Session.desktop.keyboard.press(KeyPress(key: .enter)) }
        let row = UIStackView(arrangedSubviews: [keyboardButton, escape, tab, enter, pageButton])
        row.spacing = 6
        let stack = UIStackView(arrangedSubviews: [touchpad, hostLabel, row])
        stack.axis = .vertical
        stack.spacing = 10
        stack.translatesAutoresizingMaskIntoConstraints = false
        hint.translatesAutoresizingMaskIntoConstraints = false
        padArea.addSubview(stack)
        touchpad.addSubview(hint)
        pageButton.setContentHuggingPriority(.defaultLow, for: .horizontal)
        for button in [keyboardButton, escape, tab, enter] {
            button.setContentHuggingPriority(.required - 1, for: .horizontal)
            button.setContentCompressionResistancePriority(.required, for: .horizontal)
            button.widthAnchor.constraint(greaterThanOrEqualToConstant: 44).isActive = true
        }
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: padArea.safeAreaLayoutGuide.topAnchor, constant: 8),
            stack.leadingAnchor.constraint(equalTo: padArea.leadingAnchor, constant: 12),
            stack.trailingAnchor.constraint(equalTo: padArea.trailingAnchor, constant: -12),
            stack.bottomAnchor.constraint(equalTo: view.keyboardLayoutGuide.topAnchor, constant: -8),
            row.heightAnchor.constraint(equalToConstant: 48),
            hint.centerXAnchor.constraint(equalTo: touchpad.centerXAnchor),
            hint.centerYAnchor.constraint(equalTo: touchpad.centerYAnchor),
            hint.widthAnchor.constraint(lessThanOrEqualTo: touchpad.widthAnchor, constant: -32),
        ])
    }

    private func key(_ title: String, _ key: Key) -> UIButton {
        var configuration = UIButton.Configuration.gray()
        configuration.title = title
        configuration.contentInsets = Self.keyInsets
        configuration.cornerStyle = .large
        return UIButton(configuration: configuration, primaryAction: UIAction { _ in Session.desktop.keyboard.press(KeyPress(key: key)) })
    }

    // MARK: Hướng dẫn (FR-009)

    private func buildGuide() {
        guide.frame = view.bounds
        guide.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(guide)
        func label(_ text: String, _ style: UIFont.TextStyle, _ color: UIColor = .label) -> UILabel {
            let label = UILabel()
            label.text = text
            label.numberOfLines = 0
            label.font = .preferredFont(forTextStyle: style)
            label.adjustsFontForContentSizeCategory = true
            label.textColor = color
            return label
        }
        let picture = UIImageView(image: UIImage(systemName: "display", withConfiguration: UIImage.SymbolConfiguration(pointSize: 72, weight: .light)))
        picture.contentMode = .left
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? ""
        let open = UIButton(configuration: .borderedProminent(), primaryAction: UIAction(title: "Đăng nhập Google trên iPhone") { [weak self] _ in
            self?.openStandalone(URL(string: "https://mail.google.com/")!)
        })
        let stack = UIStackView(arrangedSubviews: [
            picture,
            label("Nối iPhone với màn hình", .largeTitle),
            label("1. Cắm hub USB-C vào iPhone.\n2. Nối dây HDMI từ hub sang màn hình, chọn đúng cổng HDMI trên màn hình.\n3. Giữ app này mở. Desktop tự hiện trên màn hình rời, iPhone thành touchpad.", .body),
            label("Màn hình chỉ chiếu lại iPhone thì rút dây, mở lại app rồi cắm lại. Hub cần có HDMI; dây sạc thường không ra hình.", .body, .secondaryLabel),
            label("Nên đăng nhập trước bằng cách chạm trên iPhone. Lên màn hình rời vẫn còn đăng nhập.", .body, .secondaryLabel),
            open,
            label("Bản \(version)", .footnote, .secondaryLabel),
        ])
        stack.axis = .vertical
        stack.spacing = 20
        stack.translatesAutoresizingMaskIntoConstraints = false
        guide.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: guide.contentLayoutGuide.topAnchor, constant: 32),
            stack.bottomAnchor.constraint(equalTo: guide.contentLayoutGuide.bottomAnchor, constant: -24),
            stack.leadingAnchor.constraint(equalTo: view.layoutMarginsGuide.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: view.layoutMarginsGuide.trailingAnchor),
        ])
    }

    // MARK: Trang trên iPhone (FR-007)

    private func openStandalone(_ url: URL) {
        let web = WebTab()
        web.load(URLRequest(url: url))
        show(web, standalone: true) { web.close() }
    }

    func show(_ web: WebTab, standalone: Bool = false, done: @escaping () -> Void) {
        closePage()
        view.endEditing(true)
        let page = PhonePage(web, isStandalone: standalone)
        page.onDone = { [weak self] in self?.closePage() }
        page.onClosed = done
        self.page = page
        addChild(page)
        page.view.frame = view.bounds
        page.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(page.view)
        page.didMove(toParent: self)
        setNeedsStatusBarAppearanceUpdate()
    }

    func closePage() {
        guard let page else { return }
        self.page = nil
        page.view.endEditing(true)
        page.willMove(toParent: nil)
        page.view.removeFromSuperview()
        page.removeFromParent()
        page.release()
        page.onClosed?()
        setNeedsStatusBarAppearanceUpdate()
        refresh()
    }
}

/// Trang web hiện trên iPhone, chạm trực tiếp. Vẫn là đúng trang đó nên không mất gì đang làm dở.
private final class PhonePage: UIViewController {
    let isStandalone: Bool
    var onDone: (() -> Void)?
    var onClosed: (() -> Void)?
    private let web: WebTab
    private let hostLabel = UILabel()
    private let message = UILabel()
    private var oldChange: (() -> Void)?
    private var oldOpen: ((URLRequest?, WebTab?) -> Void)?

    init(_ web: WebTab, isStandalone: Bool) {
        (self.web, self.isStandalone) = (web, isStandalone)
        super.init(nibName: nil, bundle: nil)
    }
    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        hostLabel.lineBreakMode = .byTruncatingHead
        hostLabel.textAlignment = .center
        hostLabel.font = .preferredFont(forTextStyle: .headline)
        hostLabel.adjustsFontForContentSizeCategory = true
        message.numberOfLines = 0
        message.textAlignment = .center
        message.backgroundColor = .systemBackground
        message.font = .preferredFont(forTextStyle: .body)
        func button(_ symbol: String?, _ name: String, _ action: @escaping () -> Void) -> UIButton {
            var configuration = UIButton.Configuration.plain()
            configuration.image = symbol.flatMap { UIImage(systemName: $0) }
            configuration.title = symbol == nil ? name : nil
            let button = UIButton(configuration: configuration, primaryAction: UIAction { _ in action() })
            button.accessibilityLabel = name
            button.setContentCompressionResistancePriority(.required, for: .horizontal)
            button.setContentHuggingPriority(.required, for: .horizontal)
            return button
        }
        let bar = UIStackView(arrangedSubviews: [
            button("chevron.backward", "Trang trước") { [web] in web.webView.goBack() },
            button("arrow.clockwise", "Tải lại") { [web] in web.reload() },
            hostLabel,
            button(nil, "Xong") { [weak self] in self?.onDone?() },
        ])
        let page = web.webView
        page.pageZoom = 1
        for item in [bar, page, message] {
            item.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview(item)
        }
        NSLayoutConstraint.activate([
            bar.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            bar.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 4),
            bar.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -4),
            bar.heightAnchor.constraint(equalToConstant: 48),
            page.topAnchor.constraint(equalTo: bar.bottomAnchor),
            page.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            page.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            page.bottomAnchor.constraint(equalTo: view.keyboardLayoutGuide.topAnchor),
            message.topAnchor.constraint(equalTo: page.topAnchor),
            message.leadingAnchor.constraint(equalTo: page.leadingAnchor, constant: 24),
            message.trailingAnchor.constraint(equalTo: page.trailingAnchor, constant: -24),
            message.bottomAnchor.constraint(equalTo: page.bottomAnchor),
        ])
        oldChange = web.onChange
        web.onChange = { [weak self] in
            self?.oldChange?()
            self?.update()
        }
        oldOpen = web.onOpen
        web.onOpen = { [weak self] request, popup in
            guard let self else { return }
            if let popup { return show(popup) }
            // Trang mở lẻ không có cửa sổ để thêm tab: mở ngay tại chỗ
            if let request { isStandalone ? web.load(request) : oldOpen?(request, nil) }
        }
        if isStandalone { web.onNotice = { PhonePrompts.alert("Trang web", $0) } }
        update()
    }

    /// Cửa sổ đăng nhập do trang bật lên: phải chạm được ngay trên iPhone và giữ nối với trang mẹ.
    private func show(_ popup: WebTab) {
        let page = PhonePage(popup, isStandalone: true)
        page.isModalInPresentation = true
        let done: () -> Void = { [weak self, weak page] in
            page?.release()
            popup.close()
            self?.dismiss(animated: true)
        }
        page.onDone = done
        popup.onClose = done
        present(page, animated: true)
    }

    private func update() {
        hostLabel.text = web.host ?? "Đang mở…"
        message.text = web.failure.map { $0.message + "\n\nChạm nút tải lại để thử lần nữa." }
        message.isHidden = web.failure == nil
    }

    /// Trả trang lại cho cửa sổ trên màn hình rời.
    func release() {
        web.onChange = oldChange
        web.onOpen = oldOpen
        web.webView.removeFromSuperview()
        web.webView.translatesAutoresizingMaskIntoConstraints = true
    }
}
