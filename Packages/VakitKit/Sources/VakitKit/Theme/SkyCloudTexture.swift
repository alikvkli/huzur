import Foundation

/// Kodla üretilen, yatayda dikişsiz bulut dokusu (fraktal gürültü). Görsel varlık yok, aynı girdi aynı dokuyu verir. (GK-NFR-002)
public struct SkyCloudTexture: Sendable, Hashable {
    public var width: Int
    public var height: Int
    public var seed: UInt64
    /// Gökyüzünün ne kadarı bulutlu (`0...1`).
    public var coverage: Double
    /// Güneş alan üst kenarın rengi.
    public var lit: UInt32
    /// Bulutun alt, gölgeli kısmının rengi.
    public var shadow: UInt32

    public init(width: Int, height: Int, seed: UInt64, coverage: Double, lit: UInt32, shadow: UInt32) {
        self.width = width
        self.height = height
        self.seed = seed
        self.coverage = coverage
        self.lit = lit
        self.shadow = shadow
    }

    /// Ön çarpılmış RGBA8 pikseller, satır satır yukarıdan aşağıya.
    public func pixels() -> [UInt8] {
        guard width > 0, height > 0 else { return [] }
        // Üstündeki yoğunlukla fark gölgelemeyi verir; ilk satırlar için dokunun üstünde pay hesaplanır.
        let reach = max(1, height / 18)
        let density = densityField(extraRows: reach)
        var result = [UInt8](repeating: 0, count: width * height * 4)
        for row in 0..<height {
            for column in 0..<width {
                let index = row * width + column
                let alpha = density[(row + reach) * width + column]
                guard alpha > 0.002 else { continue }
                let near = density[(row + reach / 2) * width + column]
                let far = density[row * width + column]
                // Üst kenarlar aydınlık, kümenin altı ve içi gölgeli.
                let light = min(1, max(0, 0.62 + (alpha - near) * 0.9 + (alpha - far) * 0.7 - alpha * far * 0.3))
                for (offset, shift) in [16, 8, 0].enumerated() {
                    let top = Double((lit >> shift) & 0xFF)
                    let bottom = Double((shadow >> shift) & 0xFF)
                    result[index * 4 + offset] = UInt8(((bottom + (top - bottom) * light) * alpha).rounded())
                }
                result[index * 4 + 3] = UInt8((255 * alpha).rounded())
            }
        }
        return result
    }

    private func densityField(extraRows: Int) -> [Double] {
        let noise = SkyNoise(seed: seed)
        // Az sayıda büyük, enine yayvan küme: Hava Durumu'ndaki gibi iri ve sakin.
        let columns = 4
        let rows = 4.5
        let threshold = 0.68 - 0.3 * min(1, max(0, coverage))
        var field = [Double](repeating: 0, count: width * (height + extraRows))
        for line in 0..<(height + extraRows) {
            let y = Double(line - extraRows) / Double(height) * rows
            for column in 0..<width {
                let x = Double(column) / Double(width) * Double(columns)
                // Hafif bükme kenarları doğal yapar; fazlası mermer desenine döner.
                let warpX = noise.fractal(x: x, y: y + 11.3, period: columns, octaves: 3) - 0.5
                let warpY = noise.fractal(x: x, y: y + 27.9, period: columns, octaves: 3) - 0.5
                let shape = noise.fractal(x: x + 0.5 * warpX, y: y + 0.5 * warpY, period: columns, octaves: 5)
                // Kabarık ayrıntı: gürültünün katlanmış hâli yuvarlak tümsekler üretir.
                let puff = noise.billow(x: x + 0.3 * warpX, y: y + 61.7, period: columns, octaves: 4)
                // Geniş ölçekli alan kümeleri ayırır; aralarda açık gök kalır.
                let cluster = noise.fractal(x: x * 0.5, y: y * 0.5 + 43.1, period: 2, octaves: 2)
                let value = shape + (puff - 0.35) * 0.42 + (cluster - 0.5) * 0.7
                let t = min(1, max(0, (value - threshold) / 0.3))
                field[line * width + column] = t * t * (3 - 2 * t)
            }
        }
        return field
    }
}

/// Yatayda `period` hücrede bir tekrar eden değer gürültüsü.
struct SkyNoise {
    let seed: UInt64

    func value(x: Double, y: Double, period: Int) -> Double {
        let cellX = x.rounded(.down)
        let cellY = y.rounded(.down)
        let fx = x - cellX
        let fy = y - cellY
        let sx = fx * fx * fx * (fx * (fx * 6 - 15) + 10)
        let sy = fy * fy * fy * (fy * (fy * 6 - 15) + 10)
        let ix = Int(cellX)
        let iy = Int(cellY)
        let left = ((ix % period) + period) % period
        let right = (left + 1) % period
        let top = hash(left, iy) + (hash(right, iy) - hash(left, iy)) * sx
        let bottom = hash(left, iy + 1) + (hash(right, iy + 1) - hash(left, iy + 1)) * sx
        return top + (bottom - top) * sy
    }

    /// Katmanlı gürültü (`0...1`).
    func fractal(x: Double, y: Double, period: Int, octaves: Int) -> Double {
        var sum = 0.0
        var amplitude = 0.5
        var total = 0.0
        var frequency = 1
        for _ in 0..<octaves {
            sum += amplitude * value(
                x: x * Double(frequency), y: y * Double(frequency), period: max(1, period) * frequency
            )
            total += amplitude
            amplitude *= 0.52
            frequency *= 2
        }
        return sum / total
    }

    /// Katlanmış gürültü (`0...1`): yuvarlak kabarcıklar.
    func billow(x: Double, y: Double, period: Int, octaves: Int) -> Double {
        var sum = 0.0
        var amplitude = 0.5
        var total = 0.0
        var frequency = 2
        for _ in 0..<octaves {
            let sample = value(x: x * Double(frequency), y: y * Double(frequency), period: max(1, period) * frequency)
            sum += amplitude * abs(2 * sample - 1)
            total += amplitude
            amplitude *= 0.55
            frequency *= 2
        }
        return sum / total
    }

    private func hash(_ x: Int, _ y: Int) -> Double {
        var z = seed &+ UInt64(bitPattern: Int64(x)) &* 0x9E37_79B9_7F4A_7C15
        z = z &+ UInt64(bitPattern: Int64(y)) &* 0xC2B2_AE3D_27D4_EB4F
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        z ^= z >> 31
        return Double(z >> 11) * 0x1.0p-53
    }
}
