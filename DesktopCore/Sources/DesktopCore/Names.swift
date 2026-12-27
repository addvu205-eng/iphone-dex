import Foundation

public enum FileKind: Sendable { case pdf, image, video, text, unsupported }

public enum FileName {
    /// Loại file mở được trong app. HTML và SVG chạy được script nên không mở (M7).
    public static func kind(of name: String) -> FileKind {
        switch (name as NSString).pathExtension.lowercased() {
        case "pdf": .pdf
        case "png", "jpg", "jpeg", "gif", "heic", "webp", "bmp", "tiff": .image
        case "mp4", "mov", "m4v", "mp3", "m4a", "wav": .video
        case "txt": .text
        default: .unsupported
        }
    }

    /// Tên do trang web đề nghị là dữ liệu lạ: chỉ giữ phần tên cuối, bỏ ký tự điều khiển và đảo chiều (M6).
    public static func safe(_ suggested: String) -> String {
        let last = suggested.split(whereSeparator: { $0 == "/" || $0 == "\\" || $0 == ":" }).last.map(String.init) ?? ""
        let banned: Set<Unicode.GeneralCategory> = [.control, .format, .lineSeparator, .paragraphSeparator, .privateUse, .surrogate]
        var name = String(String.UnicodeScalarView(last.unicodeScalars.filter { !banned.contains($0.properties.generalCategory) }))
        name = name.precomposedStringWithCanonicalMapping.trimmingCharacters(in: .whitespaces)
        while name.hasPrefix(".") { name.removeFirst() }
        name = name.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty else { return "Không tên" }
        let ext = (name as NSString).pathExtension
        let suffix = ext.isEmpty || ext.utf8.count > 20 ? "" : "." + ext
        var stem = String(name.dropLast(suffix.count))
        while stem.utf8.count + suffix.utf8.count > 200 { stem.removeLast() }
        return stem + suffix
    }

    /// Thêm số khi trùng: "a.pdf", "a 2.pdf".
    public static func unique(_ name: String, exists: (String) -> Bool) -> String {
        guard exists(name) else { return name }
        let ext = (name as NSString).pathExtension
        let stem = ext.isEmpty ? name : (name as NSString).deletingPathExtension
        var n = 2
        while true {
            let candidate = "\(stem) \(n)" + (ext.isEmpty ? "" : "." + ext)
            if !exists(candidate) { return candidate }
            n += 1
        }
    }
}

public enum Search {
    /// Bỏ dấu và chữ hoa: "Đà Nẵng" thành "da nang".
    public static func fold(_ text: String) -> String {
        text.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil)
            .replacingOccurrences(of: "đ", with: "d").replacingOccurrences(of: "Đ", with: "d")
    }

    /// Mọi từ trong `query` đều có trong `name`.
    public static func matches(_ query: String, _ name: String) -> Bool {
        let name = fold(name)
        return fold(query).split(separator: " ").allSatisfy { name.contains($0) }
    }
}

/// Chữ trong thanh địa chỉ thành URL: địa chỉ thì mở, còn lại thì tìm trên Google.
public func destination(for input: String) -> URL? {
    let text = input.trimmingCharacters(in: .whitespacesAndNewlines)
    if text.isEmpty { return nil }
    let lower = text.lowercased()
    if lower.hasPrefix("https://") || lower.hasPrefix("http://"), let url = URL(string: text), url.host?.isEmpty == false { return url }
    let address = #"^(localhost|(\d{1,3}\.){3}\d{1,3}|([^\s/:?#@.]+\.)+\p{L}{2,})(:\d+)?([/?#]\S*)?$"#
    if text.range(of: address, options: .regularExpression) != nil, let url = URL(string: "https://" + text) { return url }
    let safe = CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")
    return URL(string: "https://www.google.com/search?q=" + (text.addingPercentEncoding(withAllowedCharacters: safe) ?? ""))
}
