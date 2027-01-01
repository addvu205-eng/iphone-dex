import UIKit

/// Ô tìm chữ trong trang, nằm đè góc trên bên phải trang.
final class FindBar: UIView {
    let field = DesktopTextView(singleLine: true)
    let backward = DexButton("chevron.up", name: "Kết quả trước", size: 13)
    let forward = DexButton("chevron.down", name: "Kết quả sau", size: 13)
    let close = DexButton("xmark", name: "Đóng ô tìm", size: 12)
    var isMissing = false { didSet { setNeedsLayout() } }
    private let icon = UIImageView(), hint = UILabel()

    init() {
        super.init(frame: .zero)
        isHidden = true
        backgroundColor = .deskWindow
        layer.shadowOpacity = 0.18
        field.accessibilityLabel = "Tìm trong trang"
        icon.contentMode = .center
        icon.tintColor = .deskSecondary
        hint.textColor = .deskSecondary
        [icon, hint, field, backward, forward, close].forEach(addSubview)
    }
    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    override func layoutSubviews() {
        super.layoutSubviews()
        round(12.u)
        layer.borderWidth = 0.5
        layer.borderColor = UIColor.deskLine.resolvedColor(with: traitCollection).cgColor
        layer.shadowRadius = 10.u
        layer.shadowOffset = CGSize(width: 0, height: 3.u)
        let width = bounds.width, font = UIFont.systemFont(ofSize: 14.u), middle = bounds.midY
        icon.image = symbol("magnifyingglass", 14)
        icon.frame = CGRect(x: 10.u, y: 0, width: 22.u, height: bounds.height)
        for (i, button) in [close, forward, backward].enumerated() {
            button.frame = CGRect(x: width - 38.u - CGFloat(i) * 32.u, y: middle - 15.u, width: 30.u, height: 30.u)
        }
        let isEmpty = field.text?.isEmpty != false, left = 38.u, right = backward.frame.minX - 8.u, hintWidth = 82.u
        field.font = font
        field.frame = CGRect(x: left, y: middle - font.lineHeight / 2, width: max(0, right - left - (isMissing ? hintWidth : 0)), height: font.lineHeight)
        // Ô trống thì nhắc việc, tìm không ra thì báo ngay cạnh chữ
        hint.text = isMissing ? "Không thấy" : "Tìm trong trang"
        hint.isHidden = !isMissing && !isEmpty
        hint.font = font
        hint.textAlignment = isMissing ? .right : .natural
        hint.frame = CGRect(x: isMissing ? right - hintWidth : left, y: 0, width: isMissing ? hintWidth : max(0, right - left), height: bounds.height)
    }
}
