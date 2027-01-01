import DesktopCore
import UIKit
import WebKit

@MainActor
final class WebTab: NSObject, WKNavigationDelegate, WKUIDelegate {
    enum Decision { case allow, cancel, load }
    struct Choice {
        var items: [String], selected: Int, disabled: Set<Int>
        var choose: (Int) -> Void
    }
    struct Failure { var message: String, url: URL? }

    let webView: WKWebView
    let isPopup: Bool
    /// Tên miền thật của trang đang hiện, lấy từ `webView.url`.
    private(set) var host: String?
    private(set) var failure: Failure?
    private(set) var cursor = CursorStyle.arrow
    private(set) var isFullscreen = false
    /// Ô đang nhận chữ. `host` lấy từ khung phía Swift, trang không khai được.
    private(set) var target: WebTextTarget?

    var onChange: (() -> Void)?
    var onFinish: (() -> Void)?
    var onError: ((_ message: String, _ url: URL?) -> Void)?
    var onTarget: (() -> Void)?
    var onCursor: (() -> Void)?
    var onChoice: ((Choice) -> Void)?
    var onMenu: ((_ link: URL?, _ text: String) -> Void)?
    var onFullscreen: ((Bool) -> Void)?
    var onNotice: ((String) -> Void)?
    /// Trang mở tab mới. `popup` khác nil thì trang con nối với trang mẹ, phải dùng đúng trang đó.
    var onOpen: ((_ request: URLRequest?, _ popup: WebTab?) -> Void)?
    var onClose: (() -> Void)?
    var onNeedsTouch: (() -> Void)?

    private static let all = NSHashTable<WebTab>.weakObjects()
    static var liveCount: Int { all.allObjects.filter { !$0.isClosed }.count }
    /// Cửa sổ đang thu nhỏ từ lần trước chưa dựng trang, nhưng mở ra là có nên phải tính trước.
    static var isFull: Bool { liveCount + (Session.isConnected ? Session.desktop.sleepingPages : 0) >= DesktopLayout.maxWebPages }
    static let tooMany = "Đang mở \(DesktopLayout.maxWebPages) trang, là mức tối đa. Hãy đóng bớt một trang."
    /// Trang desktop thêm nhận dạng Safari và tên app để Google trả bản mới; khung chính `accounts.google.com` để `nil` giữ nguyên UA gốc (quyết định 15).
    static let desktopUserAgent =
        "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Safari/605.1.15 DeX/1.0"
    private var isClosed = false
    private let isDesktop: Bool

    /// Cỡ trang: theo cỡ giao diện trên màn hình rời, theo bề ngang máy khi mở trên iPhone.
    var viewport = PageScript.desktopViewport() {
        didSet {
            guard viewport != oldValue, isDesktop else { return }
            PageScript.addScripts(to: webView.configuration.userContentController, viewport: viewport)
            Task { _ = await call("viewport", ["content": viewport], in: nil) }
        }
    }

    /// Tab của lần trước, chọn tới mới tải để đỡ tốn bộ nhớ và mạng.
    var pending: URL?
    /// Địa chỉ để lần sau mở lại.
    var address: URL? {
        guard let url = webView.url ?? failure?.url ?? pending, ["http", "https"].contains(url.scheme) else { return nil }
        return url
    }

    /// Lần tải do app gọi, gồm cả các chuyển hướng của nó.
    var isAppLoad = false
    private var observers: [NSKeyValueObservation] = []

    init(configuration: WKWebViewConfiguration? = nil, onPhone: Bool = false) {
        isPopup = configuration != nil
        let resolved = configuration ?? PageScript.makeConfiguration(onPhone: onPhone)
        isDesktop = resolved.defaultWebpagePreferences.preferredContentMode == .desktop
        webView = WKWebView(frame: CGRect(x: 0, y: 0, width: 1024, height: 640), configuration: resolved)
        super.init()
        Self.all.add(self)
        applyUserAgent(for: nil)
        webView.navigationDelegate = self
        webView.uiDelegate = self
        webView.allowsBackForwardNavigationGestures = false
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        // iOS làm nhòe mép trên khi trang chạm mép màn hình, tức là lúc xem video toàn màn hình
        webView.scrollView.topEdgeEffect.isHidden = true
        let changed: @MainActor () -> Void = { [weak self] in self?.onChange?() }
        observers = [
            webView.observe(\.title) { _, _ in MainActor.assumeIsolated(changed) },
            webView.observe(\.isLoading) { _, _ in MainActor.assumeIsolated(changed) },
            webView.observe(\.estimatedProgress) { _, _ in MainActor.assumeIsolated(changed) },
            webView.observe(\.canGoBack) { _, _ in MainActor.assumeIsolated(changed) },
            webView.observe(\.canGoForward) { _, _ in MainActor.assumeIsolated(changed) },
        ]
    }

    var title: String {
        if let title = webView.title, !title.isEmpty { return title }
        return host ?? address?.host() ?? "Trang mới"
    }

    func close() {
        isClosed = true
        jobs = []
        observers = []
        webView.stopLoading()
        webView.navigationDelegate = nil
        webView.uiDelegate = nil
        webView.removeFromSuperview()
        webView.closeAllMediaPresentations {}
        webView.loadHTMLString("", baseURL: nil)
    }

    // MARK: Tải trang

    func load(_ request: URLRequest) {
        isAppLoad = true
        pending = nil
        failure = nil
        applyUserAgent(for: request.url)
        webView.load(request)
        onChange?()
    }

    func reload() {
        if let failure, let url = failure.url ?? webView.url {
            load(URLRequest(url: url))
        } else {
            webView.reload()
        }
    }

    /// Trang tự sang tên miền khác thì iOS có thể mở app YouTube hay Gmail thay cho trang.
    /// `load` không làm vậy, nên hủy rồi tải lại bằng `load`.
    static func decide(
        url: URL?, method: String?, isMainFrame: Bool, type: WKNavigationType, from host: String?, isAppLoad: Bool
    ) -> Decision {
        guard let url, let scheme = url.scheme?.lowercased() else { return .cancel }
        switch scheme {
        case "about": return .allow
        case "blob", "data": return isMainFrame ? .cancel : .allow
        case "http", "https": break
        default: return .cancel
        }
        let leavesSite = isMainFrame && method == "GET" && type != .backForward && url.host() != host
        return leavesSite && !isAppLoad ? .load : .allow
    }

    static func isGoogleLogin(_ url: URL?) -> Bool { url?.host()?.lowercased() == "accounts.google.com" }

    static func userAgent(for url: URL?, isDesktop: Bool) -> String? {
        isDesktop && !isGoogleLogin(url) ? desktopUserAgent : nil
    }

    private func applyUserAgent(for url: URL?) {
        let agent = Self.userAgent(for: url, isDesktop: isDesktop)
        if webView.customUserAgent != agent { webView.customUserAgent = agent }
    }

    func webView(
        _ webView: WKWebView, decidePolicyFor action: WKNavigationAction, preferences: WKWebpagePreferences,
        decisionHandler: @escaping @MainActor @Sendable (WKNavigationActionPolicy, WKWebpagePreferences) -> Void
    ) {
        let isMain = action.targetFrame?.isMainFrame == true
        // Đăng nhập Google chỉ dùng một cấu hình đã chọn (research.md, quyết định 15), kể cả từ trang bản di động
        if isMain, Self.isGoogleLogin(action.request.url) { preferences.preferredContentMode = .desktop }
        // `<a download>` của trang tự tạo thường là blob, không đi qua bước chặn scheme
        if action.shouldPerformDownload, ["http", "https", "blob", "data"].contains(action.request.url?.scheme?.lowercased()) {
            return decisionHandler(.download, preferences)
        }
        let decision = Self.decide(
            url: action.request.url, method: action.request.httpMethod,
            isMainFrame: action.targetFrame?.isMainFrame ?? true, type: action.navigationType, from: host,
            // Mở cửa sổ mới (khung đích nil) thì `createWebViewWith` lo; trang bật lên mà tải lại thì đứt nối với trang mẹ
            isAppLoad: isAppLoad || isPopup || action.targetFrame == nil)
        if decision == .allow, isMain { applyUserAgent(for: action.request.url) }
        decisionHandler(decision == .allow ? .allow : .cancel, preferences)
        if decision == .load { load(action.request) }
    }

    func webView(
        _ webView: WKWebView, decidePolicyFor response: WKNavigationResponse,
        decisionHandler: @escaping @MainActor @Sendable (WKNavigationResponsePolicy) -> Void
    ) {
        let http = response.response as? HTTPURLResponse
        let attached = http?.value(forHTTPHeaderField: "Content-Disposition")?.lowercased().hasPrefix("attachment") == true
        let pdf = response.isForMainFrame && response.response.mimeType == "application/pdf"
        decisionHandler(attached || pdf || !response.canShowMIMEType ? .download : .allow)
    }

    func webView(_ webView: WKWebView, navigationAction: WKNavigationAction, didBecome download: WKDownload) { start(download) }
    func webView(_ webView: WKWebView, navigationResponse: WKNavigationResponse, didBecome download: WKDownload) { start(download) }
    private func start(_ download: WKDownload) {
        isAppLoad = false
        Downloads.shared.start(download)
        onChange?()
    }

    func webView(
        _ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
        for action: WKNavigationAction, windowFeatures: WKWindowFeatures
    ) -> WKWebView? {
        guard !Self.isFull else {
            onNotice?(Self.tooMany)
            return nil
        }
        guard mayOpenWindow() else {
            onNotice?("Đã chặn \(host ?? "trang") tự mở cửa sổ mới.")
            return nil
        }
        if action.navigationType == .linkActivated, action.request.url?.host() != nil {
            onOpen?(action.request, nil)
            return nil
        }
        let popup = WebTab(configuration: configuration)
        popup.applyUserAgent(for: action.request.url)
        onOpen?(nil, popup)
        return popup.webView
    }

    /// WebKit coi mọi lệnh của app là thao tác của người dùng, kể cả rê chuột. Nên trên màn hình rời,
    /// mỗi cú nhấp hoặc phím chỉ được mở một cửa sổ. Trên iPhone chạm thật thì WebKit tự lo.
    private func mayOpenWindow() -> Bool {
        if webView.window === Session.phone?.view.window { return true }
        defer { windowGesture = .distantPast }
        return Date().timeIntervalSince(windowGesture) < 5
    }

    func webViewDidClose(_ webView: WKWebView) { onClose?() }

    func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) {
        isAppLoad = false
        host = webView.url?.host()
        failure = nil
        (press, hover, focus) = (nil, nil, nil)
        cursor = .arrow
        setTarget(nil, frame: nil)
        leaveFullscreen()
        onChange?()
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) { onFinish?() }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: any Error) {
        fail(error)
    }
    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: any Error) { fail(error) }

    private func fail(_ error: any Error) {
        let error = error as NSError
        // Do chính app hoặc trang hủy (102: chính sách điều hướng), không phải lỗi
        if error.code == NSURLErrorCancelled || (error.domain == "WebKitErrorDomain" && error.code == 102) { return }
        isAppLoad = false
        let insecure = error.code == NSURLErrorAppTransportSecurityRequiresSecureConnection
        report(
            insecure ? "Trang này chỉ có kết nối http, không mã hóa, nên app không mở." : error.localizedDescription,
            error.userInfo[NSURLErrorFailingURLErrorKey] as? URL)
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        (press, hover, focus) = (nil, nil, nil)
        setTarget(nil, frame: nil)
        leaveFullscreen()
        report("Trang đã dừng vì iPhone thiếu bộ nhớ hoặc trang bị lỗi.", webView.url)
    }

    private func report(_ message: String, _ url: URL?) {
        failure = Failure(message: message, url: url)
        onError?(message, url)
        onChange?()
    }

    // MARK: Hộp hỏi và quyền

    private func name(_ frame: WKFrameInfo) -> String { frame.securityOrigin.host.isEmpty ? "Trang" : frame.securityOrigin.host }

    func webView(
        _ webView: WKWebView, runJavaScriptAlertPanelWithMessage message: String, initiatedByFrame frame: WKFrameInfo,
        completionHandler: @escaping @MainActor @Sendable () -> Void
    ) {
        PhonePrompts.alert("\(name(frame)) cho biết", message) { completionHandler() }
    }

    func webView(
        _ webView: WKWebView, runJavaScriptConfirmPanelWithMessage message: String, initiatedByFrame frame: WKFrameInfo,
        completionHandler: @escaping @MainActor @Sendable (Bool) -> Void
    ) {
        PhonePrompts.confirm("\(name(frame)) hỏi", message, button: "OK") { completionHandler($0) }
    }

    func webView(
        _ webView: WKWebView, runJavaScriptTextInputPanelWithPrompt prompt: String, defaultText: String?, initiatedByFrame frame: WKFrameInfo,
        completionHandler: @escaping @MainActor @Sendable (String?) -> Void
    ) {
        PhonePrompts.text("\(name(frame)) hỏi", prompt, value: defaultText ?? "", button: "OK") { completionHandler($0) }
    }

    func webView(
        _ webView: WKWebView, runOpenPanelWith parameters: WKOpenPanelParameters, initiatedByFrame frame: WKFrameInfo,
        completionHandler: @escaping @MainActor @Sendable ([URL]?) -> Void
    ) {
        PhonePrompts.files(multiple: parameters.allowsMultipleSelection, folders: parameters.allowsDirectories) { completionHandler($0) }
    }

    func webView(
        _ webView: WKWebView, requestMediaCapturePermissionFor origin: WKSecurityOrigin, initiatedByFrame frame: WKFrameInfo, type: WKMediaCaptureType,
        decisionHandler: @escaping @MainActor @Sendable (WKPermissionDecision) -> Void
    ) {
        deny(frame, type == .microphone ? "micro" : type == .camera ? "camera" : "camera và micro", decisionHandler)
    }

    func webView(
        _ webView: WKWebView, requestGeolocationPermissionFor origin: WKSecurityOrigin, initiatedByFrame frame: WKFrameInfo,
        decisionHandler: @escaping @MainActor @Sendable (WKPermissionDecision) -> Void
    ) {
        deny(frame, "vị trí", decisionHandler)
    }

    func webView(
        _ webView: WKWebView, requestDeviceOrientationAndMotionPermissionFor origin: WKSecurityOrigin, initiatedByFrame frame: WKFrameInfo,
        decisionHandler: @escaping @MainActor @Sendable (WKPermissionDecision) -> Void
    ) {
        deny(frame, "cảm biến chuyển động", decisionHandler)
    }

    private func deny(_ frame: WKFrameInfo, _ what: String, _ decide: (WKPermissionDecision) -> Void) {
        decide(.deny)
        onNotice?("\(name(frame)) xin dùng \(what). App không cấp quyền này.")
    }

    // MARK: Gọi `page.js`

    private enum Job {
        case pointer(PointerEvent)
        case wheel(CGPoint, at: CGPoint, KeyModifiers)
        case other(@MainActor () async -> Void)
    }
    /// Một khung trong chuỗi khung lồng nhau, từ trang chính tới khung dưới con trỏ.
    private struct Hop {
        var frame: WKFrameInfo?
        var at: [String: Any]
        /// Số point của view ứng với 1 CSS px trong khung; khung chính tự tính nên là 1.
        var scale: CGFloat = 1
    }
    private struct Press {
        var path: [Hop], start: CGPoint
        var hop: Hop { path[path.count - 1] }
    }
    private struct Spot {
        var frame: WKFrameInfo?, doc: String
    }

    private var jobs: [Job] = []
    private var isRunning = false
    private var press: Press?
    private var hover: Spot?
    /// Khung nhận phím, là khung vừa nhấp hoặc khung có ô đang nhập.
    private var focus: Spot?
    private var path: [Hop] = []
    private var lastGesture = Date.distantPast { didSet { windowGesture = lastGesture } }
    private var windowGesture = Date.distantPast

    private func enqueue(_ job: Job) {
        guard !isClosed else { return }
        switch (jobs.last, job) {
        case (.pointer(let old), .pointer(let new)) where old.phase == .move && new.phase == .move: jobs[jobs.count - 1] = job
        case (.wheel(let old, _, _), .wheel(let new, let at, let mods)):
            jobs[jobs.count - 1] = .wheel(CGPoint(x: old.x + new.x, y: old.y + new.y), at: at, mods)
        default: jobs.append(job)
        }
        guard !isRunning else { return }
        isRunning = true
        Task { [weak self] in
            while let self, let job = self.next() { await self.run(job) }
        }
    }

    private func next() -> Job? {
        if jobs.isEmpty { isRunning = false }
        return jobs.isEmpty ? nil : jobs.removeFirst()
    }

    private func run(_ job: Job) async {
        switch job {
        case .pointer(let event): await send(event)
        case .wheel(let delta, let point, let mods): await wheel(delta, at: point, mods)
        case .other(let work): await work()
        }
    }

    private func call(_ name: String, _ arguments: [String: Any], in frame: WKFrameInfo?) async -> [String: Any]? {
        try? await webView.callAsyncJavaScript("return dex.\(name)(e)", arguments: ["e": arguments], in: frame, contentWorld: PageScript.world) as? [String: Any]
    }

    private func top(_ point: CGPoint) -> Hop {
        Hop(at: ["px": point.x, "py": point.y, "w": webView.bounds.width, "h": webView.bounds.height])
    }

    /// Gọi từ khung chính, trúng khung nhúng thì đi tiếp vào trong.
    private func descend(_ name: String, at point: CGPoint, _ arguments: (Hop) -> [String: Any]) async -> (answer: [String: Any], path: [Hop])? {
        var path = [top(point)]
        for _ in 0..<8 {
            let hop = path[path.count - 1]
            guard let answer = await call(name, arguments(hop).merging(hop.at) { $1 }, in: hop.frame) else { return nil }
            guard let handle = answer["child"] as? WKJSHandle else { return (answer, path) }
            guard let x = answer["x"] as? Double, let y = answer["y"] as? Double, let scale = answer["scale"] as? Double, scale > 0,
                let frame = await withCheckedContinuation({ done in handle.getWindowProxyFrame { done.resume(returning: $0) } })
            else { return nil }
            path.append(Hop(frame: frame, at: ["x": x, "y": y], scale: hop.scale * scale))
        }
        return nil
    }

    // MARK: Chuột

    func pointer(_ event: PointerEvent) {
        if event.phase == .down || event.phase == .up { lastGesture = Date() }
        enqueue(.pointer(event))
    }
    func scroll(by delta: CGPoint, at point: CGPoint, _ modifiers: KeyModifiers = []) { enqueue(.wheel(delta, at: point, modifiers)) }

    private func send(_ event: PointerEvent) async {
        guard event.phase != .cancel else {
            let frames = [press.map { $0.hop.frame }, hover.map { $0.frame }].compactMap { $0 }
            (press, hover) = (nil, nil)
            for frame in frames { _ = await call("pointer", ["type": "cancel"], in: frame) }
            return setCursor("")
        }
        let type = switch event.phase {
        case .down: "down"
        case .up: "up"
        default: "move"
        }
        let base: [String: Any] = [
            "type": type, "button": event.button == .right ? 2 : 0, "clicks": event.clickCount, "mods": event.modifiers.rawValue,
        ]
        if let press, event.phase != .down {
            var hop = press.hop
            if hop.frame == nil {
                hop = top(event.point)
            } else if let x = hop.at["x"] as? Double, let y = hop.at["y"] as? Double {
                hop.at = ["x": x + (event.point.x - press.start.x) / hop.scale, "y": y + (event.point.y - press.start.y) / hop.scale]
            }
            if event.phase == .up { self.press = nil }
            let answer = await call("pointer", base.merging(hop.at) { $1 }, in: hop.frame)
            if event.phase == .up, let answer { finish(answer, in: hop.frame) }
            return
        }
        guard let (answer, path) = await descend("pointer", at: event.point, { _ in base }), let doc = answer["doc"] as? String else { return }
        let frame = path[path.count - 1].frame
        if let hover, hover.doc != doc { _ = await call("pointer", ["type": "cancel"], in: hover.frame) }
        hover = Spot(frame: frame, doc: doc)
        switch event.phase {
        case .down:
            press = Press(path: path, start: event.point)
            self.path = path
            if let focus, focus.doc != doc {
                // Mỗi khung có focus riêng: tắt dấu nháy ở khung cũ
                _ = await call("show", ["on": false], in: focus.frame)
                _ = await call("show", ["on": true], in: frame)
                setTarget(nil, frame: nil)
            }
            focus = Spot(frame: frame, doc: doc)
        case .up: finish(answer, in: frame)
        default: setCursor(answer["cursor"] as? String ?? "")
        }
    }

    private func finish(_ answer: [String: Any], in frame: WKFrameInfo?) {
        if let kind = answer["kind"] as? String { setTarget(kind, frame: frame) }
        if let menu = answer["menu"] as? [String: Any] {
            let link = (menu["href"] as? String).flatMap(URL.init(string:)).flatMap { ["http", "https"].contains($0.scheme) ? $0 : nil }
            onMenu?(link, menu["text"] as? String ?? "")
        }
        if let select = answer["select"] as? [String: Any] { offer(select, in: frame) }
        if answer["needsTouch"] as? Bool == true { onNeedsTouch?() }
    }

    private func offer(_ select: [String: Any], in frame: WKFrameInfo?) {
        guard let items = select["items"] as? [String], !items.isEmpty, let doc = select["doc"], let id = select["id"] else { return }
        onChoice?(Choice(items: items, selected: select["index"] as? Int ?? -1, disabled: Set(select["disabled"] as? [Int] ?? [])) { [weak self] index in
            self?.enqueue(.other { [weak self] in _ = await self?.call("choose", ["doc": doc, "id": id, "index": index], in: frame) })
        })
    }

    private func setCursor(_ name: String) {
        let style: CursorStyle = name == "pointer" ? .hand : name == "text" ? .text : .arrow
        guard style != cursor else { return }
        cursor = style
        onCursor?()
    }

    private func wheel(_ delta: CGPoint, at point: CGPoint, _ mods: KeyModifiers) async {
        func arguments(_ hop: Hop) -> [String: Any] { ["dx": delta.x / hop.scale, "dy": delta.y / hop.scale, "mods": mods.rawValue] }
        guard let (answer, path) = await descend("wheel", at: point, arguments), answer["moved"] as? Bool != true else { return }
        // Khung trong hết chỗ cuộn thì cuộn khung chứa nó
        for hop in path.dropLast().reversed() {
            let answer = await call("wheel", arguments(hop).merging(hop.at) { $1 }.merging(["own": true]) { $1 }, in: hop.frame)
            if answer?["moved"] as? Bool == true { return }
        }
    }

    // MARK: Tìm, logo

    /// `step`: 0 vừa gõ, 1 chỗ sau, -1 chỗ trước. Chữ rỗng thì bỏ tô.
    func find(_ text: String, step: Int, done: @escaping (Bool) -> Void = { _ in }) {
        enqueue(.other { [weak self] in
            guard let self else { return }
            if let old = self.focus, old.frame != nil { _ = await self.call("show", ["on": false], in: old.frame) }
            let answer = await self.call("find", ["text": text, "step": step], in: nil)
            if let doc = answer?["doc"] as? String { self.focus = Spot(frame: nil, doc: doc) }
            self.setTarget(nil, frame: nil)
            done(answer?["found"] as? Bool == true)
        })
    }

    /// Logo trang khai.
    func icon() async -> String? { await call("icon", [:], in: nil)?["icon"] as? String }

    // MARK: Gõ

    /// `changed`: trang đã đổi ô, chữ vừa gõ không vào được.
    func edit(_ edit: TextEdit, changed: @escaping () -> Void) {
        lastGesture = Date()
        guard let focus else { return changed() }
        enqueue(.other { [weak self] in
            let answer = await self?.call("edit", ["doc": focus.doc, "deleteCount": edit.deleteCount, "insert": edit.insert], in: focus.frame)
            if answer?["ok"] as? Bool != true { changed() }
        })
    }

    func key(_ press: KeyPress) {
        lastGesture = Date()
        if press.key == .escape, isFullscreen { return exitFullscreen() }
        enqueue(.other { [weak self] in
            guard let self, let spot = await self.spot() else { return }
            let answer = await self.call("key", ["doc": spot.doc, "key": press.key.webName, "mods": press.modifiers.rawValue], in: spot.frame)
            if let select = answer?["select"] as? [String: Any] { self.offer(select, in: spot.frame) }
        })
    }

    private func spot() async -> Spot? {
        if focus == nil, let doc = await call("show", ["on": true], in: nil)?["doc"] as? String { focus = Spot(frame: nil, doc: doc) }
        return focus
    }

    /// Cửa sổ không dùng nữa thì bỏ thao tác dở và thôi hiện dấu nháy.
    func setActive(_ active: Bool) {
        if !active { enqueue(.pointer(PointerEvent(phase: .cancel, button: nil, clickCount: 0, modifiers: [], point: .zero))) }
        enqueue(.other { [weak self] in
            guard let self, let spot = await self.spot() else { return }
            let answer = await self.call("show", ["on": active], in: spot.frame)
            if active { self.setTarget(answer?["kind"] as? String, frame: spot.frame) }
        })
    }

    private func setTarget(_ kind: String?, frame: WKFrameInfo?) {
        let kind = kind.flatMap(TextKind.init(rawValue:))
        let host = frame.map(name) ?? webView.url?.host() ?? "Trang"
        let new = kind.map { WebTextTarget(kind: $0, host: host) }
        guard new != nil || target != nil else { return }
        target = new
        onTarget?()
    }

    func received(_ name: String, _ body: [String: Any], from info: WKFrameInfo) {
        let frame = info.isMainFrame ? nil : info
        switch name {
        case "dexFocus":
            guard let doc = body["doc"] as? String, let kind = body["kind"] as? String else { return }
            // Khung khác báo hết focus thì không liên quan; khung quảng cáo cũng không được giành ô đang gõ
            guard focus?.doc == doc || (kind != "none" && (target == nil || frame == nil)) else { return }
            if kind != "none" { focus = Spot(frame: frame, doc: doc) }
            setTarget(kind, frame: frame)
        case "dexFullscreen":
            guard body["on"] as? Bool == true else { return exitFullscreen() }
            guard Date().timeIntervalSince(lastGesture) < 2, !isFullscreen else { return }
            let parents = frame == nil ? [] : Array(path.dropLast())
            fullscreen = [(frame, false)] + parents.map { ($0.frame, true) }
            setFullscreen(true)
        default: break
        }
    }

    // MARK: Toàn màn hình

    private var fullscreen: [(frame: WKFrameInfo?, isParent: Bool)] = []

    private func setFullscreen(_ on: Bool) {
        isFullscreen = on
        onFullscreen?(on)
        let frames = fullscreen
        enqueue(.other { [weak self] in
            for item in frames { _ = await self?.call("fullscreen", item.isParent ? ["on": on, "child": true] : ["on": on], in: item.frame) }
        })
    }

    func exitFullscreen() { if isFullscreen { setFullscreen(false) } }

    /// Trang đã đổi nên không còn gì để gỡ trong trang.
    private func leaveFullscreen() {
        guard isFullscreen else { return }
        isFullscreen = false
        onFullscreen?(false)
    }
}

extension Key {
    /// Tên phím theo chuẩn web.
    var webName: String {
        switch self {
        case .enter: "Enter"
        case .tab: "Tab"
        case .escape: "Escape"
        case .backspace: "Backspace"
        case .delete: "Delete"
        case .left: "ArrowLeft"
        case .right: "ArrowRight"
        case .up: "ArrowUp"
        case .down: "ArrowDown"
        case .home: "Home"
        case .end: "End"
        case .character(let character): String(character)
        }
    }
}
