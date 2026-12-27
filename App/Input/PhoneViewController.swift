import UIKit
import WebKit

/// Màn iPhone của vòng 1: chỉ để thử đăng nhập Google. Hướng dẫn cắm màn hình (FR-009) đến ở vòng 2.
final class PhoneViewController: UIViewController {
    private let tab = WebTab()
    private let hostLabel = UILabel()

    private lazy var page: UIViewController = {
        let page = UIViewController()
        page.view = tab.webView
        // Tên miền dài thì cắt phần đầu, để luôn thấy tên miền thật ở cuối
        hostLabel.lineBreakMode = .byTruncatingHead
        hostLabel.font = .preferredFont(forTextStyle: .headline)
        page.navigationItem.titleView = hostLabel
        page.navigationItem.rightBarButtonItems = [
            button("Tải lại", "arrow.clockwise") { $0.reload() },
            button("Trang trước", "chevron.backward") { $0.goBack() },
        ]
        return page
    }()

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "iPhone DeX"
        view.backgroundColor = .systemBackground

        let guide = UILabel()
        guide.numberOfLines = 0
        guide.font = .preferredFont(forTextStyle: .body)
        guide.adjustsFontForContentSizeCategory = true
        guide.text = """
            Bản thử đầu tiên, chưa dùng được với màn hình rời.

            1. Chạm “Mở Gmail”, đăng nhập bằng tài khoản Google phụ.
            2. Vào được hộp thư thì vuốt tắt hẳn app.
            3. Mở lại app, chạm “Mở Gmail”. Vẫn thấy hộp thư là đạt.

            Google báo lỗi hoặc cảnh báo thì dừng lại và chụp màn hình, đừng thử quá 2 lần.

            Bản \(Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") ?? "")
            """
        let open = UIButton(configuration: .borderedProminent(), primaryAction: UIAction(title: "Mở Gmail") { [weak self] _ in
            self?.openGmail()
        })
        let stack = UIStackView(arrangedSubviews: [guide, open])
        stack.axis = .vertical
        stack.spacing = 24
        stack.translatesAutoresizingMaskIntoConstraints = false
        let scroll = UIScrollView(frame: view.bounds)
        scroll.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        scroll.addSubview(stack)
        view.addSubview(scroll)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor, constant: 24),
            stack.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor, constant: -24),
            stack.leadingAnchor.constraint(equalTo: view.layoutMarginsGuide.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: view.layoutMarginsGuide.trailingAnchor),
        ])

        tab.onChange = { [weak self] in
            self?.hostLabel.text = self?.tab.host
            self?.hostLabel.sizeToFit()
        }
        tab.onError = { [weak self] in self?.showError($0, url: $1) }
    }

    private func button(_ label: String, _ symbol: String, _ action: @escaping (WKWebView) -> Void) -> UIBarButtonItem {
        let item = UIBarButtonItem(primaryAction: UIAction(image: UIImage(systemName: symbol)) { [weak self] _ in
            if let self { action(tab.webView) }
        })
        item.accessibilityLabel = label
        return item
    }

    private func openGmail() {
        if tab.webView.url == nil { tab.load(URLRequest(url: URL(string: "https://mail.google.com/")!)) }
        navigationController?.pushViewController(page, animated: true)
    }

    private func showError(_ message: String, url: URL?) {
        let alert = UIAlertController(title: "Không mở được trang", message: message, preferredStyle: .alert)
        if let url {
            alert.addAction(UIAlertAction(title: "Thử lại", style: .default) { [weak self] _ in
                self?.tab.load(URLRequest(url: url))
            })
        }
        alert.addAction(UIAlertAction(title: "Đóng", style: .cancel))
        navigationController?.present(alert, animated: true)
    }
}
