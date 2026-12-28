import AVFoundation
import DesktopCore
import PDFKit
import UIKit

/// Xem PDF, ảnh, video và nhạc. HTML và SVG chạy được script nên không mở.
final class ViewerView: UIView, WindowContent {
    var onChange: (() -> Void)?
    var onKeyboardTarget: ((KeyboardTarget?) -> Void)?
    private var file: URL?
    private let heading = UILabel(), line = UIView(), bottomLine = UIView(), stage = UIView(), message = MessageView()
    private let smaller = DexButton("minus.magnifyingglass", name: "Thu nhỏ hình", size: 16)
    private let larger = DexButton("plus.magnifyingglass", name: "Phóng to hình", size: 16)
    private lazy var tools = PillView([smaller, larger])
    private let play = DexButton("play.fill", name: "Phát hoặc dừng", size: 17)
    private let slider = DexSlider(name: "Vị trí phát", range: 0...1, value: 0)
    private let time = UILabel()
    private var pdf: PDFView?
    private var picture: (scroll: UIScrollView, image: UIImageView)?
    private var player: AVPlayer?
    private var video: AVPlayerLayer?
    private var observer: Any?
    private var zoom = 1.0
    /// Người dùng chưa tự phóng thì PDF theo cỡ cửa sổ.
    private var fitsPDF = true

    init(path: String?) {
        super.init(frame: .zero)
        heading.textColor = .deskText
        heading.textAlignment = .center
        heading.lineBreakMode = .byTruncatingMiddle
        time.textColor = .deskSecondary
        time.textAlignment = .right
        line.backgroundColor = .deskLine
        bottomLine.backgroundColor = .deskLine
        stage.clipsToBounds = true
        stage.backgroundColor = .deskSidebar
        [stage, message, heading, tools, play, slider, time, line, bottomLine].forEach(addSubview)
        smaller.action = { [weak self] in self?.scale(by: 0.8) }
        larger.action = { [weak self] in self?.scale(by: 1.25) }
        play.action = { [weak self] in self?.togglePlay() }
        NotificationCenter.default.addObserver(self, selector: #selector(moved), name: .documentMoved, object: nil)
        show(Documents.resolve(path))
    }
    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    var title: String { file?.lastPathComponent ?? "Xem file" }
    var contentRef: String? { file.flatMap(Documents.relative) }
    var isShowing: Bool { message.isHidden }

    private func show(_ url: URL?) {
        file = url
        var isOpen = false
        switch url.map({ FileName.kind(of: $0.lastPathComponent) }) {
        case .pdf:
            if let url, let document = PDFDocument(url: url) {
                let view = PDFView()
                view.document = document
                view.backgroundColor = .clear
                stage.addSubview(view)
                pdf = view
                isOpen = true
            }
        case .image:
            if let url, let image = Self.image(at: url) {
                let view = UIImageView(image: image), scroll = UIScrollView()
                view.contentMode = .scaleAspectFit
                scroll.contentInsetAdjustmentBehavior = .never
                scroll.addSubview(view)
                stage.addSubview(scroll)
                picture = (scroll, view)
                isOpen = true
            }
        case .video:
            if let url {
                let player = AVPlayer(url: url), layer = AVPlayerLayer(player: player)
                stage.layer.addSublayer(layer)
                (self.player, video) = (player, layer)
                stage.backgroundColor = .black
                observer = player.addPeriodicTimeObserver(forInterval: CMTime(value: 1, timescale: 4), queue: .main) { [weak self] _ in
                    MainActor.assumeIsolated { self?.tick() }
                }
                slider.onChange = { [weak self] part in
                    guard let player = self?.player, let length = player.currentItem?.duration.seconds, length.isFinite else { return }
                    player.seek(to: CMTime(seconds: part * length, preferredTimescale: 600))
                }
                isOpen = true
            }
        default: break
        }
        message.isHidden = isOpen
        if !isOpen { message.show("doc.questionmark", "Không mở được file", "File không còn nữa, bị hỏng, hoặc app chưa hỗ trợ loại này.", nil) }
        tools.isHidden = pdf == nil && picture == nil
        for view in [play, slider, time] { view.isHidden = player == nil }
        setNeedsLayout()
    }

    /// Ảnh lớn thì thu về 4096 điểm: ảnh gốc 48 megapixel chiếm gần 200 MB bộ nhớ.
    private static func image(at url: URL) -> UIImage? {
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true, kCGImageSourceThumbnailMaxPixelSize: 4096,
        ]
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary).map { UIImage(cgImage: $0) }
    }

    @objc private func moved(_ note: Notification) {
        guard let old = note.object as? URL, let file, let path = Documents.relative(file), let gone = Documents.relative(old),
            path == gone || path.hasPrefix(gone + "/")
        else { return }
        if let to = note.userInfo?["to"] as? URL {
            self.file = path == gone ? to : to.appending(path: String(path.dropFirst(gone.count + 1)))
            onChange?()
            setNeedsLayout()
        } else {
            Session.desktop.close(self)
        }
    }

    private func scale(by factor: Double) {
        if let pdf {
            fitsPDF = false
            pdf.scaleFactor = max(0.1, min(8, pdf.scaleFactor * factor))
        } else {
            zoom = max(1, min(8, zoom * factor))
            setNeedsLayout()
        }
    }

    private func togglePlay() {
        guard let player else { return }
        if player.timeControlStatus == .paused {
            if let item = player.currentItem, item.duration.isNumeric, player.currentTime() >= item.duration { player.seek(to: .zero) }
            // Mặc định app im khi iPhone gạt sang chế độ im lặng
            try? AVAudioSession.sharedInstance().setCategory(.playback)
            player.play()
        } else {
            player.pause()
        }
        tick()
    }

    private func tick() {
        guard let player else { return }
        play.symbolName = player.timeControlStatus == .paused ? "play.fill" : "pause.fill"
        let now = player.currentTime().seconds, length = player.currentItem?.duration.seconds ?? 0
        guard length.isFinite, length > 0 else { return }
        if !slider.isHighlighted { slider.value = now / length }
        func text(_ seconds: Double) -> String { String(format: "%d:%02d", Int(seconds) / 60, Int(seconds) % 60) }
        time.text = "\(text(now)) / \(text(length))"
    }

    func perform(_ shortcut: KeyPress) -> Bool {
        switch shortcut.key {
        case .character("="), .character("+"): scale(by: 1.25)
        case .character("-"): scale(by: 0.8)
        default: return false
        }
        return true
    }

    func setActive(_ active: Bool) {
        guard active else { return }
        onKeyboardTarget?(.keys { [weak self] press in
            guard let self else { return }
            let step = 60.u
            switch press.key {
            case .character(" "): player == nil ? scroll(by: CGPoint(x: 0, y: stage.bounds.height * 0.85), at: stage.center) : togglePlay()
            case .down: scroll(by: CGPoint(x: 0, y: step), at: stage.center)
            case .up: scroll(by: CGPoint(x: 0, y: -step), at: stage.center)
            case .right: scroll(by: CGPoint(x: step, y: 0), at: stage.center)
            case .left: scroll(by: CGPoint(x: -step, y: 0), at: stage.center)
            default: break
            }
        })
    }

    func close() {
        NotificationCenter.default.removeObserver(self)
        player?.pause()
        if let observer { player?.removeTimeObserver(observer) }
        observer = nil
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        heading.text = title
        heading.font = .systemFont(ofSize: 15.u, weight: .semibold)
        heading.frame = CGRect(x: 110.u, y: 0, width: max(0, bounds.width - 220.u), height: barHeight)
        tools.frame = CGRect(x: bounds.width - tools.fittingWidth - 10.u, y: 8.u, width: tools.fittingWidth, height: 36.u)
        line.frame = CGRect(x: 0, y: barHeight - 1, width: bounds.width, height: 1)
        let bottom = player == nil ? 0 : 52.u
        let page = CGRect(x: 0, y: barHeight, width: bounds.width, height: max(0, bounds.height - barHeight - bottom))
        message.frame = page
        stage.frame = page
        if let pdf {
            pdf.frame = stage.bounds
            if fitsPDF, stage.bounds.width > 0, stage.bounds.height > 0, let first = pdf.document?.page(at: 0) {
                pdf.layoutIfNeeded()
                let rect = first.bounds(for: pdf.displayBox)
                let size = first.rotation % 180 == 0 ? rect.size : CGSize(width: rect.height, height: rect.width)
                if size.width > 0, size.height > 0 {
                    let fit = pdf.scaleFactorForSizeToFit > 0 ? pdf.scaleFactorForSizeToFit : max(0.1, (stage.bounds.width - 32.u) / size.width)
                    // Vừa bề ngang, nhưng trang dọc không phình quá 900; trang ngang thì vừa chiều cao cửa sổ
                    pdf.scaleFactor = max(0.1, min(8, min(fit, max(900.u / size.width, (stage.bounds.height - 24.u) / size.height))))
                }
            }
        }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        video?.frame = stage.bounds
        CATransaction.commit()
        if let picture {
            picture.scroll.frame = stage.bounds
            let pad = min(20.u, min(stage.bounds.width, stage.bounds.height) * 0.05)
            let availW = max(0, stage.bounds.width - pad * 2), availH = max(0, stage.bounds.height - pad * 2)
            let raw = picture.image.image?.size ?? CGSize(width: availW, height: availH)
            let fit = raw.width > 0 && raw.height > 0 ? min(availW / raw.width, availH / raw.height) : 1
            let size = CGSize(width: raw.width * fit * CGFloat(zoom), height: raw.height * fit * CGFloat(zoom))
            let origin = CGPoint(x: max(pad, (stage.bounds.width - size.width) / 2), y: max(pad, (stage.bounds.height - size.height) / 2))
            picture.image.frame = CGRect(origin: origin, size: size)
            picture.scroll.contentSize = CGSize(width: max(stage.bounds.width, size.width + pad * 2), height: max(stage.bounds.height, size.height + pad * 2))
        }
        bottomLine.isHidden = player == nil
        bottomLine.frame = CGRect(x: 0, y: page.maxY, width: bounds.width, height: 1)
        time.font = .monospacedDigitSystemFont(ofSize: 12.u, weight: .regular)
        // Thanh phát video căn giữa, tối đa 680 để thanh trượt không kéo dài hết màn siêu rộng
        let barW = min(680.u, max(0, bounds.width - 24.u)), barX = (bounds.width - barW) / 2, barY = bounds.height - 44.u
        let timeW = min(98.u, max(0, barW - 80.u))
        play.frame = CGRect(x: barX, y: barY, width: 36.u, height: 36.u)
        time.frame = CGRect(x: barX + barW - timeW, y: barY, width: timeW, height: 36.u)
        slider.frame = CGRect(x: play.frame.maxX + 12.u, y: barY, width: max(0, time.frame.minX - play.frame.maxX - 24.u), height: 36.u)
    }
}
