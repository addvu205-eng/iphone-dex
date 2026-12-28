import DesktopCore
import WebKit

/// Thư mục `Documents`, cũng thấy được trong app Tệp của iPhone.
enum Documents {
    static let root = URL.documentsDirectory
    static let notes = root.appending(path: "Ghi chú", directoryHint: .isDirectory)
    static let downloads = root.appending(path: "Tải về", directoryHint: .isDirectory)

    static func prepare() {
        for folder in [notes, downloads] { try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true) }
    }

    /// `taken`: chỗ đã hứa cho file khác nhưng chưa ghi ra đĩa.
    static func free(_ name: String, in folder: URL, taken: [URL] = []) -> URL {
        folder.appending(path: FileName.unique(FileName.safe(name)) { name in
            taken.contains { $0.lastPathComponent == name } || FileManager.default.fileExists(atPath: folder.appending(path: name).path)
        })
    }

    static func relative(_ url: URL) -> String? {
        let (base, path) = (root.standardizedFileURL.path, url.standardizedFileURL.path)
        return path.hasPrefix(base + "/") ? String(path.dropFirst(base.count + 1)) : nil
    }

    /// Đường dẫn lưu trong bố cục là dữ liệu cũ: chỉ nhận file còn nằm trong `Documents`.
    static func resolve(_ path: String?) -> URL? {
        guard let path, !path.isEmpty else { return nil }
        let url = root.appending(path: path, directoryHint: .checkFileSystem).standardizedFileURL
        return relative(url) != nil && FileManager.default.fileExists(atPath: url.path) ? url : nil
    }
}

/// Sống lâu hơn trang, nên đóng tab thì file vẫn tải tiếp.
@MainActor final class Downloads: NSObject, WKDownloadDelegate {
    static let shared = Downloads()
    var onNotice: ((String) -> Void)?
    var onFinish: ((URL) -> Void)?
    private var files: [WKDownload: URL] = [:]

    func start(_ download: WKDownload) { download.delegate = self }

    func download(
        _ download: WKDownload, decideDestinationUsing response: URLResponse, suggestedFilename: String,
        completionHandler: @escaping @MainActor @Sendable (URL?) -> Void
    ) {
        Documents.prepare()
        // Hai file cùng tên tải cùng lúc mà chung một chỗ thì file hỏng kéo theo file kia bị xóa
        let url = Documents.free(suggestedFilename, in: Documents.downloads, taken: Array(files.values))
        files[download] = url
        onNotice?("Đang tải “\(url.lastPathComponent)”…")
        completionHandler(url)
    }

    func downloadDidFinish(_ download: WKDownload) {
        if let url = files.removeValue(forKey: download) { onFinish?(url) }
    }

    func download(_ download: WKDownload, didFailWithError error: any Error, resumeData: Data?) {
        // Phần tải dở không mở được, để lại chỉ gây nhầm
        if let url = files.removeValue(forKey: download) { try? FileManager.default.removeItem(at: url) }
        onNotice?("Tải file không xong: \(error.localizedDescription)")
    }
}
