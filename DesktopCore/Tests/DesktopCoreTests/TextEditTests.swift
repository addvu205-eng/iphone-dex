import DesktopCore
import Foundation
import Testing

/// Làm đúng việc trang web sẽ làm: xóa `deleteCount` đơn vị UTF-16 ở cuối rồi chèn.
private func apply(_ edit: TextEdit?, to text: String) -> String {
    let nfc = text.precomposedStringWithCanonicalMapping
    guard let edit else { return nfc }
    return String(decoding: nfc.utf16.dropLast(edit.deleteCount), as: UTF16.self) + edit.insert
}

@Test func telexGoTungPhim() {
    let steps = ["", "t", "th", "tho", "thơ", "thời", "thời ", "thời tiết", "thời tiế", ""]
    for (old, new) in zip(steps, steps.dropFirst()) {
        #expect(apply(TextEdit(from: old, to: new), to: old) == new)
    }
}

@Test func chiGuiPhanDoi() throws {
    let edit = try #require(TextEdit(from: "hà nôi", to: "hà nội"))
    #expect(edit.deleteCount == 2)
    #expect(edit.insert == "ội")
}

@Test func suaGiuaChungThiGoLaiPhanDuoi() throws {
    let edit = try #require(TextEdit(from: "một ba", to: "một hai ba"))
    #expect(edit.deleteCount == 2)
    #expect(edit.insert == "hai ba")
}

@Test func demTheoUTF16VaKhongCatDoiKyTu() throws {
    // Cùng nửa đầu UTF-16, cùng emoji gốc: vẫn phải xóa trọn ký tự
    let edit = try #require(TextEdit(from: "a👍🏻", to: "a👍🏿"))
    #expect(edit.deleteCount == 4)
    #expect(edit.insert == "👍🏿")
}

@Test func chuTachDauDuocGopVeNFC() throws {
    let edit = try #require(TextEdit(from: "", to: "e\u{302}\u{323}"))
    #expect(Array(edit.insert.utf16) == [0x1EC7])
    // Bản cũ ở dạng tách dấu vẫn đếm theo NFC, vì trang đã nhận NFC
    #expect(TextEdit(from: "e\u{302}\u{323}", to: "")?.deleteCount == 1)
}

@Test func khongDoiThiKhongGui() {
    #expect(TextEdit(from: "ệ", to: "e\u{302}\u{323}") == nil)
    #expect(TextEdit(from: "", to: "") == nil)
}
