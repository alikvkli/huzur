import SwiftUI
import VakitKit

/// Günün göğü: güneş imsaktan şu ana kadar gerçek vakit aralıklarıyla yol alır, gök renk değiştirir.
/// Ufuk çizgisi güneş ve akşam vakitleridir; öncesinde ve sonrasında güneşin yerini hilal alır.
struct SkyScene: View {
    let day: SkyDay
    /// Göğün çizildiği an.
    let time: Date
    /// Durum çubuğunun altında kalan boşluk.
    let topInset: CGFloat
    /// Yol alanının yüksekliği; ekran boyuna göre değişir.
    let canvasHeight: CGFloat
    /// Varışta halkayla işaretlenen sıradaki vakit.
    let highlight: Date?
    /// Başlık satırları: küçük üst yazı, büyük saat, küçük alt yazı (boşsa yer tutar).
    let caption: String
    let clock: String
    let detail: String

    @ScaledMetric(relativeTo: .largeTitle) private var clockSize: CGFloat = 64

    private var horizon: CGFloat { canvasHeight * 0.68 }

    /// Tuval kendi sınırında keser; güneşin halesi yarım kalmasın diye yerleşimi değiştirmeden taşan pay.
    private static let bleed: CGFloat = 52
    private static let sunRadius: CGFloat = 11
    private static let glowRadius: CGFloat = 46

    var body: some View {
        let look = day.look(at: time)
        VStack(spacing: 0) {
            VStack(spacing: 2) {
                Text(caption)
                    .font(.headline)
                    .opacity(0.9)
                Text(clock)
                    .font(.system(size: clockSize, weight: .thin).monospacedDigit())
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .contentTransition(.numericText())
                Text(detail.isEmpty ? " " : detail)
                    .font(.subheadline)
                    .opacity(detail.isEmpty ? 0 : 0.85)
            }
            .foregroundStyle(.white)
            .multilineTextAlignment(.center)
            .shadow(color: .black.opacity(0.18), radius: 8, y: 1)
            .padding(.horizontal, 24)
            .padding(.top, topInset + 12)

            Canvas { context, size in
                context.translateBy(x: 0, y: Self.bleed)
                draw(in: &context, width: size.width)
            }
            .frame(height: canvasHeight + 2 * Self.bleed)
            .padding(.vertical, -Self.bleed)
            .allowsHitTesting(false)
            // Hale başlık yazılarının üstüne değil arkasına düşer.
            .zIndex(-1)
        }
        .padding(.bottom, 32)
        .frame(maxWidth: .infinity)
        .background {
            ZStack(alignment: .bottom) {
                LinearGradient(
                    colors: [look.top.color, look.middle.color, look.bottom.color],
                    startPoint: .top,
                    endPoint: .bottom
                )
                stars(opacity: look.night)
                // Gök, sayfanın zeminine yumuşakça karışır (açık ve koyu görünümde).
                LinearGradient(
                    colors: [Color(.systemBackground).opacity(0), Color(.systemBackground)],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: 56)
            }
        }
    }

    private func stars(opacity: Double) -> some View {
        Canvas { context, size in
            // Sabit konumlar: her çizimde aynı yerde dururlar.
            for index in 0..<28 {
                let x = Double((index * 73 + 19) % 101) / 101 * size.width
                let y = Double((index * 47 + 11) % 89) / 89 * size.height * 0.62
                // Başlık yazılarının arasında yıldız olmasın (noktalama işareti gibi okunuyor).
                if abs(x - size.width / 2) < size.width * 0.3, y < size.height * 0.5 { continue }
                let radius = index % 5 == 0 ? 1.4 : 0.8
                let rect = CGRect(x: x, y: y, width: radius * 2, height: radius * 2)
                context.fill(Path(ellipseIn: rect), with: .color(.white.opacity(index % 3 == 0 ? 0.9 : 0.55)))
            }
        }
        .opacity(opacity)
        .allowsHitTesting(false)
    }

    // MARK: - Yol

    private func point(at date: Date, width: CGFloat) -> CGPoint {
        let inset: CGFloat = 24
        let x = inset + (width - 2 * inset) * day.fraction(date)
        let elevation = day.elevation(date)
        let amplitude = elevation >= 0 ? horizon - 18 : canvasHeight - horizon - 14
        return CGPoint(x: x, y: horizon - elevation * amplitude)
    }

    /// Yolu `time` anında ikiye böler. İki parça da aynı örnek dizisinden gelir ve `time` noktasını paylaşır;
    /// güneş de o noktadadır. Vakit anları örneklere eklidir, işaretler çizginin tam üstünde durur.
    private func paths(width: CGFloat) -> (traveled: Path, remaining: Path) {
        let steps = 160
        let span = day.end.timeIntervalSince(day.start)
        let grid = (0...steps).map { day.start.addingTimeInterval(span * Double($0) / Double(steps)) }
        let dates = (grid + day.moments + [max(time, day.start)]).sorted()
        return (
            line(dates.filter { $0 <= time }, width: width),
            line(dates.filter { $0 >= time }, width: width)
        )
    }

    private func line(_ dates: [Date], width: CGFloat) -> Path {
        Path { path in
            path.addLines(dates.map { point(at: $0, width: width) })
        }
    }

    private func circle(at center: CGPoint, radius: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
    }

    private func draw(in context: inout GraphicsContext, width: CGFloat) {
        var horizonLine = Path()
        horizonLine.move(to: CGPoint(x: 0, y: horizon))
        horizonLine.addLine(to: CGPoint(x: width, y: horizon))
        context.stroke(horizonLine, with: .color(.white.opacity(0.35)), lineWidth: 0.75)

        let paths = paths(width: width)
        context.stroke(
            paths.remaining,
            with: .color(.white.opacity(0.4)),
            style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round, dash: [1, 6])
        )
        context.stroke(
            paths.traveled,
            with: .color(.white.opacity(0.85)),
            style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round)
        )

        let body = point(at: time, width: width)

        for moment in day.moments {
            let p = point(at: moment, width: width)
            // Güneşin altına giren işaret ve halka söner; kenarından taşıp yol güneşin yanında bölünmüş gibi görünmesin.
            let distance = hypot(p.x - body.x, p.y - body.y)
            var marker = context
            marker.opacity = min(max((distance - 15) / 6, 0), 1)
            if moment <= time {
                marker.fill(circle(at: p, radius: 3.5), with: .color(.white))
            } else {
                marker.stroke(circle(at: p, radius: 3.5), with: .color(.white.opacity(0.7)), lineWidth: 1.5)
            }
            if moment == highlight {
                var ring = context
                ring.opacity = min(max((distance - 21) / 6, 0), 1)
                ring.stroke(circle(at: p, radius: 9), with: .color(.white), lineWidth: 1.5)
            }
        }

        let elevation = day.elevation(time)
        // Ufukta güneş ve hilal birbirine geçer.
        let sunAmount = min(max((elevation + 0.25) * 4, 0), 1)

        if sunAmount > 0 {
            let warmth = min(max(elevation / 0.6, 0), 1)
            let color = SkyColor(0xFFB36B).mixed(with: SkyColor(0xFFF6DA), amount: warmth).color
            var layer = context
            layer.opacity = sunAmount
            // Kademeli sönüm: halenin görünür bir dış kenarı olmaz.
            layer.fill(
                circle(at: body, radius: Self.glowRadius),
                with: .radialGradient(
                    Gradient(stops: [
                        .init(color: color.opacity(0.65), location: 0),
                        .init(color: color.opacity(0.4), location: 0.28),
                        .init(color: color.opacity(0.17), location: 0.52),
                        .init(color: color.opacity(0.05), location: 0.76),
                        .init(color: color.opacity(0), location: 1)
                    ]),
                    center: body, startRadius: 0, endRadius: Self.glowRadius
                )
            )
            layer.fill(circle(at: body, radius: Self.sunRadius), with: .color(color))
        }
        if sunAmount < 1 {
            var layer = context
            layer.opacity = 1 - sunAmount
            // Hilalin ağırlık merkezi daire merkezinin sol altındadır; dolu kısmı yolun üstüne gelsin.
            let rect = CGRect(
                x: body.x - Self.sunRadius + 4,
                y: body.y - Self.sunRadius - 1.5,
                width: Self.sunRadius * 2,
                height: Self.sunRadius * 2
            )
            layer.addFilter(.shadow(color: .white.opacity(0.7), radius: 8))
            layer.fill(CrescentShape().path(in: rect), with: .color(.white))
        }
    }
}

// MARK: - Model

/// Bir günün altı vaktinden türetilen yol ve renkler.
struct SkyDay {
    /// İmsak, güneş, öğle, ikindi, akşam, yatsı.
    let moments: [Date]

    var start: Date { moments[0].addingTimeInterval(-45 * 60) }
    var end: Date { moments[5].addingTimeInterval(45 * 60) }

    private var sunrise: Date { moments[1] }
    private var sunset: Date { moments[4] }

    init?(_ moments: [Date]) {
        guard moments.count == 6, zip(moments, moments.dropFirst()).allSatisfy({ $0 < $1 }) else { return nil }
        self.moments = moments
    }

    func clamped(_ date: Date) -> Date { min(max(date, start), end) }

    func fraction(_ date: Date) -> Double {
        date.timeIntervalSince(start) / end.timeIntervalSince(start)
    }

    /// Ufkun üstünde 0...1, altında -1...0.
    func elevation(_ date: Date) -> Double {
        if date < sunrise {
            return -sin(.pi / 2 * sunrise.timeIntervalSince(date) / sunrise.timeIntervalSince(start))
        }
        if date > sunset {
            return -sin(.pi / 2 * date.timeIntervalSince(sunset) / end.timeIntervalSince(sunset))
        }
        return sin(.pi * date.timeIntervalSince(sunrise) / sunset.timeIntervalSince(sunrise))
    }

    struct Look {
        let top: SkyColor
        /// Üst ile alt arasındaki ton; mavi ile turuncu arası grileşmesin.
        let middle: SkyColor
        let bottom: SkyColor
        /// Yıldızların görünürlüğü (0...1).
        let night: Double
    }

    func look(at date: Date) -> Look {
        let keys: [(date: Date, top: UInt32, middle: UInt32, bottom: UInt32, night: Double)] = [
            (start, 0x070A1E, 0x0E1332, 0x1C2250, 1),
            (moments[0], 0x131A45, 0x34356B, 0x72538A, 0.7),
            (sunrise, 0x34538F, 0xA87DA6, 0xF4A672, 0),
            (sunrise.addingTimeInterval(60 * 60), 0x256BC2, 0x5C9EE2, 0xB4D6F4, 0),
            (moments[2], 0x1561C6, 0x3F8CE0, 0x93CAF5, 0),
            (moments[3], 0x1F5DB0, 0x5790D2, 0xC4D6EC, 0),
            (sunset.addingTimeInterval(-60 * 60), 0x2C549C, 0x8F86B8, 0xF3B47A, 0),
            (sunset, 0x303370, 0x9C5C8C, 0xF28C57, 0),
            (moments[5], 0x0F1537, 0x262857, 0x4C386C, 0.8),
            (end, 0x070A1E, 0x0E1332, 0x1C2250, 1)
        ]
        let upper = keys.firstIndex { date <= $0.date } ?? keys.count - 1
        let b = keys[upper]
        let a = keys[max(upper - 1, 0)]
        let span = b.date.timeIntervalSince(a.date)
        let amount = span > 0 ? min(max(date.timeIntervalSince(a.date) / span, 0), 1) : 1
        return Look(
            top: SkyColor(a.top).mixed(with: SkyColor(b.top), amount: amount),
            middle: SkyColor(a.middle).mixed(with: SkyColor(b.middle), amount: amount),
            bottom: SkyColor(a.bottom).mixed(with: SkyColor(b.bottom), amount: amount),
            night: a.night + (b.night - a.night) * amount
        )
    }
}

struct SkyColor {
    var red, green, blue: Double

    init(_ hex: UInt32) {
        red = Double((hex >> 16) & 0xFF) / 255
        green = Double((hex >> 8) & 0xFF) / 255
        blue = Double(hex & 0xFF) / 255
    }

    func mixed(with other: SkyColor, amount: Double) -> SkyColor {
        var result = self
        result.red += (other.red - red) * amount
        result.green += (other.green - green) * amount
        result.blue += (other.blue - blue) * amount
        return result
    }

    var color: Color { Color(red: red, green: green, blue: blue) }
}
