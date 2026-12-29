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
            coordinator.page = MushafLayout.Page(view: view, verses: section.verses, starts: starts)
            layout.pages[section.sura] = coordinator.page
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

    private static func text(_ section: QuranText.Section, _ look: Look) -> (NSAttributedString, [Int]) {
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .justified
        paragraph.baseWritingDirection = .rightToLeft
        paragraph.minimumLineHeight = look.size * 2.1
        paragraph.maximumLineHeight = look.size * 2.1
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
    @MainActor struct Page {
        weak var view: UITextView?
        let verses: [QuranText.Verse]
        let starts: [Int]

        func verse(at character: Int) -> QuranText.Verse? {
            starts.lastIndex { $0 <= character }.map { verses[$0] }
        }

        func range(_ verse: VerseID) -> NSRange? {
            guard let index = verses.firstIndex(where: { $0.id == verse }), let view else { return nil }
            let end = index + 1 < starts.count ? starts[index + 1] : view.textStorage.length
            return NSRange(location: starts[index], length: end - starts[index])
        }
    }

    var pages: [Int: Page] = [:]

    /// Ayetin başladığı satırın içerikteki yüksekliği; sayfa henüz yerleşmediyse `nil`.
    func y(of verse: VerseID) -> CGFloat? {
        guard let page = pages[verse.sura], let view = page.view, let range = page.range(verse),
              let top = top(of: view) else { return nil }
        let glyph = view.layoutManager.glyphIndexForCharacter(at: range.location)
        return top + view.layoutManager.lineFragmentRect(forGlyphAt: glyph, effectiveRange: nil).minY
    }

    /// Bu yükseklikteki satırda başlayan ilk ayet; satırda başlayan yoksa süren ayet.
    func verse(at y: CGFloat) -> VerseID? {
        for (_, page) in pages.sorted(by: { $0.key < $1.key }) {
            guard let view = page.view, let top = top(of: view), y < top + view.bounds.height else { continue }
            guard y > top, view.layoutManager.numberOfGlyphs > 0 else { return page.verses.first?.id }
            let manager = view.layoutManager
            // Bir noktalık pay, geri açılan satırı korur.
            let glyph = manager.glyphIndex(for: CGPoint(x: view.bounds.midX, y: y - top + 1), in: view.textContainer)
            var line = NSRange()
            _ = manager.lineFragmentRect(forGlyphAt: glyph, effectiveRange: &line)
            let characters = manager.characterRange(forGlyphRange: line, actualGlyphRange: nil)
            if let index = page.starts.firstIndex(where: { $0 >= characters.location }),
               page.starts[index] < NSMaxRange(characters) {
                return page.verses[index].id
            }
            return page.verse(at: characters.location)?.id
        }
        return nil
    }

    private func top(of view: UITextView) -> CGFloat? {
        guard view.window != nil, view.bounds.height > 0 else { return nil }
        var parent = view.superview
        while let current = parent, !(current is UIScrollView) { parent = current.superview }
        return parent.map { view.convert(CGPoint.zero, to: $0).y }
    }
}
