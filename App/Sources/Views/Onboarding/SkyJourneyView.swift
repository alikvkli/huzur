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
                draw(in: &context, size: size)
            }
            .frame(height: canvasHeight)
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

    private func path(from start: Date, to end: Date, width: CGFloat) -> Path {
        Path { path in
            let steps = 96
            for step in 0...steps {
                let date = start.addingTimeInterval(end.timeIntervalSince(start) * Double(step) / Double(steps))
                let p = point(at: date, width: width)
                if step == 0 { path.move(to: p) } else { path.addLine(to: p) }
            }
        }
    }

    private func draw(in context: inout GraphicsContext, size: CGSize) {
        var horizonLine = Path()
        horizonLine.move(to: CGPoint(x: 0, y: horizon))
        horizonLine.addLine(to: CGPoint(x: size.width, y: horizon))
        context.stroke(horizonLine, with: .color(.white.opacity(0.35)), lineWidth: 0.75)

        context.stroke(
            path(from: day.start, to: day.end, width: size.width),
            with: .color(.white.opacity(0.35)),
            style: StrokeStyle(lineWidth: 1.5, lineCap: .round, dash: [1, 6])
        )
        if time > day.start {
            context.stroke(
                path(from: day.start, to: time, width: size.width),
                with: .color(.white.opacity(0.85)),
                style: StrokeStyle(lineWidth: 2, lineCap: .round)
            )
        }

        for moment in day.moments {
            let p = point(at: moment, width: size.width)
            let dot = Path(ellipseIn: CGRect(x: p.x - 3.5, y: p.y - 3.5, width: 7, height: 7))
            if moment <= time {
                context.fill(dot, with: .color(.white))
            } else {
                context.stroke(dot, with: .color(.white.opacity(0.7)), lineWidth: 1.5)
            }
            if moment == highlight {
                let ring = Path(ellipseIn: CGRect(x: p.x - 9, y: p.y - 9, width: 18, height: 18))
                context.stroke(ring, with: .color(.white), lineWidth: 1.5)
            }
        }

        let body = point(at: time, width: size.width)
        let elevation = day.elevation(time)
        // Ufukta güneş ve hilal birbirine geçer.
        let sunAmount = min(max((elevation + 0.25) * 4, 0), 1)

        if sunAmount > 0 {
            let warmth = min(max(elevation / 0.6, 0), 1)
            let color = SkyColor(0xFFB36B).mixed(with: SkyColor(0xFFF6DA), amount: warmth).color
            var layer = context
            layer.opacity = sunAmount
            let glow = CGRect(x: body.x - 38, y: body.y - 38, width: 76, height: 76)
            layer.fill(
                Path(ellipseIn: glow),
                with: .radialGradient(
                    Gradient(colors: [color.opacity(0.75), color.opacity(0)]),
                    center: body, startRadius: 4, endRadius: 38
                )
            )
            layer.fill(Path(ellipseIn: CGRect(x: body.x - 11, y: body.y - 11, width: 22, height: 22)), with: .color(color))
        }
        if sunAmount < 1 {
            var layer = context
            layer.opacity = 1 - sunAmount
            let rect = CGRect(x: body.x - 11, y: body.y - 11, width: 22, height: 22)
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
