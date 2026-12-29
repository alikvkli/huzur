import CoreGraphics
import Testing
@testable import Vakit

struct PageFoldTests {
    @Test func pageFoldsFromTheLowerLeftCornerToTheRight() {
        let size = CGSize(width: 400, height: 800)
        let flat = PageFold(size: size, progress: 0), done = PageFold(size: size, progress: 1)
        // Başta yalnızca köşeye değer, sonda sayfa bütünüyle kalkmıştır.
        #expect(flat.lifted.allSatisfy { abs($0.x) < 0.01 && abs($0.y - 800) < 0.01 } && flat.front.count >= 4)
        #expect(done.front.allSatisfy { abs($0.x - 400) < 0.01 } && done.lifted.count == 4)
        #expect(done.lifted.allSatisfy { $0.applying(done.reflection).x >= 399.99 })
        let half = PageFold(size: size, progress: 0.5)
        // Alt köşe üst köşeden önde gider; kat çizgisi yansımada yerinde kalır.
        #expect(half.lifted.filter { $0.y == 800 }.map(\.x).max()! > half.lifted.filter { $0.y == 0 }.map(\.x).max()!)
        let center = half.center.applying(half.reflection)
        #expect(abs(center.x - half.center.x) < 0.01 && abs(center.y - half.center.y) < 0.01)
    }
}
