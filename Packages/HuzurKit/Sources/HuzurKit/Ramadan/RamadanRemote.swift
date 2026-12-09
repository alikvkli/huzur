import Foundation

extension RamadanCalendar {
    /// Gömülü onaylı kayıtlarla uzak `ramadan` paketini birleştirir: aynı `hijriYear` için uzak onaylı kayıt
    /// gömülünün yerine geçer, yenileri eklenir. Sonuç `RamadanCalendar(bundled:method:)`'a verilir;
    /// Diyanet dışındaki yöntemlerde yalnızca panel kayıtları kullanılır. Kayıt yoksa Ümmü'l-Kura tahmini kullanılır. (RC-FR-033, RM-FR-002)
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
