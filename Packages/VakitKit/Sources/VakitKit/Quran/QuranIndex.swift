import Foundation

/// Sure adları ve ayet sayıları: metin inmeden cüz aralığı ve ilerleme bununla gösterilir.
public enum QuranIndex {
    private static let names = (
        "Fâtiha,Bakara,Âl-i İmrân,Nisâ,Mâide,En'âm,A'râf,Enfâl,Tevbe,Yûnus,Hûd,Yûsuf,Ra'd,İbrâhîm,"
            + "Hicr,Nahl,İsrâ,Kehf,Meryem,Tâhâ,Enbiyâ,Hac,Mü'minûn,Nûr,Furkân,Şuarâ,Neml,Kasas,Ankebût,"
            + "Rûm,Lokmân,Secde,Ahzâb,Sebe',Fâtır,Yâsîn,Sâffât,Sâd,Zümer,Mü'min,Fussilet,Şûrâ,Zuhruf,"
            + "Duhân,Câsiye,Ahkâf,Muhammed,Fetih,Hucurât,Kâf,Zâriyât,Tûr,Necm,Kamer,Rahmân,Vâkıa,Hadîd,"
            + "Mücâdele,Haşr,Mümtehine,Saf,Cum'a,Münâfikûn,Tegābün,Talâk,Tahrîm,Mülk,Kalem,Hâkka,Meâric,"
            + "Nûh,Cin,Müzzemmil,Müddessir,Kıyâme,İnsân,Mürselât,Nebe',Nâziât,Abese,Tekvîr,İnfitâr,"
            + "Mutaffifîn,İnşikāk,Burûc,Târık,A'lâ,Gāşiye,Fecr,Beled,Şems,Leyl,Duhâ,İnşirâh,Tîn,Alak,"
            + "Kadir,Beyyine,Zilzâl,Âdiyât,Kâria,Tekâsür,Asr,Hümeze,Fîl,Kureyş,Mâûn,Kevser,Kâfirûn,Nasr,"
            + "Tebbet,İhlâs,Felak,Nâs"
    ).split(separator: ",").map(String.init)

    private static let counts = [
        7, 286, 200, 176, 120, 165, 206, 75, 129, 109, 123, 111, 43, 52, 99, 128, 111, 110, 98, 135, 112,
        78, 118, 64, 77, 227, 93, 88, 69, 60, 34, 30, 73, 54, 45, 83, 182, 88, 75, 85, 54, 53, 89, 59, 37,
        35, 38, 29, 18, 45, 60, 49, 62, 55, 78, 96, 29, 22, 24, 13, 14, 11, 11, 18, 12, 12, 30, 52, 52, 44,
        28, 28, 20, 56, 40, 31, 50, 40, 46, 42, 29, 19, 36, 25, 22, 17, 19, 26, 30, 20, 15, 21, 11, 8, 8,
        19, 5, 8, 8, 11, 11, 8, 3, 9, 5, 4, 7, 3, 6, 3, 5, 4, 5, 6,
    ]

    public static func name(_ sura: Int) -> String { names[sura - 1] }
    public static func verseCount(_ sura: Int) -> Int { counts[sura - 1] }

    public static func label(_ verse: VerseID) -> String { "\(name(verse.sura)) \(verse.ayah)" }

    /// Mushafın başından bu ayete kadar kaç ayet var.
    public static func ordinal(_ verse: VerseID) -> Int { counts.prefix(verse.sura - 1).reduce(0, +) + verse.ayah - 1 }

    public static func lastVerse(ofJuz juz: Int, starts: [VerseID]) -> VerseID {
        guard starts.indices.contains(juz) else { return VerseID(sura: counts.count, ayah: verseCount(counts.count)) }
        let next = starts[juz]
        return next.ayah > 1 ? VerseID(sura: next.sura, ayah: next.ayah - 1)
                             : VerseID(sura: next.sura - 1, ayah: verseCount(next.sura - 1))
    }

    /// Ayetin içinde olduğu cüz.
    public static func juz(of verse: VerseID, starts: [VerseID]) -> Int {
        starts.lastIndex { $0 <= verse }.map { $0 + 1 } ?? 1
    }

    public static func size(ofJuz juz: Int, starts: [VerseID]) -> Int {
        ordinal(lastVerse(ofJuz: juz, starts: starts)) - ordinal(starts[juz - 1]) + 1
    }
}
