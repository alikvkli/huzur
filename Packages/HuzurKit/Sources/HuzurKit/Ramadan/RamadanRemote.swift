import Foundation

extension RamadanCalendar {
    /// Gömülü onaylı kayıtlarla uzak `ramadan` paketini birleştirir: aynı `hijriYear` için uzak onaylı kayıt
    /// gömülünün yerine geçer, yenileri eklenir. Sonuç `RamadanCalendar(bundled:offsets:method:)`'a verilir;
    /// yöntem Diyanet değilse orada yok sayılır. Kayıt yoksa Ümmü'l-Kura tahmini aynen kalır. (RC-FR-033, RM-FR-002)
    public static func mergedPeriods(
        embedded: [RamadanPeriod] = RamadanCalendar.bundledPeriods,
        remote: RamadanBundle?
    ) -> [RamadanPeriod] {
        var byYear = Dictionary(embedded.map { ($0.hijriYear, $0) }, uniquingKeysWith: { first, _ in first })
        var replaced = Set<Int>()
        for year in remote?.years ?? [] where year.reviewed && !replaced.contains(year.hijriYear) {
            byYear[year.hijriYear] = year.period
            replaced.insert(year.hijriYear)
        }
        return byYear.values.sorted { $0.hijriYear < $1.hijriYear }
    }
}

extension RamadanCopy {
    /// Uzak `copy` paketindeki onaylı anahtarları açar. Uzak paket bir anahtarı kapatamaz; uygulamada tanımlı olmayan
    /// anahtarlar yok sayılır. (RC-FR-034, RM-FR-050)
    ///
    /// `RamadanCopy` anahtarları parametreli metin gruplarıdır; uzak `tr` metni bu gruplarda kullanılmaz, yalnızca onay açılır.
    public func merged(with bundle: CopyBundle?) -> RamadanCopy {
        let remoteKeys = (bundle?.reviewedStrings.keys).map { $0.compactMap(Key.init(rawValue:)) } ?? []
        return RamadanCopy(reviewedKeys: reviewedKeys.union(remoteKeys))
    }
}
