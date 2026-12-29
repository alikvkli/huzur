import SwiftUI
import UIKit
import VakitKit

/// Bir surenin cüze düşen ayetleri, mushaftaki gibi kesintisiz ve iki yana yaslı dizilmiş hâlde.
/// Dizgi uzun sürer: arka planda kurulur, sonra değişmez. Metin sistemi aynı anda tek iş parçacığına açıktır.
final class MushafText: @unchecked Sendable, Identifiable {
    struct Look: Sendable {
        let size: CGFloat
        let ink: UIColor
        let accent: UIColor
    }

    let section: QuranText.Section
    let width: CGFloat
    let height: CGFloat
    let lineHeight: CGFloat
    let size: CGFloat
    /// Her ayetin başladığı satırın üst kenarı.
    let tops: [CGFloat]
    private let starts: [Int]
    /// Her satırın üst kenarı ve ilk harfi; kaydırırken metin sistemine sorulmaz.
    private let rows: [(top: CGFloat, start: Int)]
    private let storage: NSTextStorage
    private let manager = NSLayoutManager()
    private let container: NSTextContainer
    private let lock = NSLock()

    init(section: QuranText.Section, look: Look, width: CGFloat) {
        self.section = section
        self.width = width
        size = look.size
        let lineHeight = look.size * 2.1
        self.lineHeight = lineHeight
        let (text, starts) = Self.text(section, look, lineHeight: lineHeight)
        self.starts = starts
        storage = NSTextStorage(attributedString: text)
        container = NSTextContainer(size: CGSize(width: width, height: .greatestFiniteMagnitude))
        container.lineFragmentPadding = 0
        manager.allowsNonContiguousLayout = false
        manager.usesFontLeading = false
        manager.addTextContainer(container)
        storage.addLayoutManager(manager)
        manager.ensureLayout(for: container)
        height = manager.usedRect(for: container).maxY.rounded(.up)
        let manager = manager
        var rows: [(top: CGFloat, start: Int)] = []
        manager.enumerateLineFragments(forGlyphRange: NSRange(location: 0, length: manager.numberOfGlyphs)) { rect, _, _, glyphs, _ in
            rows.append((rect.minY, manager.characterIndexForGlyph(at: glyphs.location)))
        }
        self.rows = rows
        tops = starts.map {
            manager.lineFragmentRect(forGlyphAt: manager.glyphIndexForCharacter(at: $0), effectiveRange: nil).minY
        }
    }

    /// Cüzün bütün surelerini arka planda dizer.
    static func compose(_ sections: [QuranText.Section], look: Look, width: CGFloat) async -> [MushafText] {
        await withTaskGroup(of: (Int, MushafText).self) { group in
            for (index, section) in sections.enumerated() {
                group.addTask(priority: .userInitiated) { (index, MushafText(section: section, look: look, width: width)) }
            }
            var texts: [(Int, MushafText)] = []
            for await text in group { texts.append(text) }
            return texts.sorted { $0.0 < $1.0 }.map(\.1)
        }
    }

    private static func text(_ section: QuranText.Section, _ look: Look, lineHeight: CGFloat) -> (NSAttributedString, [Int]) {
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .justified
        paragraph.baseWritingDirection = .rightToLeft
        paragraph.minimumLineHeight = lineHeight
        paragraph.maximumLineHeight = lineHeight
        let text = NSMutableAttributedString()
        var starts: [Int] = []
        for verse in section.verses {
            starts.append(text.length)
            text.append(NSAttributedString(string: ArabicText.verse(verse.arabic, ayah: verse.id.ayah) + " "))
        }
        text.addAttributes([.font: QuranFont.ui(look.size), .foregroundColor: look.ink, .paragraphStyle: paragraph],
                           range: NSRange(location: 0, length: text.length))
        let string = text.string as NSString
        for index in starts.indices {
            let end = index + 1 < starts.count ? starts[index + 1] : text.length
            let mark = string.range(of: "\u{06DD}", options: [.backwards, .literal],
                                    range: NSRange(location: starts[index], length: end - starts[index]))
            if mark.location != NSNotFound {
                text.addAttribute(.foregroundColor, value: look.accent,
                                  range: NSRange(location: mark.location, length: end - mark.location))
            }
        }
        return (text, starts)
    }

    /// Geçerli çizim bağlamına yalnızca bu alana değen satırları çizer.
    func draw(in rect: CGRect) {
        lock.withLock {
            // Harekeler komşu satırın alanına taşar.
            let glyphs = manager.glyphRange(forBoundingRect: rect.insetBy(dx: 0, dy: -lineHeight), in: container)
            manager.drawGlyphs(forGlyphRange: glyphs, at: .zero)
        }
    }

    func verse(at point: CGPoint) -> QuranText.Verse? {
        let index = lock.withLock {
            manager.characterIndex(for: point, in: container, fractionOfDistanceBetweenInsertionPoints: nil)
        }
        return starts.lastIndex { $0 <= index }.map { section.verses[$0] }
    }

    /// Ayetin satır satır kapladığı alan.
    func area(of verse: VerseID) -> [CGRect] {
        guard let index = section.verses.firstIndex(where: { $0.id == verse }) else { return [] }
        let end = index + 1 < starts.count ? starts[index + 1] : storage.length
        // Ayetin ardındaki boşluk alana girmez.
        let range = NSRange(location: starts[index], length: end - starts[index] - 1)
        var area: [CGRect] = []
        lock.withLock {
            let glyphs = manager.glyphRange(forCharacterRange: range, actualCharacterRange: nil)
            manager.enumerateEnclosingRects(
                forGlyphRange: glyphs, withinSelectedGlyphRange: NSRange(location: NSNotFound, length: 0), in: container
            ) { rect, _ in area.append(rect) }
        }
        return area
    }

    /// Ayetin numara gülünün sol kenarı ve satır tabanı.
    func mark(of verse: VerseID) -> CGPoint? {
        guard let index = section.verses.firstIndex(where: { $0.id == verse }) else { return nil }
        let end = index + 1 < starts.count ? starts[index + 1] : storage.length
        let mark = (storage.string as NSString).range(of: "\u{06DD}", options: [.backwards, .literal],
                                                      range: NSRange(location: starts[index], length: end - starts[index]))
        guard mark.location != NSNotFound else { return nil }
        return lock.withLock {
            let glyph = manager.glyphIndexForCharacter(at: mark.location)
            // `boundingRect` harflerin taşma payını da sayar; çizim noktası harfin kendi konumudur.
            let line = manager.lineFragmentRect(forGlyphAt: glyph, effectiveRange: nil)
            let place = manager.location(forGlyphAt: glyph)
            return CGPoint(x: line.minX + place.x, y: line.minY + place.y)
        }
    }

    /// Bu yükseklikteki satır: ayeti, ayetin içindeki yeri ve ortası.
    func line(atHeight y: CGFloat) -> (verse: VerseID, offset: Int, middle: CGFloat)? {
        guard let row = rows.last(where: { $0.top <= y + 1 }) ?? rows.first, let verse = verse(atHeight: row.top),
              let index = section.verses.firstIndex(where: { $0.id == verse }) else { return nil }
        return (verse, max(0, row.start - starts[index]), row.top + lineHeight / 2)
    }

    /// Ayetin, bu harfini taşıyan satırının ortası.
    func middle(of verse: VerseID, offset: Int) -> CGFloat? {
        guard let index = section.verses.firstIndex(where: { $0.id == verse }) else { return nil }
        let end = index + 1 < starts.count ? starts[index + 1] : storage.length
        let place = min(starts[index] + max(0, offset), end - 1)
        return rows.last { $0.start <= place }.map { $0.top + lineHeight / 2 }
    }

    /// Bu yükseklikteki satırda başlayan ilk ayet; satırda başlayan yoksa süren ayet.
    func verse(atHeight y: CGFloat) -> VerseID? {
        // Satırların boyu eşittir. Bir noktalık pay, geri açılan satırı korur.
        let line = ((y + 1) / lineHeight).rounded(.down) * lineHeight
        var low = 0, high = tops.count
        while low < high {
            let middle = (low + high) / 2
            if tops[middle] > line - 0.5 { high = middle } else { low = middle + 1 }
        }
        if low < tops.count, tops[low] < line + lineHeight - 0.5 { return section.verses[low].id }
        return section.verses.isEmpty ? nil : section.verses[max(0, low - 1)].id
    }
}

/// Dizilmiş sayfa. Yazı arka planda, parça parça çizilir; kaydırma onu beklemez.
struct MushafPage: UIViewRepresentable {
    let text: MushafText
    let chosen: VerseID?
    let bookmarks: [VerseID]
    let atmosphere: Atmosphere
    let layout: MushafLayout
    let choose: (QuranText.Verse) -> Void

    func makeUIView(context: Context) -> MushafPageView { MushafPageView() }

    func updateUIView(_ view: MushafPageView, context: Context) {
        view.choose = choose
        if view.text !== text {
            view.text = text
            layout.set(view, text)
        }
        view.mark(chosen, color: UIColor(atmosphere.accent).withAlphaComponent(0.22))
        view.show(bookmarks, fill: atmosphere.accent, ink: atmosphere.onAccent)
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: MushafPageView, context: Context) -> CGSize? {
        CGSize(width: text.width, height: text.height)
    }
}

final class MushafPageView: UIView {
    var choose: (QuranText.Verse) -> Void = { _ in }
    private var tiles: MushafTiles?
    private let marker = CAShapeLayer()
    private var marked: VerseID?
    private var badges: [VerseID: (badge: VerseBadge, layer: CALayer)] = [:]

    var text: MushafText? {
        didSet {
            tiles?.removeFromSuperlayer()
            tiles = nil
            marked = nil
            marker.path = nil
            badges.values.forEach { $0.layer.removeFromSuperlayer() }
            badges = [:]
            guard let text else { return }
            accessibilityIdentifier = "reader.page.\(text.section.sura)"
            accessibilityLabel = text.section.name
            let tiles = MushafTiles(text: text, scale: traitCollection.displayScale)
            layer.addSublayer(tiles)
            self.tiles = tiles
        }
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        isAccessibilityElement = true
        layer.addSublayer(marker)
        addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(tap)))
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    /// Seçilen ayetin zemini yazının altında ayrı bir katmandır; yazı yeniden çizilmez.
    func mark(_ verse: VerseID?, color: UIColor) {
        guard verse != marked else { return }
        marked = verse
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        marker.path = Self.path(verse.flatMap { text?.area(of: $0) } ?? [])
        marker.fillColor = color.cgColor
        CATransaction.commit()
    }

    /// Ayraçlı ayetlerin numara gülü dolu görünür; yazının üstünde ayrı katmandır, yazı yeniden çizilmez.
    func show(_ bookmarks: [VerseID], fill: Color, ink: Color) {
        guard let text else { return }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }
        let verses = bookmarks.filter { $0.sura == text.section.sura }
        for verse in badges.keys where !verses.contains(verse) {
            badges.removeValue(forKey: verse)?.layer.removeFromSuperlayer()
        }
        for verse in verses {
            let badge = VerseBadge(ayah: verse.ayah, size: text.size, fill: fill, ink: ink)
            guard badges[verse]?.badge != badge, let mark = text.mark(of: verse) else { continue }
            badges[verse]?.layer.removeFromSuperlayer()
            let image = badge.image()
            let badgeLayer = CALayer()
            badgeLayer.frame = badge.frame(left: mark.x, baseline: mark.y)
            badgeLayer.contents = image.cgImage
            badgeLayer.contentsScale = image.scale
            layer.addSublayer(badgeLayer)
            badges[verse] = (badge, badgeLayer)
        }
    }

    private static func path(_ area: [CGRect]) -> CGPath {
        let path = CGMutablePath()
        for rect in area {
            let rect = rect.insetBy(dx: 0, dy: 1)
            let radius = min(10, rect.width / 2, rect.height / 2)
            path.addRoundedRect(in: rect, cornerWidth: radius, cornerHeight: radius)
        }
        return path
    }

    @objc private func tap(_ recognizer: UITapGestureRecognizer) {
        if let verse = text?.verse(at: recognizer.location(in: self)) { choose(verse) }
    }
}

/// Yazıyı arka planda çizen katman. `UIView.draw` ana iş parçacığına bağlı olduğundan çizim katmandadır.
private final class MushafTiles: CATiledLayer {
    private let text: MushafText?

    init(text: MushafText, scale: CGFloat) {
        self.text = text
        super.init()
        frame = CGRect(x: 0, y: 0, width: text.width, height: text.height)
        contentsScale = scale
        // Bir parça ekranın yaklaşık üçte biridir.
        tileSize = CGSize(width: text.width * scale, height: 256 * scale)
        setNeedsDisplay()
    }

    override init(layer: Any) {
        text = nil
        super.init(layer: layer)
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    override class func fadeDuration() -> CFTimeInterval { 0 }
    override func action(forKey event: String) -> (any CAAction)? { nil }

    override func draw(in context: CGContext) {
        guard let text else { return }
        UIGraphicsPushContext(context)
        text.draw(in: context.boundingBoxOfClipPath)
        UIGraphicsPopContext()
    }
}

/// Sayfaların kaydırılan alandaki yeri: okuma yeri bununla kaydedilir ve geri açılır.
@MainActor final class MushafLayout {
    private struct Page {
        weak var view: UIView?
        let text: MushafText
    }

    private var pages: [Page] = []

    func set(_ view: UIView, _ text: MushafText) {
        pages.removeAll { $0.view == nil || $0.view === view || $0.text.section.sura == text.section.sura }
        let index = pages.firstIndex { $0.text.section.sura > text.section.sura } ?? pages.count
        pages.insert(Page(view: view, text: text), at: index)
    }

    /// Satırı ekranın bu yüksekliğine getirir, yükseklik verilmezse en üste. `scrolls` kapalıysa yalnızca ölçer.
    /// Satırın vardığı yüksekliği verir; sayfa henüz yerleşmediyse `nil`.
    func show(_ verse: VerseID, offset: Int, at height: CGFloat?, scrolls: Bool, in texts: [MushafText]) -> CGFloat? {
        guard let page = pages.first(where: { $0.text.section.sura == verse.sura }),
              texts.contains(where: { $0 === page.text }),
              let middle = page.text.middle(of: verse, offset: offset),
              let view = page.view, view.bounds.height == page.text.height,
              let scroll = scrollView(of: view), let top = top(of: view, in: scroll) else { return nil }
        if scrolls {
            let inset = scroll.adjustedContentInset
            let end = max(-inset.top, scroll.contentSize.height + inset.bottom - scroll.bounds.height)
            let y = top + middle - (height ?? page.text.lineHeight / 2) - inset.top
            scroll.setContentOffset(CGPoint(x: scroll.contentOffset.x, y: min(end, max(-inset.top, y))), animated: false)
        }
        return top + middle - scroll.contentOffset.y
    }

    /// İçeriğin bu yüksekliğindeki satır; `middle` da içeriğe göredir.
    func line(at y: CGFloat) -> (verse: VerseID, offset: Int, middle: CGFloat)? {
        for page in pages {
            guard let view = page.view, let scroll = scrollView(of: view), let top = top(of: view, in: scroll),
                  y < top + view.bounds.height, let line = page.text.line(atHeight: max(0, y - top)) else { continue }
            return (line.verse, line.offset, top + line.middle)
        }
        return nil
    }

    private func top(of view: UIView, in scroll: UIScrollView) -> CGFloat? {
        guard view.window != nil, view.bounds.height > 0 else { return nil }
        return view.convert(CGPoint.zero, to: scroll).y
    }

    private func scrollView(of view: UIView) -> UIScrollView? {
        var parent = view.superview
        while let current = parent {
            if let scroll = current as? UIScrollView { return scroll }
            parent = current.superview
        }
        return nil
    }
}
