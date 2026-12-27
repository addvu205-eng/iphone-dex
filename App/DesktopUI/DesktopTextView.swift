import UIKit

/// Ô chữ trên màn hình rời: phản chiếu ô nhận phím ở iPhone, tự vẽ dấu nháy và vùng chọn vì không bao giờ giữ bàn phím.
final class DesktopTextView: UITextView {
    /// Người dùng vừa nhấp vào: nơi sở hữu xin bàn phím.
    var onBegin: (() -> Void)?
    /// Con trỏ đổi vùng chọn: ô nhận phím phải theo.
    var onSelect: ((NSRange) -> Void)?
    var isActive = false { didSet { drawSelection() } }
    let isSingleLine: Bool
    private var anchor = 0
    private let caret = UIView()
    private var marks: [UIView] = []

    init(singleLine: Bool = false) {
        isSingleLine = singleLine
        super.init(frame: .zero, textContainer: nil)
        isEditable = false
        backgroundColor = .clear
        textColor = .deskText
        tintColor = .clear
        contentInsetAdjustmentBehavior = .never
        showsVerticalScrollIndicator = false
        showsHorizontalScrollIndicator = false
        textContainer.lineFragmentPadding = 0
        textContainerInset = .zero
        if singleLine {
            textContainer.widthTracksTextView = false
            textContainer.size = CGSize(width: 20_000, height: CGFloat.greatestFiniteMagnitude)
            textContainer.maximumNumberOfLines = 1
        }
        caret.backgroundColor = .deskAccent
        caret.isUserInteractionEnabled = false
        caret.isHidden = true
        addSubview(caret)
    }
    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    func mirror(_ newText: String, _ range: NSRange) {
        if text != newText { text = newText }
        selectedRange = range
        drawSelection()
        revealCaret()
    }

    private func offset(at point: CGPoint) -> Int {
        closestPosition(to: point).map { offset(from: beginningOfDocument, to: $0) } ?? text.utf16.count
    }

    func begin(at point: CGPoint, clicks: Int, extend: Bool) {
        let at = offset(at: point)
        onBegin?()
        if clicks == 2, let position = position(from: beginningOfDocument, offset: at),
            let word = tokenizer.rangeEnclosingPosition(position, with: .word, inDirection: .storage(.forward))
                ?? tokenizer.rangeEnclosingPosition(position, with: .word, inDirection: .storage(.backward))
        {
            anchor = offset(from: beginningOfDocument, to: word.start)
            return choose(NSRange(location: anchor, length: offset(from: word.start, to: word.end)))
        }
        if clicks > 2 {
            anchor = 0
            return choose(isSingleLine ? NSRange(location: 0, length: text.utf16.count) : (text as NSString).lineRange(for: NSRange(location: at, length: 0)))
        }
        if !extend { anchor = at }
        select(to: point)
    }

    func select(to point: CGPoint) {
        let at = offset(at: point)
        choose(NSRange(location: min(anchor, at), length: abs(anchor - at)))
    }

    private func choose(_ range: NSRange) {
        selectedRange = range
        drawSelection()
        onSelect?(range)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        drawSelection()
    }

    private func drawSelection() {
        marks.forEach { $0.removeFromSuperview() }
        marks = []
        guard isActive, let range = selectedTextRange else {
            caret.isHidden = true
            return
        }
        caret.isHidden = !range.isEmpty
        if range.isEmpty {
            var rect = caretRect(for: range.start)
            rect.size.width = max(1.5, 1.6.u)
            guard rect.minY.isFinite, rect.height.isFinite, rect != caret.frame || caret.layer.animation(forKey: "nhay") == nil else { return }
            caret.frame = rect
            let blink = CAKeyframeAnimation(keyPath: "opacity")
            (blink.values, blink.keyTimes, blink.calculationMode) = ([1, 0], [0, 0.55, 1], .discrete)
            (blink.duration, blink.repeatCount) = (1.06, .infinity)
            caret.layer.add(blink, forKey: "nhay")
        } else {
            for rect in selectionRects(for: range) where rect.rect.width > 0 {
                let mark = UIView(frame: rect.rect)
                mark.backgroundColor = .deskAccent.withAlphaComponent(0.28)
                mark.isUserInteractionEnabled = false
                addSubview(mark)
                marks.append(mark)
            }
        }
    }

    private func revealCaret() {
        guard let end = selectedTextRange?.end else { return }
        layoutIfNeeded()
        let rect = caretRect(for: end)
        guard rect.minX.isFinite, rect.minY.isFinite else { return }
        var offset = contentOffset
        if isSingleLine {
            if rect.maxX > offset.x + bounds.width { offset.x = rect.maxX - bounds.width + 8.u }
            if rect.minX < offset.x { offset.x = max(0, rect.minX - 8.u) }
        } else {
            if rect.maxY > offset.y + bounds.height { offset.y = rect.maxY - bounds.height + 8.u }
            if rect.minY < offset.y { offset.y = max(0, rect.minY - 8.u) }
        }
        if offset != contentOffset { setContentOffset(offset, animated: false) }
    }
}
