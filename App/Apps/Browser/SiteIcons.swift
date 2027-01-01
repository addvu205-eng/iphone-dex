import UIKit

/// Logo của trang ghim, tải từ chính trang đó, không kèm cookie, giữ trong Caches. Không chép logo của ai vào repo.
@MainActor enum SiteIcons {
    private static var images: [String: UIImage] = [:]
    private static var loads: [String: Task<UIImage?, Never>] = [:]
    private static let session: URLSession = {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.httpCookieStorage = nil
        configuration.timeoutIntervalForRequest = 15
        return URLSession(configuration: configuration)
    }()

    private static func file(_ site: PinnedSite) -> URL { URL.cachesDirectory.appending(path: "logo-\(site.icon.filter { $0.isLetter || $0.isNumber }.suffix(120)).png") }

    static func cached(_ site: PinnedSite) -> UIImage? {
        if let image = images[site.icon] { return image }
        guard let data = try? Data(contentsOf: file(site)), let image = UIImage(data: data) else { return nil }
        images[site.icon] = image
        return image
    }

    static func load(_ site: PinnedSite) async -> UIImage? {
        if let image = cached(site) { return image }
        if let task = loads[site.icon] { return await task.value }
        let task = Task { () -> UIImage? in
            // Trang tự ghim thì địa chỉ logo do trang khai: chỉ nhận https và hình vừa phải
            guard let url = URL(string: site.icon), url.scheme == "https", let (data, response) = try? await session.data(from: url),
                (response as? HTTPURLResponse)?.statusCode == 200, data.count < 1_000_000, let image = UIImage(data: data), max(image.size.width, image.size.height) <= 2048
            else {
                // Mất mạng: một phút sau mới cho tải lại
                Task {
                    try? await Task.sleep(for: .seconds(60))
                    loads[site.icon] = nil
                }
                return nil
            }
            try? data.write(to: file(site), options: .atomic)
            images[site.icon] = image
            return image
        }
        loads[site.icon] = task
        return await task.value
    }
}
