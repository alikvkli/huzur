import SwiftUI
import UIKit
import VakitKit

/// Bir surenin cüze düşen ayetleri, mushaftaki gibi kesintisiz ve iki yana yaslı. SwiftUI `Text` iki yana yaslamaz.
struct MushafPage: UIViewRepresentable {
    let section: QuranText.Section
    let size: CGFloat
    let atmosphere: Atmosphere
    let chosen: VerseID?
    let layout: MushafLayout
    let choose: (QuranText.Verse) -> Void

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> UITextView {
        let view = UITextView(usingTextLayoutManager: false)
        view.isEditable = false
        view.isSelectable = false
        view.isScrollEnabled = false
        view.layoutManager.allowsNonContiguousLayout = false
        view.backgroundColor = .clear
        view.clipsToBounds = false
        view.textContainerInset = .zero
        view.textContainer.lineFragmentPadding = 0
        view.semanticContentAttribute = .forceRightToLeft
        view.accessibilityIdentifier = "reader.page.\(section.sura)"
        view.addGestureRecognizer(UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.tap)))
        return view
    }

    func updateUIView(_ view: UITextView, context: Context) {
        let coordinator = context.coordinator
        coordinator.choose = choose
        let look = Look(sura: section.sura, first: section.verses.first?.id, size: size,
                        ink: atmosphere.ink, accent: atmosphere.accent)
        if coordinator.look != look {
            coordinator.look = look
            coordinator.highlighted = nil
            coordinator.height = nil
            let (text, starts) = Self.text(section, look)
            view.attributedText = text
            let page = MushafLayout.Page(view: view, verses: section.verses, starts: starts)
            coordinator.page = page
            layout.set(page, lineHeight: Self.lineHeight(size))
        }
        coordinator.highlight(chosen, color: UIColor(look.accent).withAlphaComponent(0.22))
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: UITextView, context: Context) -> CGSize? {
        guard let width = proposal.width, width > 0, width.isFinite else { return nil }
        // Her ölçüm bütün sureyi yeniden dizer; okunan ayet her değiştiğinde yapılırsa kaydırma donar.
        if let height = context.coordinator.height, height.width == width {
            return CGSize(width: width, height: height.value)
        }
        let size = uiView.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude))
        context.coordinator.height = (width, size.height)
        return CGSize(width: width, height: size.height)
    }

    struct Look: Equatable {
        let sura: Int
        let first: VerseID?
        let size: CGFloat
        // `UIColor(Color)` her çağrıda farklı sayılabilir; renkler çevrilmeden karşılaştırılır.
        let ink: Color
        let accent: Color
    }

    static func lineHeight(_ size: CGFloat) -> CGFloat { size * 2.1 }

    private static func text(_ section: QuranText.Section, _ look: Look) -> (NSAttributedString, [Int]) {
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .justified
        paragraph.baseWritingDirection = .rightToLeft
        paragraph.minimumLineHeight = lineHeight(look.size)
        paragraph.maximumLineHeight = lineHeight(look.size)
        let text = NSMutableAttributedString()
        var starts: [Int] = []
        for verse in section.verses {
            starts.append(text.length)
            text.append(NSAttributedString(string: ArabicText.verse(verse.arabic, ayah: verse.id.ayah) + " "))
        }
        text.addAttributes([.font: QuranFont.ui(look.size), .foregroundColor: UIColor(look.ink), .paragraphStyle: paragraph],
                           range: NSRange(location: 0, length: text.length))
        let string = text.string as NSString
        let accent = UIColor(look.accent)
        for index in starts.indices {
            let end = index + 1 < starts.count ? starts[index + 1] : text.length
            let mark = string.range(of: "\u{06DD}", options: [.backwards, .literal],
                                    range: NSRange(location: starts[index], length: end - starts[index]))
            if mark.location != NSNotFound {
                text.addAttribute(.foregroundColor, value: accent,
                                  range: NSRange(location: mark.location, length: end - mark.location))
            }
        }
        return (text, starts)
    }

    @MainActor final class Coordinator: NSObject {
        var look: Look?
        var page: MushafLayout.Page?
        var highlighted: VerseID?
        /// Son ölçülen genişlik ve yükseklik.
        var height: (width: CGFloat, value: CGFloat)?
        var choose: (QuranText.Verse) -> Void = { _ in }

        @objc func tap(_ recognizer: UITapGestureRecognizer) {
            guard let page, let view = page.view else { return }
            let index = view.layoutManager.characterIndex(
                for: recognizer.location(in: view), in: view.textContainer, fractionOfDistanceBetweenInsertionPoints: nil
            )
            if let verse = page.verse(at: index) { choose(verse) }
        }

        func highlight(_ verse: VerseID?, color: UIColor) {
            guard verse != highlighted, let page, let storage = page.view?.textStorage else { return }
            storage.beginEditing()
            if let old = highlighted.flatMap({ page.range($0) }) { storage.removeAttribute(.backgroundColor, range: old) }
            if let new = verse.flatMap({ page.range($0) }) { storage.addAttribute(.backgroundColor, value: color, range: new) }
            storage.endEditing()
            highlighted = verse
        }
    }
}

/// Ayetlerin kaydırılan alandaki yeri: okuma yeri bununla kaydedilir ve geri açılır.
@MainActor final class MushafLayout {
    @MainActor final class Page {
        weak var view: UITextView?
        let verses: [QuranText.Verse]
        let starts: [Int]
        /// Her ayetin başladığı satırın üst kenarı ve ölçüldüğü genişlik; kaydırırken metin sistemine sorulmaz.
        private var lines: (width: CGFloat, tops: [CGFloat])?

        init(view: UITextView, verses: [QuranText.Verse], starts: [Int]) {
            self.view = view
            self.verses = verses
            self.starts = starts
        }

        func verse(at character: Int) -> QuranText.Verse? {
            starts.lastIndex { $0 <= character }.map { verses[$0] }
        }

        func range(_ verse: VerseID) -> NSRange? {
            guard let index = verses.firstIndex(where: { $0.id == verse }), let view else { return nil }
            let end = index + 1 < starts.count ? starts[index + 1] : view.textStorage.length
            return NSRange(location: starts[index], length: end - starts[index])
        }

        func tops() -> [CGFloat] {
            guard let view, view.layoutManager.numberOfGlyphs > 0 else { return [] }
            if let lines, lines.width == view.bounds.width { return lines.tops }
            let manager = view.layoutManager
            let tops = starts.map {
                manager.lineFragmentRect(forGlyphAt: manager.glyphIndexForCharacter(at: $0), effectiveRange: nil).minY
            }
            lines = (view.bounds.width, tops)
            return tops
        }

        /// Bu yükseklikteki satırda başlayan ilk ayet; satırda başlayan yoksa süren ayet.
        func verse(atHeight y: CGFloat, lineHeight: CGFloat) -> VerseID? {
            let tops = tops()
            guard !tops.isEmpty else { return verses.first?.id }
            // Satırların boyu eşittir. Bir noktalık pay, geri açılan satırı korur.
            let line = ((y + 1) / lineHeight).rounded(.down) * lineHeight
            let index = tops.partitioningIndex { $0 > line - 0.5 }
            if index < tops.count, tops[index] < line + lineHeight - 0.5 { return verses[index].id }
            return verses[max(0, index - 1)].id
        }
    }

    private(set) var pages: [Page] = []
    var lineHeight: CGFloat = 1

    func set(_ page: Page, lineHeight: CGFloat) {
        self.lineHeight = lineHeight
        pages.removeAll { $0.view == nil || $0.verses.first?.id.sura == page.verses.first?.id.sura }
        let index = pages.firstIndex { $0.verses[0].id > page.verses[0].id } ?? pages.count
        pages.insert(page, at: index)
    }

    /// Ayetin satırını ekranın üstüne getirir; sayfa henüz yerleşmediyse `false`.
    func scroll(to verse: VerseID) -> Bool {
        guard let page = pages.first(where: { $0.verses.first?.id.sura == verse.sura }),
              let index = page.verses.firstIndex(where: { $0.id == verse }),
              let view = page.view, let scroll = scrollView(of: view), let top = top(of: view, in: scroll) else { return false }
        let tops = page.tops()
        guard tops.indices.contains(index), scroll.contentSize.height > 0 else { return false }
        let inset = scroll.adjustedContentInset
        let end = max(-inset.top, scroll.contentSize.height + inset.bottom - scroll.bounds.height)
        scroll.setContentOffset(CGPoint(x: scroll.contentOffset.x, y: min(end, top + tops[index] - inset.top)), animated: false)
        return true
    }

    /// İçeriğin bu yüksekliğinde okunan ayet.
    func verse(at y: CGFloat) -> VerseID? {
        for page in pages {
            guard let view = page.view, let scroll = scrollView(of: view), let top = top(of: view, in: scroll),
                  y < top + view.bounds.height else { continue }
            return y > top ? page.verse(atHeight: y - top, lineHeight: lineHeight) : page.verses.first?.id
        }
        return nil
    }

    private func top(of view: UITextView, in scroll: UIScrollView) -> CGFloat? {
        guard view.window != nil, view.bounds.height > 0 else { return nil }
        return view.convert(CGPoint.zero, to: scroll).y
    }

    private func scrollView(of view: UITextView) -> UIScrollView? {
        var parent = view.superview
        while let current = parent {
            if let scroll = current as? UIScrollView { return scroll }
            parent = current.superview
        }
        return nil
    }
}

private extension Array {
    /// `isAfter` koşulunu sağlayan ilk öğe; dizi koşula göre sıralıdır.
    func partitioningIndex(_ isAfter: (Element) -> Bool) -> Int {
        var low = 0, high = count
        while low < high {
            let middle = (low + high) / 2
            if isAfter(self[middle]) { high = middle } else { low = middle + 1 }
        }
        return low
    }
}
