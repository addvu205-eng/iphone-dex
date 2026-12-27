import DesktopCore
import UIKit
import WebKit

final class BrowserView: UIView, WindowContent {
    var onChange: (() -> Void)?
    var onKeyboardTarget: ((KeyboardTarget?) -> Void)?

    private(set) var tabs: [WebTab] = []
    private(set) var index = 0
    private var isEditing = false
    private var isActive = false
    private var onPhone: WebTab?

    private let bar = UIView(), line = UIView()
    private let back = DexButton("chevron.left", name: "Trang trước", size: 16)
    private let forward = DexButton("chevron.right", name: "Trang sau", size: 16)
    private let arrows = UIView()
    private let addressBox = UIView()
    private let addressButton = DexButton("lock.fill", "", name: "Địa chỉ trang", size: 14, style: .field)
    private let address = DesktopTextView(singleLine: true)
    private let reload = DexButton("arrow.clockwise", name: "Tải lại", size: 13)
    private let add = DexButton("plus", name: "Tab mới", size: 16)
    private let phone = DexButton("iphone", name: "Mở trên iPhone", size: 16)
    private let progress = UIView()
    private let tabRow = UIView()
    private var tabButtons: [TabButton] = []
    private let stage = UIView()
    private let start = StartView()
    private let message = MessageView()

    init(url: URL?) {
        super.init(frame: .zero)
        bar.backgroundColor = .deskWindow
        line.backgroundColor = .deskLine
        progress.backgroundColor = .deskAccent
        arrows.backgroundColor = .deskField
        stage.clipsToBounds = true
        stage.backgroundColor = .deskWindow
        address.isHidden = true
        address.backgroundColor = .clear
        [bar, stage, tabRow, line].forEach(addSubview)
        [arrows, addressBox, add, phone].forEach(bar.addSubview)
        [back, forward].forEach(arrows.addSubview)
        [addressButton, address, reload, progress].forEach(addressBox.addSubview)
        [start, message].forEach(stage.addSubview)
        addressBox.clipsToBounds = true
        back.action = { [weak self] in self?.current.webView.goBack() }
        forward.action = { [weak self] in self?.current.webView.goForward() }
        reload.action = { [weak self] in
            guard let web = self?.current else { return }
            web.webView.isLoading ? web.webView.stopLoading() : web.reload()
        }
        addressButton.action = { [weak self] in self?.editAddress() }
        add.action = { [weak self] in self?.newTab() }
        phone.action = { [weak self] in self?.openOnPhone() }
        start.onOpen = { [weak self] in self?.load($0) }
        address.onBegin = { [weak self] in self?.updateTarget() }
        add(WebTab())
        if let url { load(url) }
    }
    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    var current: WebTab { tabs[index] }
    /// Trang nhận được chuột và phím; `nil` khi còn trống hoặc đang nằm trên iPhone.
    var usableTab: WebTab? { onPhone === current || current.webView.url == nil ? nil : current }
    var title: String { current.webView.url == nil ? "Trang mới" : current.title }
    var contentRef: String? {
        guard let url = current.webView.url ?? current.failure?.url, ["http", "https"].contains(url.scheme) else { return nil }
        return url.absoluteString
    }
    var cursorStyle: CursorStyle {
        let point = convert(Session.desktop.state.cursor, from: Session.desktop.view)
        return stage.frame.contains(point) && usableTab != nil && message.isHidden ? current.cursor : .arrow
    }

    // MARK: Tab

    private func add(_ web: WebTab, after old: WebTab? = nil) {
        let place = old.flatMap { old in tabs.firstIndex { $0 === old } }.map { $0 + 1 } ?? tabs.count
        tabs.insert(web, at: place)
        stage.insertSubview(web.webView, at: 0)
        web.onChange = { [weak self] in self?.update() }
        web.onTarget = { [weak self, weak web] in if self?.current === web, self?.isEditing == false { self?.updateTarget() } }
        web.onCursor = { Session.desktop.refreshCursor() }
        web.onNotice = { Session.desktop.toast($0) }
        web.onNeedsTouch = { [weak self] in
            Session.desktop.toast("Ô này cần chọn trên iPhone. Chạm “Xong” khi chọn xong.")
            self?.openOnPhone()
        }
        web.onChoice = { choice in
            Session.desktop.showMenuAtCursor(choice.items.enumerated().map { i, name in
                MenuItem(name.isEmpty ? "—" : name, isOn: i == choice.selected, isEnabled: !choice.disabled.contains(i)) { choice.choose(i) }
            })
        }
        web.onMenu = { [weak self] link, text in
            guard let self else { return }
            Session.desktop.showMenuAtCursor(pageMenu(link, text))
        }
        web.onFullscreen = { [weak self, weak web] on in
            guard let self, current === web else { return }
            isFullscreen = on
            Session.desktop.setFullscreen(self, on)
        }
        web.onOpen = { [weak self, weak web] request, popup in
            guard let self else { return }
            if let popup { return add(popup, after: web) }
            guard let request, let tab = newTab(after: web) else { return }
            tab.load(request)
        }
        web.onClose = { [weak self, weak web] in if let web { self?.close(web) } }
        select(place)
    }

    private var isFullscreen = false { didSet { setNeedsLayout() } }

    @discardableResult
    func newTab(after old: WebTab? = nil) -> WebTab? {
        guard WebTab.liveCount < DesktopLayout.maxWebPages else {
            Session.desktop.toast(WebTab.tooMany)
            return nil
        }
        let web = WebTab()
        add(web, after: old)
        if old == nil { editAddress() }
        return web
    }

    private func select(_ new: Int) {
        let old = tabs.indices.contains(index) ? current : nil
        if old !== tabs[new] {
            old?.exitFullscreen()
            old?.setActive(false)
        }
        index = new
        if isActive { current.setActive(true) }
        endEditing()
        rebuildTabs()
        update()
    }

    private func close(_ web: WebTab) {
        guard let i = tabs.firstIndex(where: { $0 === web }) else { return }
        guard tabs.count > 1 else { return Session.desktop.close(self) }
        web.exitFullscreen()
        if onPhone === web { Session.phone?.closePage() }
        tabs.remove(at: i)
        web.close()
        index = min(i <= index ? max(0, index - 1) : index, tabs.count - 1)
        select(index)
    }

    private func rebuildTabs() {
        tabButtons.forEach { $0.removeFromSuperview() }
        tabButtons = tabs.count < 2 ? [] : tabs.enumerated().map { i, web in
            let button = TabButton()
            button.isSelected = i == index
            button.action = { [weak self, weak web] in
                guard let self, let i = tabs.firstIndex(where: { $0 === web }) else { return }
                select(i)
            }
            button.close.action = { [weak self, weak web] in if let web { self?.close(web) } }
            tabRow.addSubview(button)
            return button
        }
        setNeedsLayout()
    }

    func load(_ url: URL) {
        endEditing()
        current.load(URLRequest(url: url))
        update()
    }

    // MARK: Địa chỉ

    func editAddress() {
        isEditing = true
        address.isHidden = false
        addressButton.isHidden = true
        setNeedsLayout()
        layoutIfNeeded()
        let text = contentRef ?? ""
        address.mirror(text, NSRange(location: 0, length: text.utf16.count))
        updateTarget()
    }

    private func endEditing() {
        guard isEditing else { return }
        isEditing = false
        address.isHidden = true
        addressButton.isHidden = false
        setNeedsLayout()
        updateTarget()
    }

    private func updateTarget() {
        if isEditing {
            onKeyboardTarget?(.native(address, onChange: {}) { [weak self] press in
                guard let self else { return true }
                switch press.key {
                case .enter:
                    if let url = destination(for: address.text) { load(url) } else { endEditing() }
                case .escape: endEditing()
                case .tab, .up, .down: break
                default: return false
                }
                return true
            })
        } else if let web = usableTab {
            if let target = web.target {
                onKeyboardTarget?(.web(target, onEdit: { [weak web] in web?.edit($0, changed: $1) }, onKey: { [weak web] in web?.key($0) }))
            } else {
                onKeyboardTarget?(.keys { [weak web] in web?.key($0) })
            }
        } else {
            onKeyboardTarget?(nil)
        }
    }

    // MARK: Hiện

    private var hadPage = false

    private func update() {
        let web = current, isOnPhone = onPhone === web
        let isBlank = web.webView.url == nil && !web.webView.isLoading && web.failure == nil
        for tab in tabs { tab.webView.isHidden = tab !== web || isBlank || web.failure != nil }
        start.isHidden = !isBlank || isOnPhone
        if isOnPhone {
            message.show("iphone", "Trang này đang mở trên iPhone", "Dùng xong thì chạm “Xong” trên iPhone, trang quay lại đây.", nil)
        } else if let failure = web.failure {
            message.show("wifi.exclamationmark", "Không mở được trang", failure.message) { [weak web] in web?.reload() }
        }
        message.isHidden = !isOnPhone && web.failure == nil
        back.isEnabled = web.webView.canGoBack
        forward.isEnabled = web.webView.canGoForward
        phone.isEnabled = usableTab != nil
        reload.symbolName = web.webView.isLoading ? "xmark" : "arrow.clockwise"
        reload.isHidden = isBlank
        addressButton.symbolName = web.webView.url?.scheme == "https" ? "lock.fill" : "magnifyingglass"
        addressButton.label.text = web.host ?? web.webView.url?.host() ?? "Tìm kiếm hoặc nhập địa chỉ"
        addressButton.tint = web.host == nil ? .deskSecondary : .deskText
        addressButton.setNeedsLayout()
        for (button, tab) in zip(tabButtons, tabs) { button.label.text = tab.webView.url == nil ? "Trang mới" : tab.title }
        if (usableTab != nil) != hadPage {
            hadPage = usableTab != nil
            if !isEditing { updateTarget() }
        }
        setNeedsLayout()
        onChange?()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let width = bounds.width, height = barHeight
        bar.isHidden = isFullscreen
        tabRow.isHidden = isFullscreen || tabs.count < 2
        line.isHidden = isFullscreen
        bar.frame = CGRect(x: 0, y: 0, width: width, height: height)
        arrows.frame = CGRect(x: lightsWidth + 6.u, y: 8.u, width: 74.u, height: 36.u)
        arrows.layer.cornerRadius = 18.u
        back.frame = CGRect(x: 0, y: 0, width: 37.u, height: 36.u)
        forward.frame = CGRect(x: 37.u, y: 0, width: 37.u, height: 36.u)
        add.frame = CGRect(x: width - 48.u, y: 8.u, width: 36.u, height: 36.u)
        phone.frame = CGRect(x: width - 88.u, y: 8.u, width: 36.u, height: 36.u)
        let left = arrows.frame.maxX + 14.u, right = phone.frame.minX - 14.u
        let boxWidth = max(60.u, min(560.u, right - left))
        addressBox.frame = CGRect(x: max(left, min(width / 2 - boxWidth / 2, right - boxWidth)), y: 9.u, width: boxWidth, height: 34.u)
        addressBox.layer.cornerRadius = 17.u
        addressBox.backgroundColor = isEditing ? .deskField : .clear
        addressBox.layer.borderWidth = isEditing ? 2.u : 0
        addressBox.layer.borderColor = UIColor.deskAccent.withAlphaComponent(0.6).resolvedColor(with: traitCollection).cgColor
        addressButton.frame = addressBox.bounds
        address.font = .systemFont(ofSize: 14.u)
        let textHeight = address.font!.lineHeight
        address.frame = CGRect(x: 16.u, y: 17.u - textHeight / 2, width: boxWidth - 54.u, height: textHeight)
        reload.frame = CGRect(x: boxWidth - 34.u, y: 2.u, width: 30.u, height: 30.u)
        let part = current.webView.estimatedProgress
        progress.isHidden = !current.webView.isLoading
        progress.frame = CGRect(x: 0, y: 32.u, width: boxWidth * part, height: 2.u)
        var top = isFullscreen ? 0 : height
        if tabs.count > 1, !isFullscreen {
            tabRow.frame = CGRect(x: 0, y: top, width: width, height: 34.u)
            let each = (width - 16.u) / CGFloat(tabs.count)
            for (i, button) in tabButtons.enumerated() { button.frame = CGRect(x: 8.u + CGFloat(i) * each, y: 1.u, width: each - 4.u, height: 28.u) }
            top += 34.u
        }
        line.frame = CGRect(x: 0, y: top - 1, width: width, height: 1)
        stage.frame = CGRect(x: 0, y: top, width: width, height: max(0, bounds.height - top))
        start.frame = stage.bounds
        message.frame = stage.bounds
        for tab in tabs where tab !== onPhone {
            if tab.webView.frame != stage.bounds { tab.webView.frame = stage.bounds }
            if tab.webView.pageZoom != Desk.unit { tab.webView.pageZoom = Desk.unit }
        }
    }

    func restyle() {
        start.rebuild()
        setNeedsLayout()
    }

    // MARK: Chuột

    private var isPagePressed = false

    func pointer(_ event: PointerEvent) {
        let onPage = isPagePressed || (stage.frame.contains(event.point) && message.isHidden && start.isHidden)
        guard onPage, let web = usableTab else {
            usableTab?.pointer(PointerEvent(phase: .cancel, button: nil, clickCount: 0, modifiers: [], point: .zero))
            let hit = Session.desktop.native.handle(event, in: self)
            if event.phase == .down, !hit { endEditing() }
            return
        }
        // Rời các nút trên thanh thì thôi sáng
        var leave = event
        leave.phase = .cancel
        Session.desktop.native.handle(leave, in: self)
        switch event.phase {
        case .down:
            isPagePressed = true
            endEditing()
        case .up, .cancel: isPagePressed = false
        case .move: break
        }
        var inside = event
        inside.point = stage.convert(event.point, from: self)
        web.pointer(inside)
    }

    func scroll(by delta: CGPoint, at point: CGPoint) {
        guard stage.frame.contains(point), message.isHidden, let web = usableTab else { return }
        web.scroll(by: delta, at: stage.convert(point, from: self), Session.desktop.keyboard.modifiers)
    }

    private func pageMenu(_ link: URL?, _ text: String) -> [MenuItem] {
        let web = current
        var items: [MenuItem] = []
        if let link {
            items = [
                MenuItem("Mở trong tab mới") { [weak self] in self?.newTab(after: web)?.load(URLRequest(url: link)) },
                MenuItem("Chép liên kết") { UIPasteboard.general.url = link }, .line,
            ]
        }
        let words = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if !words.isEmpty {
            items += [MenuItem("Chép", shortcut: "⌘C") { UIPasteboard.general.string = text }]
            if words.count < 200, let url = destination(for: words) {
                items += [MenuItem("Tìm “\(words.prefix(24))”") { [weak self] in self?.newTab(after: web)?.load(URLRequest(url: url)) }]
            }
            items.append(.line)
        }
        if web.target != nil { items += [MenuItem("Dán", shortcut: "⌘V") { Session.desktop.keyboard.edit("v") }, .line] }
        if web.webView.canGoBack { items.append(MenuItem("Trang trước") { web.webView.goBack() }) }
        if web.webView.canGoForward { items.append(MenuItem("Trang sau") { web.webView.goForward() }) }
        return items + [
            MenuItem("Tải lại", shortcut: "⌘R") { web.reload() },
            MenuItem("Mở trên iPhone") { [weak self] in self?.openOnPhone() },
        ]
    }

    // MARK: Trên iPhone (FR-007)

    func openOnPhone() {
        guard let web = usableTab, let phone = Session.phone else { return }
        web.exitFullscreen()
        web.pointer(PointerEvent(phase: .cancel, button: nil, clickCount: 0, modifiers: [], point: .zero))
        phone.show(web) { [weak self] in
            guard let self else { return }
            onPhone = nil
            guard tabs.contains(where: { $0 === web }) else { return }
            stage.insertSubview(web.webView, at: 0)
            setNeedsLayout()
            update()
            if isActive { current.setActive(true) }
        }
        onPhone = web
        update()
    }

    // MARK: Cửa sổ

    func perform(_ shortcut: KeyPress) -> Bool {
        guard case .character(let letter) = shortcut.key else { return false }
        switch letter.lowercased() {
        case "t": newTab()
        case "l": editAddress()
        case "r": current.reload()
        case "[": current.webView.goBack()
        case "]": current.webView.goForward()
        case "w" where tabs.count > 1: close(current)
        default: return false
        }
        return true
    }

    func setActive(_ active: Bool) {
        isActive = active
        if usableTab != nil { current.setActive(active) }
        if active { updateTarget() }
    }

    func close() {
        if onPhone != nil { Session.phone?.closePage() }
        tabs.forEach { $0.close() }
    }
}

private final class TabButton: DexControl {
    let label = UILabel()
    let close = DexButton("xmark", name: "Đóng tab", size: 9, weight: .bold)

    override init(frame: CGRect) {
        super.init(frame: frame)
        label.textAlignment = .center
        label.textColor = .deskText
        addSubview(label)
        addSubview(close)
        refresh()
    }
    override func refresh() { backgroundColor = isSelected ? .deskSelection : hovered ? .deskHover : .clear }
    override func layoutSubviews() {
        super.layoutSubviews()
        accessibilityLabel = label.text
        layer.cornerRadius = bounds.height / 2
        label.font = .systemFont(ofSize: 12.5.u)
        close.frame = CGRect(x: 4.u, y: 3.u, width: 22.u, height: 22.u)
        label.frame = bounds.insetBy(dx: 30.u, dy: 0)
    }
}

/// Trang mới: các trang hay dùng.
private final class StartView: UIView {
    var onOpen: ((URL) -> Void)?
    private let heading = UILabel()
    private var sites: [Site] = []

    init() {
        super.init(frame: .zero)
        backgroundColor = .deskWindow
        heading.text = "Trang hay dùng"
        heading.textColor = .deskText
        addSubview(heading)
        rebuild()
    }
    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    func rebuild() {
        sites.forEach { $0.removeFromSuperview() }
        sites = PinnedSite.all.map { site in
            let item = Site(site)
            item.action = { [weak self] in if let url = URL(string: site.url) { self?.onOpen?(url) } }
            addSubview(item)
            return item
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let each = 104.u, total = each * CGFloat(sites.count), left = max(0, (bounds.width - total) / 2), top = max(20.u, bounds.height * 0.24)
        heading.font = .systemFont(ofSize: 20.u, weight: .bold)
        heading.frame = CGRect(x: left + 20.u, y: top, width: 300.u, height: 28.u)
        for (i, site) in sites.enumerated() { site.frame = CGRect(x: left + CGFloat(i) * each, y: top + 44.u, width: each, height: 108.u) }
    }

    private final class Site: DexControl {
        private let tile: TileView, label = UILabel()
        init(_ site: PinnedSite) {
            tile = TileView(letter: String(site.name.prefix(1)), colors: site.colors)
            super.init(frame: .zero)
            label.text = site.name
            label.textAlignment = .center
            label.textColor = .deskText
            accessibilityLabel = site.name
            addSubview(tile)
            addSubview(label)
        }
        override func refresh() { backgroundColor = isHighlighted ? .deskPress : hovered ? .deskHover : .clear }
        override func layoutSubviews() {
            super.layoutSubviews()
            round(14.u)
            tile.frame = CGRect(x: bounds.midX - 32.u, y: 10.u, width: 64.u, height: 64.u)
            label.font = .systemFont(ofSize: 12.5.u)
            label.frame = CGRect(x: 0, y: 80.u, width: bounds.width, height: 18.u)
        }
    }
}

/// Một thông báo giữa vùng nội dung, có thể kèm nút "Thử lại".
final class MessageView: UIView {
    private let icon = UIImageView(), title = UILabel(), detail = UILabel()
    private let button = DexButton(nil, "Thử lại", name: "Thử lại", size: 14, weight: .medium, style: .prominent)
    private var symbolName = ""

    init() {
        super.init(frame: .zero)
        backgroundColor = .deskWindow
        icon.tintColor = .deskSecondary
        icon.contentMode = .center
        title.textColor = .deskText
        detail.textColor = .deskSecondary
        detail.numberOfLines = 0
        for label in [title, detail] { label.textAlignment = .center }
        [icon, title, detail, button].forEach(addSubview)
    }
    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    func show(_ symbol: String, _ title: String, _ detail: String, _ retry: (() -> Void)?) {
        (symbolName, self.title.text, self.detail.text) = (symbol, title, detail)
        button.action = retry
        button.isHidden = retry == nil
        setNeedsLayout()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        icon.image = symbol(symbolName, 42, .light)
        title.font = .systemFont(ofSize: 18.u, weight: .semibold)
        detail.font = .systemFont(ofSize: 14.u)
        let width = min(460.u, bounds.width - 32.u), x = (bounds.width - width) / 2
        let height = detail.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude)).height
        var y = max(0, bounds.midY - (150.u + height) / 2)
        icon.frame = CGRect(x: x, y: y, width: width, height: 56.u)
        y += 68.u
        title.frame = CGRect(x: x, y: y, width: width, height: 24.u)
        y += 32.u
        detail.frame = CGRect(x: x, y: y, width: width, height: height)
        button.frame = CGRect(x: bounds.midX - 55.u, y: y + height + 18.u, width: 110.u, height: 32.u)
    }
}
