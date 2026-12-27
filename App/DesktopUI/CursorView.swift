import UIKit

enum CursorStyle: Equatable { case arrow, hand, text, horizontal, vertical, diagonalDown, diagonalUp }

/// Con trỏ tự vẽ: đen viền trắng, nổi trên cả nền sáng lẫn tối.
final class CursorView: UIView {
    private let shape = CAShapeLayer()
    private let image = UIImageView()
    var style = CursorStyle.arrow { didSet { if style != oldValue { redraw() } } }

    init() {
        super.init(frame: .zero)
        isUserInteractionEnabled = false
        layer.shadowOpacity = 0.35
        layer.addSublayer(shape)
        addSubview(image)
        redraw()
    }
    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    func redraw() {
        layer.shadowRadius = 1.5.u
        layer.shadowOffset = CGSize(width: 0, height: 1.u)
        shape.fillColor = UIColor.black.cgColor
        shape.strokeColor = UIColor.white.cgColor
        shape.lineWidth = 1.4.u
        shape.lineJoin = .round
        let path = UIBezierPath()
        switch style {
        case .arrow:
            for (i, p) in [(0, 0), (0, 16.4), (3.9, 12.9), (6.4, 18.7), (9.1, 17.5), (6.6, 11.8), (11.8, 11.6)].enumerated() {
                let point = CGPoint(x: p.0.u, y: p.1.u)
                i == 0 ? path.move(to: point) : path.addLine(to: point)
            }
            path.close()
        case .text:
            path.append(UIBezierPath(roundedRect: CGRect(x: -0.9.u, y: -9.u, width: 1.8.u, height: 18.u), cornerRadius: 0.9.u))
            shape.lineWidth = 0.9.u
        default: break
        }
        shape.path = path.cgPath
        shape.isHidden = path.isEmpty
        let name: String? = switch style {
        case .hand: "hand.point.up.left.fill"
        case .horizontal: "arrow.left.and.right"
        case .vertical: "arrow.up.and.down"
        case .diagonalDown: "arrow.up.left.and.arrow.down.right"
        case .diagonalUp: "arrow.up.right.and.arrow.down.left"
        default: nil
        }
        image.isHidden = name == nil
        guard let name else { return }
        image.image = symbol(name, 17, .semibold)
        image.tintColor = .black
        image.layer.shadowColor = UIColor.white.cgColor
        (image.layer.shadowOpacity, image.layer.shadowRadius, image.layer.shadowOffset) = (1, 1.u, .zero)
        image.sizeToFit()
        image.center = style == .hand ? CGPoint(x: image.bounds.width * 0.38, y: image.bounds.height * 0.42) : .zero
    }
}
