import DesktopCore
import PDFKit
import Testing
import UIKit
@testable import IphoneDex

@MainActor private func findAll<T: UIView>(_ type: T.Type, in view: UIView, where match: (T) -> Bool = { _ in true }) -> [T] {
    var result: [T] = []
    if let view = view as? T, match(view) { result.append(view) }
    for item in view.subviews { result += findAll(type, in: item, where: match) }
    return result
}

extension AppTests {
    /// Cài đặt phủ hết màn hình (12 đến 34 inch và siêu rộng, bốn mức cỡ, sáng/tối) và cỡ nhỏ:
    /// cột nội dung tối đa 640, căn giữa, thanh trượt không kéo dài hết màn, không điều khiển nào tràn.
    @Test func caiDatKhongTranMoiManHinhVaCo() throws {
        let cases: [(CGSize, Double, ColorScheme)] = [
            (CGSize(width: 1920, height: 1200), 1.2, .light),
            (CGSize(width: 1920, height: 1080), 1.0, .dark),
            (CGSize(width: 2560, height: 1440), 0.85, .light),
            (CGSize(width: 3440, height: 1440), 0.7, .dark),
        ]
        for (size, scale, scheme) in cases {
            let ban = try Ban(size: size)
            defer { ban.dong() }
            ban.desktop.updatePreferences {
                $0.scale = scale
                $0.colorScheme = scheme
            }
            let settings = try #require(ban.desktop.open(.settings) as? SettingsView)
            let scroll = try #require(find(UIScrollView.self, in: settings))
            for tab in ["Giao diện", "Dock", "Con trỏ và chuột", "Dữ liệu web", "Màn hình và app"] {
                ban.window.layoutIfNeeded()
                let button = try #require(find(DexControl.self, in: settings) { $0.accessibilityLabel == tab })
                ban.nhap(button)
                ban.window.layoutIfNeeded()
                let controls = findAll(DexControl.self, in: scroll) { !$0.isHidden }
                #expect(!scroll.subviews.isEmpty, "\(tab) \(size)")
                // Bỏ qua lớp riêng của iOS trong vùng cuộn (thanh cuộn, hiệu ứng mép): iPhone SE có mà máy khác thì không
                for subview in scroll.subviews where !subview.isHidden && subview.bounds.width > 10.u && !NSStringFromClass(type(of: subview)).hasPrefix("_UI") {
                    #expect(subview.frame.minX >= -0.5 && subview.frame.maxX <= scroll.bounds.width + 0.5, "\(tab) tràn \(size): \(type(of: subview)) \(subview.frame)")
                    #expect(subview.bounds.width <= 640.u + 1, "\(tab) rộng quá 640 ở \(size)")
                }
                for control in controls {
                    let frame = control.convert(control.bounds, to: scroll)
                    #expect(frame.minX >= -0.5 && frame.maxX <= scroll.bounds.width + 0.5, "\(tab) \(control.accessibilityLabel ?? "") tràn \(size)")
                }
                for slider in findAll(DexSlider.self, in: scroll) {
                    #expect(slider.bounds.width <= 220.u + 1, "Thanh trượt kéo dài quá ở \(tab) \(size)")
                }
                if tab == "Giao diện" {
                    let pictures = try #require(find(DexControl.self, in: scroll) { $0.accessibilityLabel?.hasPrefix("Hình nền") == true }?.superview)
                    #expect(pictures.bounds.width <= 640.u + 1 && abs(pictures.frame.midX - scroll.bounds.width / 2) < 1)
                }
            }
            // Thu về cửa sổ thường vẫn không tràn
            let id = try #require(ban.desktop.state.activeWindowID)
            ban.desktop.toggle(id, .maximized)
            ban.window.layoutIfNeeded()
            for control in findAll(DexControl.self, in: scroll) { !$0.isHidden } {
                let frame = control.convert(control.bounds, to: scroll)
                #expect(frame.minX >= -0.5 && frame.maxX <= scroll.bounds.width + 0.5)
            }
        }
        // Cửa sổ hẹp tối thiểu 320×240: không nút hay thanh trượt nào tràn khỏi vùng cuộn
        let ban = try Ban()
        defer { ban.dong() }
        let narrow = SettingsView()
        narrow.frame = CGRect(x: 0, y: 0, width: 320.u, height: 240.u)
        ban.desktop.view.addSubview(narrow)
        defer { narrow.removeFromSuperview() }
        narrow.layoutIfNeeded()
        let scroll = try #require(find(UIScrollView.self, in: narrow))
        for tab in ["Giao diện", "Dock", "Dữ liệu web"] {
            let button = try #require(find(DexControl.self, in: narrow) { $0.accessibilityLabel == tab })
            button.sendActions(for: .touchUpInside)
            narrow.layoutIfNeeded()
            for control in findAll(DexControl.self, in: scroll) { !$0.isHidden } {
                let frame = control.convert(control.bounds, to: scroll)
                #expect(frame.minX >= -0.5 && frame.maxX <= scroll.bounds.width + 0.5, "Cửa sổ nhỏ \(tab)")
            }
        }
    }

    /// Ghi chú giữ dòng chữ tối đa 760 và nằm giữa trên màn rộng; cỡ nhỏ vẫn đủ chỗ viết và không tràn.
    @Test func ghiChuGiuDongChuDeDoc() throws {
        Documents.prepare()
        let note = Documents.notes.appending(path: "NoiDung-\(UUID().uuidString.prefix(6)).txt")
        try Data("Ghi chú kiểm bố cục\n\nMột đoạn văn dài để kiểm tra dòng chữ trên màn rộng không kéo dài quá tầm mắt.".utf8).write(to: note)
        defer { try? FileManager.default.removeItem(at: note) }
        for (size, scale) in [(CGSize(width: 1920, height: 1080), 1.0), (CGSize(width: 3440, height: 1440), 0.7)] {
            let ban = try Ban(size: size)
            defer { ban.dong() }
            ban.desktop.updatePreferences { $0.scale = scale }
            ban.desktop.openFile(note)
            ban.window.layoutIfNeeded()
            let notes = try #require(find(NotesView.self, in: ban.desktop.view))
            let editor = try #require(find(DesktopTextView.self, in: notes))
            let lineWidth = editor.bounds.width - editor.textContainerInset.left - editor.textContainerInset.right
            #expect(lineWidth <= 760.u + 1 && lineWidth >= 400.u)
            #expect(abs(editor.textContainerInset.left - editor.textContainerInset.right) < 1)
            #expect(editor.frame.minX >= 0 && editor.frame.maxX <= notes.bounds.width + 0.5)
            // Cỡ thường nhỏ hơn vẫn đọc được và không tràn
            let id = try #require(ban.desktop.state.activeWindowID)
            ban.desktop.toggle(id, .maximized)
            ban.window.layoutIfNeeded()
            let normalWidth = editor.bounds.width - editor.textContainerInset.left - editor.textContainerInset.right
            #expect(normalWidth > 160.u && normalWidth <= 760.u + 1)
            #expect(editor.frame.maxX <= notes.bounds.width + 0.5)
        }
    }

    /// File xếp lưới đối xứng, giới hạn bề rộng tối đa 1280 trên màn siêu rộng, không chồng và không tràn ngang.
    @Test func fileXepLuoiHopLyKhongTran() throws {
        Documents.prepare()
        let folder = Documents.downloads.appending(path: "Luoi-\(UUID().uuidString.prefix(6))", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        for i in 1...10 { try Data("x".utf8).write(to: folder.appending(path: "Tep \(i).txt")) }
        let rel = try #require(Documents.relative(folder))
        for (size, scale) in [(CGSize(width: 1920, height: 1200), 1.2), (CGSize(width: 1920, height: 1080), 1.0), (CGSize(width: 3440, height: 1440), 0.7)] {
            let ban = try Ban(size: size)
            defer { ban.dong() }
            ban.desktop.updatePreferences { $0.scale = scale }
            let files = try #require(ban.desktop.open(.files, rel) as? FilesView)
            ban.window.layoutIfNeeded()
            let grid = try #require(find(UIScrollView.self, in: files))
            let items = grid.subviews.compactMap { $0 as? DexControl }
            #expect(items.count == 10)
            #expect(grid.contentSize.width <= grid.bounds.width + 0.5)
            for (i, item) in items.enumerated() {
                #expect(item.frame.minX >= -0.5 && item.frame.maxX <= grid.bounds.width + 0.5)
                for other in items[(i + 1)...] { #expect(!item.frame.intersects(other.frame)) }
            }
            let minX = try #require(items.map(\.frame.minX).min()), maxX = try #require(items.map(\.frame.maxX).max())
            #expect(maxX - minX <= 1280.u + 1)
            #expect(abs(minX - (grid.bounds.width - maxX)) < 1.5)
            // Cỡ thường vẫn không tràn ngang
            let id = try #require(ban.desktop.state.activeWindowID)
            ban.desktop.toggle(id, .maximized)
            ban.window.layoutIfNeeded()
            #expect(grid.contentSize.width <= grid.bounds.width + 0.5)
            for item in items { #expect(item.frame.minX >= -0.5 && item.frame.maxX <= grid.bounds.width + 0.5) }
        }
    }

    /// Xem file căn giữa PDF dọc/ngang, ảnh và thanh điều khiển video trên màn rộng lẫn cửa sổ nhỏ.
    @Test func xemFileCanGiuaPdfAnhVideo() throws {
        Documents.prepare()
        let tag = UUID().uuidString.prefix(6)
        let portraitPDF = Documents.downloads.appending(path: "Doc-\(tag).pdf")
        let landscapePDF = Documents.downloads.appending(path: "Ngang-\(tag).pdf")
        let photo = Documents.downloads.appending(path: "Anh-\(tag).png")
        let clip = Documents.downloads.appending(path: "Phim-\(tag).mp4")
        defer { for url in [portraitPDF, landscapePDF, photo, clip] { try? FileManager.default.removeItem(at: url) } }

        try UIGraphicsPDFRenderer(bounds: CGRect(x: 0, y: 0, width: 420, height: 594)).pdfData { context in
            context.beginPage()
            ("Trang dọc" as NSString).draw(at: CGPoint(x: 32, y: 32), withAttributes: [.font: UIFont.boldSystemFont(ofSize: 22)])
        }.write(to: portraitPDF)
        try UIGraphicsPDFRenderer(bounds: CGRect(x: 0, y: 0, width: 842, height: 595)).pdfData { context in
            context.beginPage()
            ("Trang ngang" as NSString).draw(at: CGPoint(x: 32, y: 32), withAttributes: [.font: UIFont.boldSystemFont(ofSize: 22)])
        }.write(to: landscapePDF)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let png = UIGraphicsImageRenderer(size: CGSize(width: 600, height: 900), format: format).image { context in
            UIColor.systemTeal.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 600, height: 900))
        }.pngData()
        try #require(png).write(to: photo)
        try Data().write(to: clip)

        for (size, scale) in [(CGSize(width: 1920, height: 1080), 1.0), (CGSize(width: 3440, height: 1440), 0.7)] {
            let ban = try Ban(size: size)
            defer { ban.dong() }
            ban.desktop.updatePreferences { $0.scale = scale }

            ban.desktop.openFile(portraitPDF)
            ban.window.layoutIfNeeded()
            let pdf1 = try #require(find(PDFView.self, in: ban.desktop.view))
            #expect(pdf1.scaleFactor >= 0.1 && pdf1.scaleFactor * 420 <= 900.u + 2)
            for item in ban.desktop.state.windows { ban.desktop.close(item.id) }

            ban.desktop.openFile(landscapePDF)
            ban.window.layoutIfNeeded()
            let pdf2 = try #require(find(PDFView.self, in: ban.desktop.view))
            #expect(pdf2.scaleFactor * 842 <= pdf2.bounds.width + 2 && pdf2.scaleFactor * 595 <= pdf2.bounds.height + 2)
            for item in ban.desktop.state.windows { ban.desktop.close(item.id) }

            ban.desktop.openFile(photo)
            ban.window.layoutIfNeeded()
            let viewer = try #require(find(ViewerView.self, in: ban.desktop.view))
            let scroll = try #require(find(UIScrollView.self, in: viewer))
            let imageView = try #require(scroll.subviews.compactMap { $0 as? UIImageView }.first { $0.image != nil && $0.contentMode == .scaleAspectFit })
            #expect(imageView.frame.minX >= -0.5 && imageView.frame.maxX <= scroll.bounds.width + 0.5)
            #expect(imageView.frame.minY >= -0.5 && imageView.frame.maxY <= scroll.bounds.height + 0.5)
            #expect(abs(imageView.frame.midX - scroll.bounds.midX) < 1 && abs(imageView.frame.midY - scroll.bounds.midY) < 1)
            #expect(abs(imageView.frame.width / imageView.frame.height - 600.0 / 900.0) < 0.02)
            // Cỡ thường vẫn căn giữa và không tràn
            let id = try #require(ban.desktop.state.activeWindowID)
            ban.desktop.toggle(id, .maximized)
            ban.window.layoutIfNeeded()
            #expect(imageView.frame.maxX <= scroll.bounds.width + 0.5 && abs(imageView.frame.midX - scroll.bounds.midX) < 1)
            for item in ban.desktop.state.windows { ban.desktop.close(item.id) }

            ban.desktop.openFile(clip)
            ban.window.layoutIfNeeded()
            let videoViewer = try #require(find(ViewerView.self, in: ban.desktop.view))
            let play = try #require(find(DexControl.self, in: videoViewer) { $0.accessibilityLabel == "Phát hoặc dừng" && !$0.isHidden })
            let slider = try #require(find(DexSlider.self, in: videoViewer) { !$0.isHidden })
            #expect(play.frame.minX > 100.u && slider.bounds.width <= 680.u + 1)
            #expect(slider.frame.minX >= play.frame.maxX && slider.frame.maxX <= videoViewer.bounds.width)
        }
    }

    /// Ảnh chụp từng app lúc vừa mở hết màn hình (16:9 sáng và siêu rộng tối) để người xem kiểm mắt.
    @Test func chupNoiDungBonAppLucVuaMo() throws {
        Documents.prepare()
        let tag = UUID().uuidString.prefix(6)
        let note = Documents.notes.appending(path: "Ghi chú mẫu \(tag).txt")
        let pdf = Documents.downloads.appending(path: "Tài liệu \(tag).pdf")
        let photo = Documents.downloads.appending(path: "Ảnh mẫu \(tag).png")
        try Data("Kế hoạch tuần này\n\nKiểm tra bố cục từng app khi mở hết màn hình trên màn thường và màn siêu rộng.\nMỗi dòng chữ giữ độ dài vừa tầm mắt.".utf8).write(to: note)
        try UIGraphicsPDFRenderer(bounds: CGRect(x: 0, y: 0, width: 420, height: 594)).pdfData { context in
            context.beginPage()
            ("Tài liệu mẫu" as NSString).draw(at: CGPoint(x: 36, y: 40), withAttributes: [.font: UIFont.boldSystemFont(ofSize: 22)])
        }.write(to: pdf)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let png = UIGraphicsImageRenderer(size: CGSize(width: 600, height: 900), format: format).image { context in
            UIColor.systemIndigo.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 600, height: 900))
        }.pngData()
        try #require(png).write(to: photo)
        defer { for url in [note, pdf, photo] { try? FileManager.default.removeItem(at: url) } }

        do {
            let ban = try Ban(size: CGSize(width: 1920, height: 1080))
            defer { ban.dong() }
            ban.desktop.updatePreferences { $0.scale = 1.0; $0.colorScheme = .light }
            ban.desktop.open(.files, "Tải về")
            ban.window.layoutIfNeeded()
            try ban.chup("40-noi-dung-file")
            for item in ban.desktop.state.windows { ban.desktop.close(item.id) }

            ban.desktop.openFile(note)
            ban.window.layoutIfNeeded()
            try ban.chup("41-noi-dung-ghi-chu")
            for item in ban.desktop.state.windows { ban.desktop.close(item.id) }

            ban.desktop.openFile(pdf)
            ban.window.layoutIfNeeded()
            try ban.chup("42-noi-dung-pdf")
            for item in ban.desktop.state.windows { ban.desktop.close(item.id) }

            ban.desktop.openFile(photo)
            ban.window.layoutIfNeeded()
            try ban.chup("43-noi-dung-anh")
            for item in ban.desktop.state.windows { ban.desktop.close(item.id) }

            ban.desktop.open(.settings)
            ban.window.layoutIfNeeded()
            try ban.chup("44-noi-dung-cai-dat")
        }

        // Màn 34 inch siêu rộng, chế độ tối
        do {
            let wide = try Ban(size: CGSize(width: 2560, height: 1080))
            defer { wide.dong() }
            wide.desktop.updatePreferences { $0.scale = 0.85; $0.colorScheme = .dark }
            wide.desktop.open(.settings)
            wide.window.layoutIfNeeded()
            try wide.chup("45-sieu-rong-toi-cai-dat")
            for item in wide.desktop.state.windows { wide.desktop.close(item.id) }

            wide.desktop.openFile(note)
            wide.window.layoutIfNeeded()
            try wide.chup("46-sieu-rong-toi-ghi-chu")
            for item in wide.desktop.state.windows { wide.desktop.close(item.id) }

            wide.desktop.open(.files, "Tải về")
            wide.window.layoutIfNeeded()
            try wide.chup("47-sieu-rong-toi-file")
        }
    }
}
