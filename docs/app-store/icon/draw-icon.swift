// Uygulama ikonunu üretir: swift docs/app-store/icon/draw-icon.swift App/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png
import CoreGraphics
import ImageIO
import Foundation
import UniformTypeIdentifiers

func c(_ hex: UInt32) -> CGColor {
    CGColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
}
let s = 1024
let ctx = CGContext(data: nil, width: s, height: s, bitsPerComponent: 8, bytesPerRow: 0,
                    space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
ctx.translateBy(x: 0, y: CGFloat(s)); ctx.scaleBy(x: 1, y: -1) // y aşağı, SVG ile aynı
ctx.setFillColor(c(0x0E1424)); ctx.fill(CGRect(x: 0, y: 0, width: s, height: s))
let horizon: CGFloat = 640
ctx.saveGState()
ctx.clip(to: CGRect(x: 0, y: 0, width: CGFloat(s), height: horizon))
ctx.setFillColor(c(0xE8C27A))
ctx.fillEllipse(in: CGRect(x: 512 - 250, y: horizon - 250, width: 500, height: 500))
ctx.restoreGState()
ctx.setFillColor(c(0xE9ECF4))
ctx.fill(CGRect(x: 152, y: horizon, width: 720, height: 28))
let url = URL(fileURLWithPath: CommandLine.arguments[1])
let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)!
CGImageDestinationAddImage(dest, ctx.makeImage()!, nil)
CGImageDestinationFinalize(dest)
