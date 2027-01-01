import DesktopCore
import UIKit

/// App trên iPhone khi chưa cắm màn hình: chạm trực tiếp, dùng chung file, ghi chú, đăng nhập và cài đặt với desktop (FR-030).
final class PhoneHome: UITabBarController {
    init() {
        super.init(nibName: nil, bundle: nil)
        let pages: [(UIViewController, String, String)] = [
            (PhoneStart(), "Trang chủ", "house"), (PhoneFiles(Documents.root), "File", "folder"),
            (PhoneNotes(), "Ghi chú", "note.text"), (PhoneSettings(), "Cài đặt", "gearshape"),
        ]
        viewControllers = pages.enumerated().map { i, page in
            let navigation = UINavigationController(rootViewController: page.0)
            navigation.navigationBar.prefersLargeTitles = true
            page.0.title = i == 0 ? "iPhone DeX" : page.1
            navigation.tabBarItem = UITabBarItem(title: page.1, image: UIImage(systemName: page.2), tag: i)
            return navigation
        }
    }
    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    /// Trang ghim có thể vừa đổi trên màn hình rời.
    func showSites() { ((viewControllers?.first as? UINavigationController)?.viewControllers.first as? PhoneStart)?.showSites() }

    /// Sắp chuyển sang màn hình rời: lưu và đóng ghi chú, để không có hai nơi cùng sửa một file.
    func leave() {
        for case let navigation as UINavigationController in viewControllers ?? [] {
            for case let editor as NoteEditor in navigation.viewControllers { editor.save() }
            navigation.popToRootViewController(animated: false)
        }
    }
}

/// Trang chủ: tìm kiếm, trang hay dùng, đăng nhập, cách nối màn hình (FR-009).
private final class PhoneStart: UIViewController {
    private let search = UISearchTextField()
    private let sites = UIStackView()

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemGroupedBackground
        search.placeholder = "Tìm kiếm hoặc nhập địa chỉ"
        search.accessibilityLabel = search.placeholder
        search.font = .preferredFont(forTextStyle: .body)
        search.adjustsFontForContentSizeCategory = true
        search.keyboardType = .webSearch
        search.returnKeyType = .go
        search.autocapitalizationType = .none
        search.autocorrectionType = .no
        search.addAction(UIAction { [weak self] _ in self?.go() }, for: .editingDidEndOnExit)
        search.heightAnchor.constraint(greaterThanOrEqualToConstant: 48).isActive = true

        sites.axis = .vertical
        sites.spacing = 12
        showSites()

        let login = UIButton(configuration: .filled(), primaryAction: UIAction(title: "Đăng nhập Google trên iPhone") { _ in
            Session.phone?.browse(URL(string: "https://mail.google.com/")!, isLogin: true)
        })
        login.configuration?.cornerStyle = .large
        login.configuration?.buttonSize = .large

        let stack = UIStackView(arrangedSubviews: [
            search, text("Trang hay dùng", .headline), sites, login,
            text("Đăng nhập một lần ở đây, lên màn hình rời vẫn còn.", .footnote, .secondaryLabel), connectCard(),
        ])
        stack.axis = .vertical
        stack.spacing = 14
        stack.setCustomSpacing(24, after: search)
        stack.setCustomSpacing(24, after: sites)
        stack.setCustomSpacing(8, after: login)
        stack.setCustomSpacing(24, after: stack.arrangedSubviews[4])
        let scroll = UIScrollView()
        scroll.keyboardDismissMode = .onDrag
        scroll.alwaysBounceVertical = true
        for item in [scroll, stack] { item.translatesAutoresizingMaskIntoConstraints = false }
        view.addSubview(scroll)
        scroll.addSubview(stack)
        NSLayoutConstraint.activate([
            scroll.topAnchor.constraint(equalTo: view.topAnchor),
            scroll.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            scroll.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            stack.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor, constant: 8),
            stack.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor, constant: -24),
            stack.leadingAnchor.constraint(equalTo: view.layoutMarginsGuide.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: view.layoutMarginsGuide.trailingAnchor),
        ])
    }

    func showSites() {
        sites.arrangedSubviews.forEach { $0.removeFromSuperview() }
        let all = PinnedSite.all, each = 5
        for start in stride(from: 0, to: all.count, by: each) {
            var cells: [UIView] = all[start...].prefix(each).map { SiteButton($0) }
            // Hàng thiếu thì chừa chỗ trống, biểu tượng vẫn thẳng cột
            while cells.count < each { cells.append(UIView()) }
            let row = UIStackView(arrangedSubviews: cells)
            row.distribution = .fillEqually
            row.alignment = .top
            sites.addArrangedSubview(row)
        }
    }

    private func go() {
        guard let url = destination(for: search.text ?? "") else { return }
        search.text = ""
        Session.phone?.browse(url)
    }

    private func text(_ text: String, _ style: UIFont.TextStyle, _ color: UIColor = .label) -> UILabel {
        let label = UILabel()
        label.text = text
        label.numberOfLines = 0
        label.font = .preferredFont(forTextStyle: style)
        label.adjustsFontForContentSizeCategory = true
        label.textColor = color
        return label
    }

    private func connectCard() -> UIView {
        let picture = UIImageView(image: Wallpaper.silk.image(size: CGSize(width: 720, height: 240), dark: true))
        picture.contentMode = .scaleAspectFill
        picture.clipsToBounds = true
        picture.heightAnchor.constraint(equalToConstant: 104).isActive = true
        let screen = UIImageView(image: UIImage(systemName: "display", withConfiguration: UIImage.SymbolConfiguration(pointSize: 46, weight: .light)))
        screen.tintColor = .white
        screen.translatesAutoresizingMaskIntoConstraints = false
        picture.addSubview(screen)
        let words = UIStackView(arrangedSubviews: [
            text("Nối iPhone với màn hình", .headline),
            text("1. Cắm hub USB-C vào iPhone.\n2. Nối dây HDMI từ hub sang màn hình.\n3. Giữ app này mở, desktop tự hiện.", .subheadline),
            text("Màn hình chỉ chiếu lại iPhone thì rút dây, mở lại app rồi cắm lại.", .footnote, .secondaryLabel),
        ])
        words.axis = .vertical
        words.spacing = 8
        words.isLayoutMarginsRelativeArrangement = true
        words.directionalLayoutMargins = NSDirectionalEdgeInsets(top: 14, leading: 16, bottom: 16, trailing: 16)
        let card = UIStackView(arrangedSubviews: [picture, words])
        card.axis = .vertical
        card.backgroundColor = .secondarySystemGroupedBackground
        card.round(22)
        card.clipsToBounds = true
        NSLayoutConstraint.activate([
            screen.centerXAnchor.constraint(equalTo: picture.centerXAnchor),
            screen.centerYAnchor.constraint(equalTo: picture.centerYAnchor),
        ])
        return card
    }
}

private final class SiteButton: UIControl {
    init(_ site: PinnedSite) {
        super.init(frame: .zero)
        let tile = TileView(site), label = UILabel()
        label.text = site.name
        label.font = .preferredFont(forTextStyle: .caption1)
        label.adjustsFontForContentSizeCategory = true
        label.adjustsFontSizeToFitWidth = true
        label.minimumScaleFactor = 0.7
        label.textAlignment = .center
        for item in [tile, label] {
            item.translatesAutoresizingMaskIntoConstraints = false
            addSubview(item)
        }
        isAccessibilityElement = true
        accessibilityTraits = .button
        accessibilityLabel = site.name
        addAction(UIAction { _ in if let url = URL(string: site.url) { Session.phone?.browse(url) } }, for: .touchUpInside)
        NSLayoutConstraint.activate([
            tile.topAnchor.constraint(equalTo: topAnchor),
            tile.centerXAnchor.constraint(equalTo: centerXAnchor),
            tile.widthAnchor.constraint(equalToConstant: 56),
            tile.heightAnchor.constraint(equalToConstant: 56),
            label.topAnchor.constraint(equalTo: tile.bottomAnchor, constant: 6),
            label.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 2),
            label.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -2),
            label.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])
    }
    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }
    override var isHighlighted: Bool { didSet { alpha = isHighlighted ? 0.6 : 1 } }
}
