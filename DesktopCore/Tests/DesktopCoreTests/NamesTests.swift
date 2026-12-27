import DesktopCore
import Foundation
import Testing

@Test func tenFileNguyHiemBiLamSach() {
    #expect(FileName.safe("../../ghi-chu.txt") == "ghi-chu.txt")
    #expect(FileName.safe(#"C:\Windows\a.pdf"#) == "a.pdf")
    #expect(FileName.safe("a\u{202E}fdp.exe") == "afdp.exe")
    #expect(FileName.safe("..") == "Không tên")
    #expect(FileName.safe(" .htaccess\n") == "htaccess")
    #expect(FileName.safe("") == "Không tên")
    let long = FileName.safe(String(repeating: "ệ", count: 300) + ".pdf")
    #expect(long.utf8.count <= 200 && long.hasSuffix("ệ.pdf"))
    #expect(FileName.safe("a." + String(repeating: "x", count: 300)).utf8.count <= 200)
}

@Test func tenTrungThiThemSo() {
    let have: Set = ["a.pdf", "a 2.pdf", "b"]
    #expect(FileName.unique("a.pdf", exists: have.contains) == "a 3.pdf")
    #expect(FileName.unique("b", exists: have.contains) == "b 2")
    #expect(FileName.unique("c.txt", exists: have.contains) == "c.txt")
}

@Test func htmlVaSvgKhongDuocMo() {
    for name in ["a.html", "a.HTM", "a.svg", "a.xhtml", "a.exe", "a"] { #expect(FileName.kind(of: name) == .unsupported) }
    #expect(FileName.kind(of: "Báo cáo.PDF") == .pdf)
    #expect(FileName.kind(of: "x.mov") == .video)
}

@Test func timKhongDau() {
    #expect(Search.matches("da nang", "Đi Đà Nẵng.txt"))
    #expect(Search.matches("nẵng đi", "Đi Đà Nẵng.txt"))
    #expect(Search.matches("", "a"))
    #expect(!Search.matches("hue", "Đi Đà Nẵng.txt"))
}

@Test func thanhDiaChi() {
    func host(_ text: String) -> String? { destination(for: text)?.host }
    #expect(destination(for: "  ") == nil)
    #expect(destination(for: "vnexpress.net")?.absoluteString == "https://vnexpress.net")
    #expect(destination(for: "localhost:80/a")?.absoluteString == "https://localhost:80/a")
    #expect(destination(for: "http://192.168.1.1/x")?.absoluteString == "http://192.168.1.1/x")
    #expect(destination(for: "c++ & c#")?.absoluteString == "https://www.google.com/search?q=c%2B%2B%20%26%20c%23")
    #expect(destination(for: "hà nội")?.absoluteString == "https://www.google.com/search?q=h%C3%A0%20n%E1%BB%99i")
    for text in ["javascript:alert(1)", "file:///etc/hosts", "data:text/html,x", "https://", "a@b.vn", "xin chào. bạn"] {
        #expect(host(text) == "www.google.com", "\(text)")
    }
}
