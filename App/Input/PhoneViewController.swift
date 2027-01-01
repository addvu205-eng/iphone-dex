import DesktopCore
import QuickLook
import UIKit

/// Màn iPhone: app chạm trực tiếp khi chưa nối màn hình, touchpad và bàn phím khi đã nối, và trang "Mở trên iPhone".
final class PhoneViewController: UIViewController {
    let home = PhoneHome()
    private let padArea = MousePad()
    let touchpad = TouchpadView()
    let mouse = MouseInput()
    private let hostLabel = UILabel()
    private let hint = UILabel()
    private var accessory: UISceneAccessoryRegistration?
    private var page: PhonePage?
    private var previewed: URL?
    private let toastLabel = ToastLabel()
    private var toastTimer: Timer?
    private lazy var keyboardButton = make("keyboard", "Bàn phím") { [weak self] in
        guard let keyboard = self?.keyboard else { return }
        keyboard.showsKeyboard.toggle()
    }
    private lazy var pageButton = make(nil, "Mở trên iPhone", text: "Mở trên iPhone") { Session.desktop.openOnPhone() }
    private lazy var mouseButton = make("computermouse", "Cách nối chuột Bluetooth", text: "Cách nối chuột Bluetooth") { MouseInput.showGuide() }
    private var keyboard: KeyboardInput { Session.desktop.keyboard }

    override var prefersStatusBarHidden: Bool { Session.isConnected && page == nil }
    override var prefersHomeIndicatorAutoHidden: Bool { Session.isConnected }
    override var preferredScreenEdgesDeferringSystemGestures: UIRectEdge { Session.isConnected ? .all : [] }
    /// App luôn dọc. Info.plist cho cả màn ngang chỉ để video toàn màn hình, là cửa sổ riêng của iOS, xoay được.
    override var supportedInterfaceOrientations: UIInterfaceOrientationMask { .portrait }

    override func viewDidLoad() {
        super.viewDidLoad()
        Session.phone = self
        view.backgroundColor = .systemBackground
        addChild(home)
        home.view.frame = view.bounds
        home.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(home.view)
        home.didMove(toParent: self)
        buildPad()
        view.addSubview(keyboard)
        let send: (PointerInput) -> Void = {
            if case .down = $0 { Session.desktop.keyboard.commit() }
            Session.desktop.send($0)
        }
        touchpad.onInput = send
        padArea.onInput = { [mouse] in mouse.receive($0, isDirect: false) }
        mouse.onInput = { [weak self] input in
            guard let self else { return }
            // Đang chạm trên iPhone thì chuột là của iPhone, không được bấm lên desktop không ai nhìn
            if canType { return send(input) }
            switch input {
            case .up, .cancel: if Session.isConnected { send(.cancel) }
            default: break
            }
        }
        mouse.onChange = { [weak self] in
            Session.desktop.settingsChanged()
            self?.updateHost()
            NotificationCenter.default.post(name: .mouseChanged, object: nil)
        }
        keyboard.onChange = { [weak self] in self?.updateHost() }
        Downloads.shared.onNotice = { Session.notify($0) }
        Downloads.shared.onFinish = { [weak self] in if Session.isConnected { Session.desktop.downloaded($0) } else { self?.downloaded($0) } }
        // Từ iOS 27 phải đăng ký thì mới có màn hình riêng; giữ kết quả thì đăng ký còn hiệu lực
        let configuration = UISceneConfiguration(name: nil, sessionRole: .windowExternalDisplayNonInteractive)
        configuration.delegateClass = ExternalSceneDelegate.self
        accessory = registerSceneAccessory(.externalNonInteractive(sceneConfiguration: configuration))
        connectionChanged()
    }

    func connectionChanged() {
        guard isViewLoaded else { return }
        UIApplication.shared.isIdleTimerDisabled = Session.isConnected
        if Session.isConnected {
            home.leave()
            if presentedViewController is QLPreviewController { dismiss(animated: false) }
            // Đang xem dở trên iPhone thì mở tiếp trên màn hình rời
            if let page, page.isStandalone {
                let url = page.url
                closePage()
                if let url { Session.desktop.open(.web, url.absoluteString) }
            }
        }
        // iPhone và desktop dùng chung file: bên vừa được dùng lại phải đọc bản mới
        NotificationCenter.default.post(name: .documentsChanged, object: nil)
        home.showSites()
        padArea.isHidden = !Session.isConnected
        home.view.isHidden = Session.isConnected
        setNeedsStatusBarAppearanceUpdate()
        setNeedsUpdateOfHomeIndicatorAutoHidden()
        setNeedsUpdateOfScreenEdgesDeferringSystemGestures()
        refresh()
    }

    /// Lấy lại bàn phím sau khi hộp hỏi đóng hoặc app được mở lại.
    func refresh() {
        guard isViewLoaded, page == nil else { return }
        if Session.isConnected { keyboard.refresh() } else { keyboard.endEditing(true) }
        updateHost()
    }

    /// Hộp hỏi hoặc trang trên iPhone đang cần bàn phím và chuột thì desktop không được giành.
    var canType: Bool { Session.isConnected && page == nil && presentedViewController == nil }

    private func updateHost() {
        if let web = keyboard.webTarget {
            hostLabel.text = (web.kind == .password ? "Mật khẩu cho " : "Đang gõ vào ") + web.host
        } else {
            hostLabel.text = keyboard.isTyping ? "Đang gõ vào \(Session.desktop.activeTitle)" : nil
        }
        mouseButton.isHidden = mouse.isWorking || hostLabel.text != nil
        pageButton.isEnabled = Session.desktop.activeWeb != nil
        keyboardButton.isEnabled = keyboard.isTyping
    }

    // MARK: Touchpad

    /// Lề hẹp, nút dài nhất không có hình: đủ năm nút trên màn rộng 375 của iPhone SE và mini.
    private static let keyInsets = NSDirectionalEdgeInsets(top: 8, leading: 8, bottom: 8, trailing: 8)
    private func make(_ symbol: String?, _ name: String, text: String? = nil, _ action: @escaping () -> Void) -> UIButton {
        var configuration = UIButton.Configuration.gray()
        configuration.image = symbol.flatMap { UIImage(systemName: $0) }
        configuration.title = text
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
        let stack = UIStackView(arrangedSubviews: [touchpad, mouseButton, hostLabel, row])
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
            mouseButton.heightAnchor.constraint(greaterThanOrEqualToConstant: 44),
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

    // MARK: Trang trên iPhone (FR-007)

    /// `isLogin`: dùng đúng cấu hình trang của desktop để đăng nhập Google.
    func browse(_ url: URL, isLogin: Bool = false) {
        guard WebTab.liveCount < DesktopLayout.maxWebPages else { return toast(WebTab.tooMany) }
        let web = WebTab(onPhone: !isLogin)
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
        page.release()
        page.willMove(toParent: nil)
        page.view.removeFromSuperview()
        page.removeFromParent()
        page.onClosed?()
        setNeedsStatusBarAppearanceUpdate()
        refresh()
    }

    // MARK: File và báo tin

    func preview(_ url: URL) {
        guard FileName.kind(of: url.lastPathComponent) != .unsupported else {
            return PhonePrompts.alert("Chưa mở được", "App chưa mở được loại file “\(url.pathExtension)”. File vẫn còn trong app Tệp của iPhone.")
        }
        previewed = url
        let viewer = QLPreviewController()
        viewer.dataSource = self
        present(viewer, animated: true)
    }

    private func downloaded(_ url: URL) {
        NotificationCenter.default.post(name: .documentsChanged, object: nil)
        toast("Đã tải “\(url.lastPathComponent)” vào mục File, Tải về.")
        if FileName.kind(of: url.lastPathComponent) == .pdf, presentedViewController == nil { preview(url) }
    }

    func toast(_ text: String) {
        guard isViewLoaded else { return }
        toastLabel.text = text
        let width = min(view.bounds.width - 32, 420), size = toastLabel.sizeThatFits(CGSize(width: width, height: 200))
        toastLabel.frame = CGRect(
            x: (view.bounds.width - min(size.width, width)) / 2, y: view.safeAreaInsets.top + 56, width: min(size.width, width), height: size.height)
        view.addSubview(toastLabel)
        toastTimer?.invalidate()
        toastTimer = Timer.scheduledTimer(withTimeInterval: 4, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated { self?.toastLabel.removeFromSuperview() }
        }
        UIAccessibility.post(notification: .announcement, argument: text)
    }
}

extension PhoneViewController: @preconcurrency QLPreviewControllerDataSource {
    func numberOfPreviewItems(in controller: QLPreviewController) -> Int { previewed == nil ? 0 : 1 }
    func previewController(_ controller: QLPreviewController, previewItemAt index: Int) -> any QLPreviewItem { previewed! as NSURL }
}

private final class ToastLabel: UILabel {
    private let inset = UIEdgeInsets(top: 11, left: 16, bottom: 11, right: 16)
    init() {
        super.init(frame: .zero)
        numberOfLines = 3
        textAlignment = .center
        font = .preferredFont(forTextStyle: .subheadline)
        textColor = .systemBackground
        backgroundColor = UIColor.label.withAlphaComponent(0.88)
        round(18)
        clipsToBounds = true
    }
    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }
    override func sizeThatFits(_ size: CGSize) -> CGSize {
        let text = super.sizeThatFits(CGSize(width: size.width - 32, height: size.height))
        return CGSize(width: ceil(text.width) + 32, height: ceil(text.height) + 22)
    }
    override func drawText(in rect: CGRect) { super.drawText(in: rect.inset(by: inset)) }
}

/// Trang web hiện trên iPhone, chạm trực tiếp. Vẫn là đúng trang đó nên không mất gì đang làm dở.
private final class PhonePage: UIViewController {
    let isStandalone: Bool
    var onDone: (() -> Void)?
    var onClosed: (() -> Void)?
    private let web: WebTab
    private let hostLabel = UILabel()
    private let message = UILabel()
    private let address = UITextField()
    var url: URL? { web.webView.url ?? web.failure?.url }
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
            hostLabel, address,
            button(nil, "Xong") { [weak self] in self?.onDone?() },
        ])
        bar.spacing = 4
        if isStandalone { buildAddress() }
        address.isHidden = true
        // Vào toàn màn hình thì WebKit nhấc web view đi rồi gắn lại theo khung, ràng buộc mất hết: đặt ràng buộc cho khung chứa
        let page = UIView(frame: view.bounds)
        web.webView.frame = page.bounds
        web.webView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        page.addSubview(web.webView)
        web.viewport = PageScript.phoneViewport
        web.webView.allowsBackForwardNavigationGestures = true
        // Trang xuống tới sát đáy màn hình
        view.keyboardLayoutGuide.usesBottomSafeArea = false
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

    /// Chạm vào tên miền để gõ địa chỉ khác.
    private func buildAddress() {
        hostLabel.isUserInteractionEnabled = true
        hostLabel.accessibilityTraits = .button
        hostLabel.accessibilityHint = "Chạm để nhập địa chỉ khác"
        hostLabel.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(editAddress)))
        address.borderStyle = .roundedRect
        address.placeholder = "Tìm kiếm hoặc nhập địa chỉ"
        address.accessibilityLabel = address.placeholder
        address.keyboardType = .webSearch
        address.returnKeyType = .go
        address.autocapitalizationType = .none
        address.autocorrectionType = .no
        address.clearButtonMode = .whileEditing
        address.addAction(UIAction { [weak self] _ in
            if let self, let url = destination(for: address.text ?? "") { web.load(URLRequest(url: url)) }
        }, for: .editingDidEndOnExit)
        address.addAction(UIAction { [weak self] _ in
            self?.address.isHidden = true
            self?.hostLabel.isHidden = false
        }, for: .editingDidEnd)
    }

    @objc private func editAddress() {
        address.text = url?.absoluteString
        address.isHidden = false
        hostLabel.isHidden = true
        address.becomeFirstResponder()
        address.selectAll(nil)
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
        (presentedViewController as? PhonePage)?.onDone?()
        web.webView.allowsBackForwardNavigationGestures = false
        web.onChange = oldChange
        web.onOpen = oldOpen
        web.webView.removeFromSuperview()
        web.webView.autoresizingMask = []
    }
}
