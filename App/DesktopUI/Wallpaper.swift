import UIKit

/// Hình nền tự vẽ bằng các dải lụa, mỗi hình có bản sáng và tối.
enum Wallpaper: String, CaseIterable {
    case silk, lake, dusk, moss

    static func named(_ id: String) -> Wallpaper { Wallpaper(rawValue: id) ?? .silk }

    var name: String {
        switch self {
        case .silk: "Lụa vàng"
        case .lake: "Hồ xanh"
        case .dusk: "Chiều tím"
        case .moss: "Rêu"
        }
    }

    /// Từ nền sau tới dải trước.
    private func colors(dark: Bool) -> [UInt32] {
        switch self {
        case .silk: dark ? [0x17130f, 0x3b2f22, 0x5a4631, 0x2b3440, 0x4a3a2a, 0x1c1814] : [0xe9ddcb, 0xc7a877, 0xefe3d2, 0x8f8da0, 0xd9c19b, 0x6d5a48]
        case .lake: dark ? [0x07121f, 0x0d2c47, 0x14506b, 0x0b2238, 0x1b6378, 0x081826] : [0xcfe8f5, 0x79b8e0, 0xe6f4fa, 0x3f83bd, 0xa5d8e6, 0x2a5f97]
        case .dusk: dark ? [0x140d20, 0x3a1f4f, 0x6a2f5e, 0x231a45, 0x80405a, 0x150f26] : [0xf6d9d5, 0xe59ab0, 0xfbe6dc, 0x9a7fc7, 0xf2b89f, 0x6656a5]
        case .moss: dark ? [0x0b1410, 0x1c3a2b, 0x33573b, 0x142a26, 0x4a6b45, 0x0d1a15] : [0xe3ecd9, 0xa5c39a, 0xf0f4e4, 0x5f9285, 0xc9d79f, 0x3c6a5b]
        }
    }

    func image(size: CGSize, dark: Bool) -> UIImage {
        let palette = colors(dark: dark).map { UIColor(hex: $0) }
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        return UIGraphicsImageRenderer(size: size, format: format).image { context in
            let c = context.cgContext, w = size.width, h = size.height
            func gradient(_ a: UIColor, _ b: UIColor, from: CGPoint, to: CGPoint) {
                guard let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [a.cgColor, b.cgColor] as CFArray, locations: nil) else { return }
                c.drawLinearGradient(g, start: from, end: to, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
            }
            gradient(palette[0], palette[1], from: .zero, to: CGPoint(x: w, y: h))
            // Mỗi dải là một nếp lụa: vùng cong, chuyển màu ngang, viền sáng mảnh ở mép
            let folds: [(CGFloat, CGFloat, CGFloat, CGFloat, Int, Int)] = [
                (0.78, 1.25, 0.62, 0.95, 3, 2), (0.55, 0.92, 0.98, 0.42, 2, 4), (0.32, 0.72, 0.52, 0.16, 4, 5),
                (0.12, 0.40, 0.36, -0.06, 1, 2), (-0.10, 0.22, 0.10, -0.25, 5, 1),
            ]
            for (top, bend1, bend2, bottom, from, to) in folds {
                let path = UIBezierPath()
                path.move(to: CGPoint(x: top * w, y: 0))
                path.addCurve(to: CGPoint(x: bottom * w, y: h), controlPoint1: CGPoint(x: bend1 * w, y: h * 0.32), controlPoint2: CGPoint(x: bend2 * w, y: h * 0.66))
                let edge = path.cgPath
                path.addLine(to: CGPoint(x: -w * 0.4, y: h))
                path.addLine(to: CGPoint(x: -w * 0.4, y: 0))
                path.close()
                c.saveGState()
                c.setShadow(offset: CGSize(width: w * 0.008, height: 0), blur: w * 0.035, color: UIColor(white: 0, alpha: dark ? 0.6 : 0.3).cgColor)
                c.addPath(path.cgPath)
                c.setFillColor(palette[to].cgColor)
                c.fillPath()
                c.restoreGState()
                c.saveGState()
                c.addPath(path.cgPath)
                c.clip()
                gradient(palette[to], palette[from], from: CGPoint(x: (top - 0.42) * w, y: h * 0.7), to: CGPoint(x: (bend1 - 0.08) * w, y: h * 0.3))
                c.addPath(edge)
                c.setLineWidth(w * 0.0035)
                c.setStrokeColor(UIColor(white: 1, alpha: dark ? 0.16 : 0.55).cgColor)
                c.strokePath()
                c.restoreGState()
            }
        }
    }
}
