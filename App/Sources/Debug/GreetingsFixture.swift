#if DEBUG
import AVFoundation
import CryptoKit
import HuzurKit
import UIKit

/// `-uiTestGreetingsFixture`: ağsız örnek `greetings` paketi. Görselleri ve kısa videoyu cihazda üretip
/// `GreetingFileStore` önbelleğine sha256 adıyla yazar; uygulama onları indirilmiş dosya gibi okur.
enum GreetingsFixture {
    static var isEnabled: Bool { ProcessInfo.processInfo.arguments.contains("-uiTestGreetingsFixture") }
    /// Düşük Veri Modu benzetimi (AC-10).
    static var isLowData: Bool { ProcessInfo.processInfo.arguments.contains("-uiTestGreetingsLowData") }

    /// 24 öğe (sayfalama için 20'den fazla); ikincisi videodur.
    static func seedBundle() -> Data? {
        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Greetings", isDirectory: true)
        let colors: [UIColor] = [.systemTeal, .systemIndigo, .systemBrown, .systemGreen]
        var items: [[String: Any]] = []
        for number in 1...24 {
            let color = colors[(number - 1) % colors.count]
            var item: [String: Any] = [
                "id": "fixture-\(number)", "category": number == 2 ? "kandil" : "cuma",
                "width": 540, "height": 960, "color": "#2F4F45",
                "alt": "Örnek tebrik \(number)", "sortOrder": number,
            ]
            if number == 2 {
                guard let video = makeVideo(),
                      let videoRef = store(video, as: "mp4", in: caches.appendingPathComponent("videos")),
                      let poster = store(image(number, color, scale: 1), as: "jpg", in: caches.appendingPathComponent("images"))
                else { return nil }
                item.merge(["type": "video", "durationMs": 3000, "video": videoRef, "poster": poster]) { $1 }
            } else {
                let folder = caches.appendingPathComponent("images")
                guard let full = store(image(number, color, scale: 1), as: "jpg", in: folder),
                      let thumb = store(image(number, color, scale: 0.5), as: "jpg", in: folder)
                else { return nil }
                item.merge(["type": "image", "full": full, "thumb": thumb]) { $1 }
            }
            items.append(item)
        }
        return try? JSONSerialization.data(withJSONObject: [
            "categories": [
                ["key": "cuma", "name": "Cuma", "sortOrder": 1],
                ["key": "kandil", "name": "Kandil", "sortOrder": 2],
            ],
            "items": items,
        ])
    }

    private static func store(_ data: Data, as ext: String, in folder: URL) -> [String: Any]? {
        let sha = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try data.write(to: folder.appendingPathComponent("\(sha).\(ext)"))
        } catch { return nil }
        return ["sha256": sha, "bytes": data.count]
    }

    private static func image(_ number: Int, _ color: UIColor, scale: CGFloat) -> Data {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let size = CGSize(width: 540 * scale, height: 720 * scale)
        return UIGraphicsImageRenderer(size: size, format: format).jpegData(withCompressionQuality: 0.8) { context in
            color.setFill()
            context.fill(CGRect(origin: .zero, size: size))
            let text = "Örnek\n\(number)" as NSString
            let style = NSMutableParagraphStyle()
            style.alignment = .center
            text.draw(
                in: CGRect(x: 0, y: size.height * 0.35, width: size.width, height: size.height * 0.4),
                withAttributes: [
                    .font: UIFont.boldSystemFont(ofSize: 64 * scale),
                    .foregroundColor: UIColor.white,
                    .paragraphStyle: style,
                ]
            )
        }
    }

    /// 3 sn, sessiz: soldan sağa ilerleyen beyaz şerit.
    private static func makeVideo() -> Data? {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("greetings-fixture.mp4")
        try? FileManager.default.removeItem(at: url)
        let width = 360, height = 640
        guard let writer = try? AVAssetWriter(outputURL: url, fileType: .mp4) else { return nil }
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: width, AVVideoHeightKey: height,
        ])
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32ARGB,
            kCVPixelBufferWidthKey as String: width, kCVPixelBufferHeightKey as String: height,
        ])
        writer.add(input)
        guard writer.startWriting() else { return nil }
        writer.startSession(atSourceTime: .zero)
        for frame in 0..<30 {
            while !input.isReadyForMoreMediaData { Thread.sleep(forTimeInterval: 0.01) }
            guard let pool = adaptor.pixelBufferPool else { return nil }
            var buffer: CVPixelBuffer?
            CVPixelBufferPoolCreatePixelBuffer(nil, pool, &buffer)
            guard let buffer else { return nil }
            CVPixelBufferLockBaseAddress(buffer, [])
            if let base = CVPixelBufferGetBaseAddress(buffer) {
                let row = CVPixelBufferGetBytesPerRow(buffer)
                let pixels = base.assumingMemoryBound(to: UInt8.self)
                for y in 0..<height {
                    for x in 0..<width {
                        let value: UInt8 = abs(x - frame * width / 30) < 20 ? 255 : 70
                        let offset = y * row + x * 4
                        pixels[offset] = 255
                        pixels[offset + 1] = value
                        pixels[offset + 2] = value
                        pixels[offset + 3] = value
                    }
                }
            }
            CVPixelBufferUnlockBaseAddress(buffer, [])
            adaptor.append(buffer, withPresentationTime: CMTime(value: CMTimeValue(frame), timescale: 10))
        }
        input.markAsFinished()
        let done = DispatchSemaphore(value: 0)
        writer.finishWriting { done.signal() }
        done.wait()
        return try? Data(contentsOf: url)
    }
}
#endif
