import UIKit

/// Hình nền tự vẽ bằng các nếp lụa, mỗi hình có bản sáng và tối.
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

    /// Tối nhất, đậm, vừa, sáng, rất sáng, phụ, phụ đậm.
    private func colors(dark: Bool) -> [UInt32] {
        switch self {
        case .silk: dark ? [0x0b0907, 0x1d1610, 0x33271a, 0x574228, 0x85683f, 0x3b4352, 0x12161e] : [0x4a3826, 0x7d6040, 0xb08a55, 0xdcc391, 0xf3e8d4, 0xb9b4b4, 0x58627a]
        case .lake: dark ? [0x040b14, 0x08192b, 0x0f3350, 0x1a5a7a, 0x4a9ab5, 0x14506b, 0x061220] : [0x16406b, 0x2a6aa3, 0x4f9ccb, 0xa3d6ee, 0xeaf7fc, 0x8fc9d3, 0x1f5a86]
        case .dusk: dark ? [0x0b0714, 0x1d1030, 0x3f2050, 0x71375f, 0xb3647a, 0x2f2560, 0x100a1f] : [0x43316f, 0x74538f, 0xc07a9c, 0xf0b5b0, 0xffe9dc, 0xb9a5dc, 0x4a3c84]
        case .moss: dark ? [0x060d0a, 0x0f2119, 0x1f3d2c, 0x3c6440, 0x7a9a5c, 0x1f4a44, 0x0a1713] : [0x24473c, 0x44735c, 0x7fa578, 0xc3d8a4, 0xf2f6e2, 0xa9c7b8, 0x2f5f55]
        }
    }

    func image(size: CGSize, dark: Bool) -> UIImage {
        let color = colors(dark: dark).map { UIColor(hex: $0) }
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        return UIGraphicsImageRenderer(size: size, format: format).image { context in
            let c = context.cgContext, w = size.width, h = size.height
            /// Điểm đầu, cuối theo tỉ lệ khung hình.
            func gradient(_ stops: [(CGFloat, UIColor)], _ x0: CGFloat, _ y0: CGFloat, _ x1: CGFloat, _ y1: CGFloat) {
                let colors = stops.map { $0.1.cgColor } as CFArray
                guard let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: stops.map { $0.0 }) else { return }
                c.drawLinearGradient(
                    g, start: CGPoint(x: x0 * w, y: y0 * h), end: CGPoint(x: x1 * w, y: y1 * h), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
            }
            gradient([(0, color[1]), (0.45, color[6]), (1, color[5])], 1, 0, 0.8, 1)
            // Mép mỗi nếp là một đường cong: chỗ bắt đầu ở trên, hai điểm uốn, chỗ kết thúc ở dưới, bề rộng dải sáng
            let folds: [(CGFloat, CGFloat, CGFloat, CGFloat, CGFloat)] = [
                (1.10, 1.26, 0.90, 0.68, 0.30), (0.71, 0.82, 0.62, 0.17, 0.30), (0.55, 0.60, 0.40, 0.05, 0.22), (0.345, 0.43, 0.21, 0, 0.20),
                (0.13, 0.16, 0.05, -0.03, 0.16),
            ]
            for (i, (top, bend1, bend2, bottom, width)) in folds.enumerated() {
                let edge = UIBezierPath()
                edge.move(to: CGPoint(x: top * w, y: -0.05 * h))
                edge.addCurve(
                    to: CGPoint(x: bottom * w, y: 1.05 * h), controlPoint1: CGPoint(x: bend1 * w, y: 0.34 * h), controlPoint2: CGPoint(x: bend2 * w, y: 0.62 * h))
                let area = UIBezierPath(cgPath: edge.cgPath)
                area.addLine(to: CGPoint(x: -w, y: 1.05 * h))
                area.addLine(to: CGPoint(x: -w, y: -0.05 * h))
                area.close()
                c.saveGState()
                c.setShadow(offset: CGSize(width: w * 0.012, height: 0), blur: w * 0.06, color: UIColor(white: 0, alpha: dark ? 0.8 : 0.55).cgColor)
                color[0].setFill()
                area.fill()
                c.restoreGState()
                c.saveGState()
                area.addClip()
                let middle = 0.125 * top + 0.375 * bend1 + 0.375 * bend2 + 0.125 * bottom
                gradient(
                    i == 0 ? [(0, color[5]), (0.4, color[6]), (0.75, color[1]), (1, color[0])]
                        : [(0, color[4]), (0.22, color[3]), (0.55, color[2]), (0.85, color[1]), (1, color[0])],
                    middle + 0.02, 0.56, middle - width, 0.56 - width * 0.75)
                // Mép bắt sáng: nhiều nét chồng nhau, càng hẹp càng rõ
                for step in 0...40 {
                    let part = CGFloat(step) / 40, isEdge = step == 40
                    edge.lineWidth = w * (isEdge ? 0.0045 : 0.1 * pow(1 - part, 1.5) + 0.004)
                    UIColor(hex: 0xfffaf0, alpha: (isEdge ? 0.7 : 0.0075) * (dark ? 0.4 : 1)).setStroke()
                    edge.stroke()
                }
                c.restoreGState()
            }
            // Phía trên sẫm lại để chữ trắng của thanh menu luôn đọc được
            gradient([(0, color[0].withAlphaComponent(0.8)), (0.12, color[0].withAlphaComponent(0.72)), (1, color[0].withAlphaComponent(0))], 0, 0, 0, 0.3)
        }
    }
}
