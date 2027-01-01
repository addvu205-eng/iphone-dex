import DesktopCore
import UIKit

/// Trang ghim trên Dock, trang mới và trang chủ iPhone. Logo do `SiteIcons` tải lúc chạy, repo không chứa.
struct PinnedSite {
    /// `symbol` hiện tạm khi chưa tải được logo `icon`.
    var name: String, url: String, icon: String, symbol: String, color: UInt32
    var host: String { URL(string: url)?.host() ?? "" }
    static let limit = 10
    /// Trang người dùng ghim, hoặc các trang có sẵn khi chưa đổi gì.
    @MainActor static var all: [PinnedSite] {
        guard let pins = Session.desktop.preferences.pins else { return builtIn }
        return pins.map { pin in
            builtIn.first { $0.url == pin.url } ?? PinnedSite(name: pin.name, url: pin.url, icon: pin.icon ?? "", symbol: "globe", color: 0x2f6fe4)
        }
    }
    @MainActor static func update(_ change: (inout [Pin]) -> Void) {
        var pins = Session.desktop.preferences.pins ?? builtIn.map { Pin(name: $0.name, url: $0.url) }
        change(&pins)
        Session.desktop.updatePreferences { $0.pins = pins }
    }
    /// Menu nhấp phải ở Dock và trang mới.
    @MainActor func menu(open: @escaping () -> Void) -> [MenuItem] {
        [
            MenuItem("Mở \(name)", action: open),
            MenuItem("Bỏ ghim") { Self.update { pins in pins.removeAll { $0.url == url } } },
        ]
    }
    /// Cửa sổ đang mở trang này. Ghim cả trang web thì cùng tên miền là đủ, ghim một bài thì phải đúng bài đó.
    func isShown(at ref: String?) -> Bool {
        let isWholeSite = ["", "/"].contains(URL(string: url)?.path() ?? "")
        return ref == url || isWholeSite && ref.flatMap { URL(string: $0)?.host() } == host
    }
    private static let builtIn = [
        PinnedSite(
            name: "Google", url: "https://www.google.com/", icon: "https://www.google.com/images/branding/googleg/1x/googleg_standard_color_128dp.png",
            symbol: "g.circle.fill", color: 0x2f6fe4),
        PinnedSite(
            name: "Gmail", url: "https://mail.google.com/", icon: "https://ssl.gstatic.com/images/branding/product/2x/gmail_2020q4_48dp.png",
            symbol: "envelope.fill", color: 0xd93b30),
        PinnedSite(
            name: "YouTube", url: "https://www.youtube.com/", icon: "https://www.gstatic.com/youtube/img/branding/favicon/favicon_144x144.png",
            symbol: "play.rectangle.fill", color: 0xc81010),
        PinnedSite(
            name: "Facebook", url: "https://www.facebook.com/", icon: "https://www.facebook.com/images/fb_icon_325x325.png",
            symbol: "f.circle.fill", color: 0x1c5fd6),
        PinnedSite(
            name: "Drive", url: "https://drive.google.com/", icon: "https://ssl.gstatic.com/images/branding/product/2x/drive_2020q4_48dp.png",
            symbol: "externaldrive.fill", color: 0x188a4e),
    ]
}

extension WindowKind {
    static let apps: [WindowKind] = [.web, .files, .notes, .settings]
    var name: String {
        switch self {
        case .web: "Trình duyệt"
        case .files: "File"
        case .notes: "Ghi chú"
        case .viewer: "Xem file"
        case .settings: "Cài đặt"
        }
    }
    var symbol: String {
        switch self {
        case .web: "globe"
        case .files: "folder.fill"
        case .notes: "square.and.pencil"
        case .viewer: "doc.richtext"
        case .settings: "gearshape.fill"
        }
    }
    /// Cỡ khi thu lại từ phóng to, chưa nhân `unit`.
    var size: CGSize {
        switch self {
        case .web: CGSize(width: 1040, height: 680)
        case .files: CGSize(width: 800, height: 510)
        case .notes: CGSize(width: 960, height: 560)
        case .viewer: CGSize(width: 860, height: 620)
        case .settings: CGSize(width: 760, height: 540)
        }
    }
}

final class DesktopViewController: UIViewController {
    let native = NativePointer()
    let keyboard = KeyboardInput()
    private(set) var state: DesktopState
    private(set) var preferences: DesktopPreferences
    private let store: DesktopLayoutStore

    private let wallpaper = UIImageView()
    private let home = HomeView()
    private let windowLayer = UIView()
    private let snap = UIView()
    private let menuBar = MenuBarView()
    private let dock = DockView()
    private let search = SearchView()
    private var menu: MenuView?
    private let toastView = GlassView()
    private let toastLabel = UILabel()
    private let lockView = UIView()
    private let cursorView = CursorView()

    private var views: [UUID: DesktopWindowView] = [:]
    private var targets: [UUID: KeyboardTarget] = [:]
    private var fullscreen: UUID?
    private var activeID: UUID?

    private enum Receiver: Equatable { case menu, search, menuBar, dock, window(UUID), desktop }
    private var hovered = Receiver.desktop
    private var capture: Receiver?
    private var clicks = 0
    private var lastDown = (time: 0.0, point: CGPoint.zero, button: PointerButton.left)

    init(store: DesktopLayoutStore = DesktopLayoutStore()) {
        self.store = store
        let layout = store.load()
        state = layout?.state ?? DesktopState()
        preferences = layout?.preferences ?? DesktopPreferences()
        super.init(nibName: nil, bundle: nil)
    }
    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        view.clipsToBounds = true
        snap.backgroundColor = UIColor(white: 1, alpha: 0.28)
        snap.layer.borderColor = UIColor(white: 1, alpha: 0.7).cgColor
        snap.layer.borderWidth = 1
        snap.isHidden = true
        search.isHidden = true
        toastView.isHidden = true
        toastLabel.numberOfLines = 3
        toastLabel.textAlignment = .center
        toastLabel.textColor = .deskText
        toastView.content.addSubview(toastLabel)
        buildLock()
        [wallpaper, home, windowLayer, snap, menuBar, dock, search, toastView, lockView, cursorView].forEach(view.addSubview)
        menuBar.onOpen = { [weak self] items, point in self?.showMenu(items, at: point) }
        home.onOpen = { [weak self] in self?.open(.files, Documents.relative($0)) }
        menuBar.onSearch = { [weak self] in self?.toggleSearch() }
        search.find = { [weak self] in self?.results(for: $0) ?? [] }
        search.onClose = { [weak self] in self?.closeSearch() }
        keyboard.onShortcut = { [weak self] in self?.shortcut($0) ?? false }
        registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (self: Self, _) in self.drawWallpaper() }
        applyPreferences()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        if view.bounds.size != state.screenSize || wallpaper.frame != view.bounds { relayout() }
    }

    /// Rút cáp: bỏ thao tác dở, giữ nguyên mọi cửa sổ.
    func disconnected() {
        send(.cancel)
        closeMenu()
        closeSearch()
        saveNow()
    }

    // MARK: Bố cục

    private func relayout() {
        guard view.bounds.width > 0, view.bounds.height > 0 else { return }
        let oldUnit = Desk.unit
        state.setScreen(view.bounds.size, scale: preferences.scale, topInset: 29, bottomInset: preferences.dockAutoHide ? 0 : preferences.dockIconSize + 30)
        Desk.unit = state.unit
        PageScript.screen = CGSize(width: view.bounds.width / state.unit, height: view.bounds.height / state.unit)
        let bounds = view.bounds
        wallpaper.frame = bounds
        home.frame = bounds
        windowLayer.frame = bounds
        lockView.frame = bounds
        lockView.subviews.first?.center = CGPoint(x: bounds.midX, y: bounds.midY)
        menuBar.frame = CGRect(x: 0, y: 0, width: bounds.width, height: 29.u)
        // Chừa chỗ phía trên cho hình phóng to và tên app
        let height = (preferences.dockIconSize * 1.45 + 80).u
        dock.frame = CGRect(x: 0, y: bounds.height - height - 5.u, width: bounds.width, height: height)
        search.frame = CGRect(x: bounds.midX - 320.u, y: bounds.height * 0.22, width: 640.u, height: search.height)
        if oldUnit != Desk.unit {
            home.setNeedsLayout()
            menuBar.setNeedsLayout()
            dock.setNeedsLayout()
            search.setNeedsLayout()
            for item in views.values {
                item.setNeedsLayout()
                item.content.restyle()
            }
        }
        drawWallpaper()
        cursorView.redraw()
        cursorView.center = state.cursor
        sync()
    }

    private var drawnWallpaper = ""
    private func drawWallpaper() {
        let size = view.bounds.size, dark = traitCollection.userInterfaceStyle == .dark
        let key = "\(preferences.wallpaperID) \(size) \(dark)"
        guard size.width > 0, key != drawnWallpaper else { return }
        drawnWallpaper = key
        wallpaper.image = Wallpaper.named(preferences.wallpaperID).image(size: size, dark: dark)
    }

    func updatePreferences(_ change: (inout DesktopPreferences) -> Void) {
        let old = preferences
        change(&preferences)
        applyPreferences()
        // Đổi cài đặt trên iPhone khi chưa nối màn hình: dựng desktop lúc này sẽ co cửa sổ theo cỡ iPhone
        if isViewLoaded { relayout() }
        if old.pins != preferences.pins || old.zooms != preferences.zooms {
            for case let item as BrowserView in views.values.map(\.content) { item.restyle() }
        }
        scheduleSave()
    }

    private func applyPreferences() {
        state.sensitivity = preferences.cursorSensitivity
        overrideUserInterfaceStyle = switch preferences.colorScheme {
        case .light: .light
        case .dark: .dark
        case .system: .unspecified
        }
        dock.iconSize = preferences.dockIconSize
        dock.magnifies = preferences.dockMagnify
    }

    func settingsChanged() {
        for case let item as SettingsView in views.values.map(\.content) { item.restyle() }
    }

    /// Đưa trạng thái lên màn hình.
    private func sync(animated: Bool = false) {
        for id in views.keys where state.window(id) == nil {
            let item = views.removeValue(forKey: id)
            targets[id] = nil
            item?.content.close()
            item?.removeFromSuperview()
        }
        if let id = fullscreen, state.window(id) == nil || state.activeWindowID != id { fullscreen = nil }
        for window in state.windows {
            let hidden = window.presentation == .minimized
            // Cửa sổ đang thu nhỏ chưa cần nội dung, mở ra mới tạo
            guard !hidden || views[window.id] != nil else { continue }
            let isNew = views[window.id] == nil
            let item = views[window.id] ?? make(window)
            windowLayer.bringSubviewToFront(item)
            item.isFramed = window.presentation == .normal
            item.isMaximized = window.presentation == .maximized
            item.isFullscreen = fullscreen == window.id
            let frame = item.isFullscreen ? view.bounds : window.frame
            if animated, !isNew, item.frame != frame, !item.isHidden {
                ease(0.22) {
                    item.frame = frame
                    item.layoutIfNeeded()
                }
            } else {
                item.frame = frame
            }
            if hidden != item.isHidden || isNew {
                item.isHidden = hidden
                if !hidden {
                    item.alpha = 0
                    ease(0.16) { item.alpha = 1 }
                }
            }
        }
        menuBar.isHidden = fullscreen != nil
        dock.isHidden = fullscreen != nil || (hidesDock && !dockIsNear)
        let active = state.activeWindowID
        if active != activeID {
            activeID = active
            for (id, item) in views { item.isActive = id == active }
            updateKeyboard()
        }
        updateChrome()
        if let preview = state.snapPreview {
            if snap.isHidden { snap.frame = CGRect(origin: state.cursor, size: .zero) }
            snap.isHidden = false
            snap.round(14.u)
            ease(0.18) { self.snap.frame = preview.insetBy(dx: 6.u, dy: 6.u) }
        } else {
            snap.isHidden = true
        }
    }

    /// Cửa sổ đang dùng phủ hết màn hình thì Dock cũng tự ẩn, không đụng tới tùy chọn của người dùng.
    private var hidesDock: Bool { preferences.dockAutoHide || state.activeWindowID.flatMap(state.window)?.presentation == .maximized }
    private var dockIsNear: Bool { state.cursor.y > view.bounds.height - (dock.isHidden ? 3.u : (preferences.dockIconSize + 40).u) }

    // MARK: Cửa sổ

    private func make(_ window: DesktopWindow) -> DesktopWindowView {
        let id = window.id
        let content: any WindowContent = switch window.kind {
        case .web: BrowserView(ref: window.contentRef, tabs: window.tabs ?? [])
        case .files: FilesView(path: window.contentRef)
        case .notes: NotesView(path: window.contentRef)
        case .viewer: ViewerView(path: window.contentRef)
        case .settings: SettingsView()
        }
        let item = DesktopWindowView(content)
        views[id] = item
        content.onChange = { [weak self, weak content] in
            guard let self, let content else { return }
            state.update(id, title: content.title, contentRef: content.contentRef, tabs: content.tabRefs)
            updateChrome()
            scheduleSave()
        }
        content.onKeyboardTarget = { [weak self] target in
            self?.targets[id] = target
            if self?.activeID == id { self?.updateKeyboard() }
        }
        item.lights.onClose = { [weak self] in self?.close(id) }
        item.lights.onMinimize = { [weak self] in self?.minimize(id) }
        item.lights.onZoom = { [weak self] in self?.toggle(id, .maximized) }
        windowLayer.addSubview(item)
        return item
    }

    @discardableResult
    func open(_ kind: WindowKind, _ ref: String? = nil) -> (any WindowContent)? {
        loadViewIfNeeded()
        // Một cửa sổ là đủ cho cài đặt, và cho mỗi file đang xem
        if let old = state.windows.last(where: { $0.kind == kind && (kind == .settings || kind != .web && $0.contentRef == ref && ref != nil) }) {
            focus(old.id)
            return views[old.id]?.content
        }
        if kind == .web, WebTab.isFull {
            toast(WebTab.tooMany)
            return nil
        }
        let id = state.open(kind, title: kind.name, contentRef: ref, size: kind.size)
        // Bấm vào app nào cũng phủ hết màn hình; nút xanh, nhấp đúp hoặc kéo thanh tiêu đề thì thu lại
        state.toggle(id, .maximized)
        sync()
        scheduleSave()
        return views[id]?.content
    }

    /// Nhấp vào app trên Dock: đưa cửa sổ đang có lên, chưa có thì mở.
    func activate(_ kind: WindowKind) {
        let all = state.windows.filter { $0.kind == kind }
        if let id = (all.last { $0.presentation != .minimized } ?? all.last)?.id { focus(id) } else { open(kind) }
    }

    func openFile(_ url: URL) {
        guard let path = Documents.relative(url) else { return }
        switch FileName.kind(of: url.lastPathComponent) {
        case .text:
            if let notes = state.windows.last(where: { $0.kind == .notes }) {
                focus(notes.id)
                (views[notes.id]?.content as? NotesView)?.show(url)
            } else {
                open(.notes, path)
            }
        case .unsupported: toast("App chưa mở được loại file “\(url.pathExtension)”. File vẫn còn trong app Tệp của iPhone.")
        default: open(.viewer, path)
        }
    }

    func downloaded(_ url: URL) {
        NotificationCenter.default.post(name: .documentsChanged, object: nil)
        toast("Đã tải “\(url.lastPathComponent)” vào mục Tải về.")
        if FileName.kind(of: url.lastPathComponent) == .pdf { openFile(url) }
    }

    func focus(_ id: UUID) {
        leaveFullscreen()
        state.focus(id)
        sync()
        scheduleSave()
    }

    func close(_ id: UUID) {
        if fullscreen == id { leaveFullscreen() }
        views[id]?.content.save()
        state.close(id)
        sync()
        scheduleSave()
    }

    func close(_ content: any WindowContent) {
        if let id = id(of: content) { close(id) }
    }

    func minimize(_ id: UUID) {
        if fullscreen == id { leaveFullscreen() }
        state.minimize(id)
        sync()
        scheduleSave()
    }

    func toggle(_ id: UUID, _ presentation: WindowPresentation) {
        leaveFullscreen()
        state.toggle(id, presentation)
        sync(animated: true)
        scheduleSave()
    }

    /// Trang của các cửa sổ chưa dựng nội dung.
    var sleepingPages: Int { state.windows.filter { views[$0.id] == nil }.map(\.pages).reduce(0, +) }

    private func id(of content: any WindowContent) -> UUID? { views.first { $0.value.content === content }?.key }
    private var active: DesktopWindowView? { activeID.flatMap { views[$0] } }
    var activeWeb: WebTab? { (active?.content as? BrowserView)?.usableTab }
    var activeTitle: String { search.isHidden ? activeID.flatMap(state.window)?.kind.name ?? "desktop" : "Tìm nhanh" }

    /// Trang xin toàn màn hình: cửa sổ phủ cả desktop.
    func setFullscreen(_ content: any WindowContent, _ on: Bool) {
        guard let id = id(of: content) else { return }
        if on {
            state.focus(id)
            fullscreen = id
            toast("\((content as? BrowserView)?.usableTab?.host ?? content.title) đang hiện toàn màn hình. Nhấn Esc để thoát.")
        } else if fullscreen == id {
            fullscreen = nil
        }
        sync(animated: true)
    }

    private func leaveFullscreen() {
        guard let id = fullscreen else { return }
        fullscreen = nil
        (views[id]?.content as? BrowserView)?.usableTab?.exitFullscreen()
    }

    func openOnPhone() { (active?.content as? BrowserView)?.openOnPhone() }

    // MARK: Con trỏ

    func send(_ input: PointerInput) {
        guard isViewLoaded, state.screenSize.width > 0, !isLocked else { return }
        switch input {
        case .move(let delta, let dt):
            state.moveCursor(by: delta, dt: dt)
            cursorView.center = state.cursor
            state.isDragging ? sync() : moved()
        case .down(let button): pressed(button)
        case .up(let button): released(button)
        case .scroll(let delta):
            closeMenu()
            guard case .window(let id) = receiver(at: state.cursor), let item = views[id] else { return }
            let scaled = CGPoint(x: delta.x * 1.6 * state.unit, y: delta.y * 1.6 * state.unit)
            item.content.scroll(by: scaled, at: item.convert(state.cursor, from: view))
        case .cancel:
            state.cancelDrag()
            deliver(event(.cancel), to: capture ?? hovered)
            capture = nil
            sync()
        }
    }

    private func event(_ phase: PointerEvent.Phase, _ button: PointerButton? = nil) -> PointerEvent {
        PointerEvent(phase: phase, button: button, clickCount: phase == .move ? 0 : clicks, modifiers: keyboard.modifiers, point: state.cursor)
    }

    private func receiver(at point: CGPoint) -> Receiver {
        if let menu, menu.frame.contains(point) { return .menu }
        if !search.isHidden, search.frame.contains(point) { return .search }
        if let fullscreen { return .window(fullscreen) }
        if menuBar.frame.contains(point) { return .menuBar }
        if !dock.isHidden, dock.point(inside: dock.convert(point, from: view), with: nil) { return .dock }
        switch state.hitTest(point) {
        case .desktop: return .desktop
        case .window(let id), .resize(let id, _): return .window(id)
        }
    }

    private func moved() {
        if hidesDock, dock.isHidden == dockIsNear, fullscreen == nil { dock.isHidden = !dockIsNear }
        let next = capture ?? receiver(at: state.cursor)
        if next != hovered {
            var leave = event(.cancel)
            leave.point = CGPoint(x: -1, y: -1)
            if capture == nil { deliver(leave, to: hovered) }
            hovered = next
        }
        deliver(event(.move), to: next)
        if menu != nil, next == .menuBar { menuBar.hoveredMenu() }
        refreshCursor()
    }

    private func pressed(_ button: PointerButton) {
        let now = CACurrentMediaTime(), point = state.cursor
        let isRepeat = button == lastDown.button && now - lastDown.time < 0.4 && hypot(point.x - lastDown.point.x, point.y - lastDown.point.y) < 5.u
        clicks = isRepeat ? clicks + 1 : 1
        lastDown = (now, point, button)
        var target = receiver(at: point)
        if menu != nil, target != .menu {
            closeMenu()
            target = receiver(at: point)
            // Nhấp ra ngoài chỉ để đóng menu
            if target != .menuBar {
                capture = .desktop
                return
            }
        }
        if !search.isHidden, target != .search, target != .menu { closeSearch() }
        capture = target
        if case .window(let id) = target {
            if state.activeWindowID != id { focus(id) }
            if button == .left, fullscreen == nil, beginDrag(id, at: point) { return }
        }
        deliver(event(.down, button), to: target)
    }

    private func beginDrag(_ id: UUID, at point: CGPoint) -> Bool {
        if case .resize(_, let edges) = state.hitTest(point) {
            state.beginDrag(id, edges: edges)
            return true
        }
        guard let item = views[id] else { return false }
        let local = item.convert(point, from: view)
        guard local.y < 52.u, !item.lights.frame.contains(local) else { return false }
        let hit = item.content.hitTest(local, with: nil)
        guard hit?.ancestor(DexControl.self) == nil, hit?.ancestor(DesktopTextView.self) == nil else { return false }
        if clicks == 2 { toggle(id, .maximized) } else { state.beginDrag(id) }
        return true
    }

    private func released(_ button: PointerButton) {
        let target = capture ?? receiver(at: state.cursor)
        capture = nil
        if state.isDragging {
            state.endDrag()
            sync(animated: true)
            scheduleSave()
            return
        }
        deliver(event(.up, button), to: target)
        if button == .right, target == receiver(at: state.cursor) {
            let items: [MenuItem] = switch target {
            case .window(let id): views[id].map { $0.content.menu(at: $0.convert(state.cursor, from: view)) } ?? []
            case .desktop: [
                MenuItem("Đổi hình nền…") { [weak self] in self?.open(.settings) },
                MenuItem("Tìm nhanh", shortcut: "⌘K") { [weak self] in self?.toggleSearch() },
            ]
            default: []
            }
            if target == .dock, let (item, top) = dock.item(at: dock.convert(state.cursor, from: view)) {
                showMenu(item.menu(), at: dock.convert(top, to: view), above: true)
            } else if !items.isEmpty {
                showMenu(items, at: state.cursor)
            }
        }
        moved()
    }

    private func deliver(_ event: PointerEvent, to target: Receiver) {
        func local(_ item: UIView) -> PointerEvent {
            var copy = event
            copy.point = item.convert(event.point, from: view)
            return copy
        }
        switch target {
        case .menu: if let menu { native.handle(local(menu), in: menu) }
        case .search: native.handle(local(search), in: search)
        case .menuBar: native.handle(local(menuBar), in: menuBar)
        case .dock:
            dock.hover(event.phase == .cancel ? nil : local(dock).point)
            if event.button != .right { native.handle(local(dock), in: dock) }
        case .window(let id):
            guard let item = views[id] else { return }
            let event = local(item)
            // Trang web nhận chuột theo đường riêng, nên ba nút xử lý trước
            if event.phase != .cancel, !item.lights.isHidden, item.lights.frame.contains(event.point) {
                native.handle(local(item.lights), in: item.lights)
            } else {
                item.content.pointer(event)
            }
        case .desktop: home.pointer(event)
        }
    }

    func refreshCursor() {
        guard !state.isDragging else { return }
        var style = CursorStyle.arrow
        if case .window(let id) = capture ?? receiver(at: state.cursor), let item = views[id] {
            if fullscreen == nil, capture == nil, case .resize(_, let edges) = state.hitTest(state.cursor) {
                style = switch edges {
                case [.left], [.right]: .horizontal
                case [.top], [.bottom]: .vertical
                case [.left, .top], [.right, .bottom]: .diagonalDown
                default: .diagonalUp
                }
            } else {
                let point = item.convert(state.cursor, from: view)
                let hit = item.content.hitTest(point, with: nil)
                style = hit?.ancestor(DesktopTextView.self) != nil ? .text : item.lights.frame.contains(point) ? .arrow : item.content.cursorStyle
            }
        }
        cursorView.style = style
    }

    // MARK: Menu, Dock

    /// `above`: đáy menu nằm ở `point`, dùng cho Dock.
    func showMenu(_ items: [MenuItem], at point: CGPoint, above: Bool = false) {
        closeMenu()
        guard !items.isEmpty else { return }
        let room = view.bounds.insetBy(dx: 6.u, dy: 6.u)
        let menu = MenuView(items, within: room.size) { [weak self] action in
            self?.closeMenu()
            action()
        }
        let y = above ? point.y - menu.bounds.height : point.y
        menu.frame.origin = CGPoint(
            x: max(room.minX, min(point.x, room.maxX - menu.bounds.width)), y: max(room.minY, min(y, room.maxY - menu.bounds.height)))
        view.insertSubview(menu, belowSubview: toastView)
        self.menu = menu
    }

    func showMenuAtCursor(_ items: [MenuItem]) { showMenu(items, at: state.cursor) }

    private func closeMenu() {
        menu?.removeFromSuperview()
        menu = nil
    }

    private var chrome = ""

    /// Dựng lại thanh menu và Dock khi có gì đổi.
    private func updateChrome() {
        let active = activeID.flatMap(state.window)
        let key = "\(active?.kind.rawValue ?? "-")" + state.windows.map {
            "\($0.id)\($0.presentation == .minimized)\($0.presentation == .minimized ? $0.title : "")\($0.kind)"
        }.sorted().joined() + PinnedSite.all.map { $0.url + $0.icon }.joined()
        guard key != chrome else { return }
        chrome = key
        menuBar.menus = menus(for: active?.kind)
        dock.items = dockItems()
    }

    private func menus(for kind: WindowKind?) -> [(title: String, items: () -> [MenuItem])] {
        let act: (@escaping (DesktopViewController) -> Void) -> () -> Void = { work in { [weak self] in if let self { work(self) } } }
        func onActive(_ work: @escaping (DesktopViewController, UUID) -> Void) -> () -> Void { act { if let id = $0.activeID { work($0, id) } } }
        let general: () -> [MenuItem] = {
            [
                MenuItem("Cài đặt…", shortcut: "⌘,", action: act { $0.open(.settings) }),
                MenuItem("Tìm nhanh", shortcut: "⌘K", action: act { $0.toggleSearch() }),
            ]
        }
        let new: () -> [MenuItem] = { WindowKind.apps.dropLast().map { kind in MenuItem(kind.name, symbol: kind.symbol, action: act { $0.open(kind) }) } }
        guard let kind else { return [("", general), ("Desktop", general), ("Mở", new)] }
        let close = MenuItem("Đóng cửa sổ", shortcut: "⌘W", action: onActive { $0.close($1) })
        var menus: [(title: String, items: () -> [MenuItem])] = [
            ("", general),
            (kind.name, { [
                MenuItem("Thu nhỏ", shortcut: "⌘M", action: onActive { $0.minimize($1) }),
                MenuItem("Đóng mọi cửa sổ \(kind.name)", action: act { desktop in
                    desktop.state.windows.filter { $0.kind == kind }.forEach { desktop.close($0.id) }
                }),
            ] }),
            ("Tệp", { new() + [.line, close] }),
            ("Sửa", {
                let item: (String, String, Character) -> MenuItem = { name, key, letter in
                    MenuItem(name, shortcut: key, action: act { $0.keyboard.edit(letter) })
                }
                return [
                    item("Hoàn tác", "⌘Z", "z"), .line, item("Cắt", "⌘X", "x"), item("Chép", "⌘C", "c"), item("Dán", "⌘V", "v"), .line,
                    item("Chọn tất cả", "⌘A", "a"),
                ]
            }),
            ("Cửa sổ", { [weak self] in
                guard let self else { return [] }
                let place: (String, String, WindowPresentation) -> MenuItem = { name, icon, presentation in
                    MenuItem(name, symbol: icon, action: onActive { $0.toggle($1, presentation) })
                }
                return [
                    place("Phóng to", "rectangle.inset.filled", .maximized), place("Nửa trái", "rectangle.lefthalf.filled", .snappedLeft),
                    place("Nửa phải", "rectangle.righthalf.filled", .snappedRight), .line,
                ] + windowItems(state.windows)
            }),
        ]
        if kind == .web { menus.insert(("Trang", { [weak self] in (self?.active?.content as? BrowserView)?.pageActions ?? [] }), at: 4) }
        return menus
    }

    private func windowItems(_ windows: [DesktopWindow]) -> [MenuItem] {
        windows.map { window in
            MenuItem(String(window.title.prefix(60)), isOn: window.id == activeID) { [weak self] in self?.focus(window.id) }
        }
    }

    private func dockItems() -> [DockItem] {
        var items = WindowKind.apps.map { kind in
            DockItem(
                id: kind.rawValue, name: kind.name, tile: { TileView(kind) },
                isRunning: state.windows.contains { $0.kind == kind }, open: { [weak self] in self?.activate(kind) },
                menu: { [weak self] in
                    guard let self else { return [] }
                    let windows = windowItems(state.windows.filter { $0.kind == kind })
                    return windows + (windows.isEmpty ? [] : [.line]) + [MenuItem(kind == .settings ? "Mở" : "Cửa sổ mới") { [weak self] in self?.open(kind) }]
                })
        }
        items += PinnedSite.all.enumerated().map { i, site in
            let open: () -> Void = { [weak self] in self?.openSite(site) }
            return DockItem(
                id: site.url, name: site.name, tile: { TileView(site) }, isRunning: false, startsGroup: i == 0, open: open,
                menu: { site.menu(open: open) })
        }
        items += state.windows.filter { $0.presentation == .minimized }.enumerated().map { i, window in
            let open: () -> Void = { [weak self] in self?.focus(window.id) }
            return DockItem(
                id: window.id.uuidString, name: String(window.title.prefix(60)),
                tile: { TileView(window.kind) }, isRunning: true, startsGroup: i == 0, open: open,
                menu: { [MenuItem("Mở lại", action: open), MenuItem("Đóng") { [weak self] in self?.close(window.id) }] })
        }
        return items
    }

    func openSite(_ site: PinnedSite) {
        let same = state.windows.last { $0.kind == .web && site.isShown(at: $0.contentRef) }
        if let same { focus(same.id) } else { open(.web, site.url) }
    }

    // MARK: Tìm nhanh

    func toggleSearch() {
        guard search.isHidden else { return closeSearch() }
        closeMenu()
        search.isHidden = false
        search.reset()
        updateKeyboard()
    }

    private func closeSearch() {
        guard !search.isHidden else { return }
        search.isHidden = true
        updateKeyboard()
    }

    private func results(for text: String) -> [SearchResult] {
        var results = WindowKind.apps.filter { Search.matches(text, $0.name) }.map { kind in
            SearchResult(title: kind.name, detail: "App", symbol: kind.symbol) { [weak self] in self?.activate(kind) }
        }
        results += PinnedSite.all.filter { Search.matches(text, $0.name) }.map { site in
            SearchResult(title: site.name, detail: "Trang web", symbol: "globe") { [weak self] in self?.openSite(site) }
        }
        results += state.windows.filter { Search.matches(text, $0.title) && $0.title != $0.kind.name }.map { window in
            SearchResult(title: window.title, detail: "Cửa sổ đang mở", symbol: "macwindow") { [weak self] in self?.focus(window.id) }
        }
        let files = FileManager.default.enumerator(at: Documents.root, includingPropertiesForKeys: nil, options: .skipsHiddenFiles)
        // Chừa một dòng cho mục tìm trên web
        while results.count < 7, let url = files?.nextObject() as? URL {
            guard !url.hasDirectoryPath, Search.matches(text, url.lastPathComponent) else { continue }
            let isNote = FileName.kind(of: url.lastPathComponent) == .text
            results.append(SearchResult(
                title: isNote ? url.deletingPathExtension().lastPathComponent : url.lastPathComponent, detail: isNote ? "Ghi chú" : "File",
                symbol: isNote ? "note.text" : "doc") { [weak self] in self?.openFile(url) })
        }
        results = Array(results.prefix(7))
        if let url = destination(for: text) {
            let isSearch = url.host() == "www.google.com" && url.path() == "/search"
            results.append(SearchResult(title: text, detail: isSearch ? "Tìm trên Google" : "Mở trang", symbol: isSearch ? "magnifyingglass" : "globe") { [weak self] in
                self?.open(.web, url.absoluteString)
            })
        }
        return results
    }

    // MARK: Bàn phím

    private func updateKeyboard() {
        keyboard.setTarget(search.isHidden ? activeID.flatMap { targets[$0] } : search.target)
    }

    private func shortcut(_ press: KeyPress) -> Bool {
        var press = press
        // Dấu + nằm trên phím =, phải giữ Shift mới ra
        if press.modifiers == [.command, .shift], [.character("+"), .character("=")].contains(press.key) { press.modifiers = .command }
        if press.key == .tab, press.modifiers == .option {
            leaveFullscreen()
            state.cycle()
            sync()
            return true
        }
        guard press.modifiers == .command, case .character(let letter) = press.key else { return false }
        switch letter.lowercased() {
        case "k": toggleSearch()
        case ",": open(.settings)
        case "m": activeID.map(minimize)
        default:
            if active?.content.perform(press) == true { return true }
            switch letter.lowercased() {
            case "w": activeID.map { close($0) }
            case "n": open(activeID.flatMap(state.window)?.kind == .notes ? .notes : .web)
            default: return false
            }
        }
        return true
    }

    // MARK: Thông báo, khóa

    private var toastTimer: Timer?

    func toast(_ text: String) {
        guard isViewLoaded, view.bounds.width > 0 else { return }
        toastLabel.text = text
        toastLabel.font = .systemFont(ofSize: 14.u, weight: .medium)
        let size = toastLabel.sizeThatFits(CGSize(width: 520.u, height: 200.u))
        toastView.frame = CGRect(x: view.bounds.midX - size.width / 2 - 20.u, y: 46.u, width: size.width + 40.u, height: size.height + 22.u)
        toastView.radius = min(22.u, toastView.bounds.height / 2)
        toastLabel.frame = CGRect(x: 20.u, y: 11.u, width: size.width, height: size.height)
        toastView.isHidden = false
        toastView.alpha = 1
        toastTimer?.invalidate()
        toastTimer = Timer.scheduledTimer(withTimeInterval: 4, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated { self?.toastView.isHidden = true }
        }
        UIAccessibility.post(notification: .announcement, argument: text)
    }

    var isLocked = false {
        didSet {
            guard isViewLoaded else { return }
            lockView.isHidden = !isLocked
            cursorView.isHidden = isLocked
        }
    }

    private func buildLock() {
        lockView.backgroundColor = .black
        lockView.isHidden = true
        let label = UILabel()
        label.text = "Mở iPhone DeX trên iPhone để dùng tiếp"
        label.textColor = .white
        label.font = .systemFont(ofSize: 22)
        label.sizeToFit()
        lockView.addSubview(label)
    }

    // MARK: Lưu

    private var saveTimer: Timer?

    private func scheduleSave() {
        guard saveTimer == nil else { return }
        saveTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: false) { [weak self] _ in MainActor.assumeIsolated { self?.saveLayout() } }
    }

    private func saveLayout() {
        saveTimer?.invalidate()
        saveTimer = nil
        guard state.screenSize.width > 0 || state.windows.isEmpty else { return }
        do { try store.save(DesktopLayout(state: state, preferences: preferences)) } catch { toast("Không lưu được bố cục: \(error.localizedDescription)") }
    }

    func saveNow() {
        for item in views.values { item.content.save() }
        saveLayout()
    }
}

extension Notification.Name {
    /// File bị đổi tên hoặc xóa. `object`: URL cũ, `userInfo["to"]`: URL mới nếu đổi tên.
    static let documentMoved = Notification.Name("documentMoved")
    static let documentsChanged = Notification.Name("documentsChanged")
}
