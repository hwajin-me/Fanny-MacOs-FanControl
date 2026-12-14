// Draws app_icon.png from the same fan shape that the app uses. Run from the repository root:
//   swiftc tools/app-icon/main.swift Views/FanArtwork.swift -o .build/app-icon && .build/app-icon app_icon.png
import AppKit

let side = 1024
let space = CGColorSpace(name: CGColorSpace.sRGB)!
let context = CGContext(
    data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: 0,
    space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
)!

func color(_ red: CGFloat, _ green: CGFloat, _ blue: CGFloat, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(colorSpace: space, components: [red, green, blue, alpha])!
}

func gradient(_ colors: [CGColor], _ locations: [CGFloat]) -> CGGradient {
    CGGradient(colorsSpace: space, colors: colors as CFArray, locations: locations)!
}

// macOS icon grid: an 824-point rounded square centred in a 1024-point canvas.
let tile = CGRect(x: 100, y: 100, width: 824, height: 824)
let tilePath = CGPath(roundedRect: tile, cornerWidth: 186, cornerHeight: 186, transform: nil)
let center = CGPoint(x: 512, y: 512)

context.saveGState()
context.setShadow(offset: CGSize(width: 0, height: -10), blur: 24, color: color(0, 0, 0, 0.3))
context.addPath(tilePath)
context.setFillColor(color(0.05, 0.35, 0.75))
context.fillPath()
context.restoreGState()

context.saveGState()
context.addPath(tilePath)
context.clip()
context.drawLinearGradient(
    gradient([color(0.30, 0.83, 0.90), color(0.09, 0.50, 0.93), color(0.13, 0.22, 0.72)], [0, 0.5, 1]),
    start: CGPoint(x: 300, y: 924), end: CGPoint(x: 724, y: 100), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
)

// Glass disc behind the blades.
let disc = FanArtwork.circle(center: center, radius: 322)
context.addPath(disc)
context.setFillColor(color(1, 1, 1, 0.14))
context.fillPath()
context.addPath(FanArtwork.circle(center: center, radius: 320))
context.setStrokeColor(color(1, 1, 1, 0.4))
context.setLineWidth(5)
context.strokePath()

// Blades.
let blades = FanArtwork.blades(style: .round, center: center, radius: 290, count: 5, rotation: .pi / 2)
context.saveGState()
context.setShadow(offset: CGSize(width: 0, height: -12), blur: 28, color: color(0.02, 0.1, 0.4, 0.45))
context.beginTransparencyLayer(auxiliaryInfo: nil)
context.addPath(blades)
context.clip()
context.drawLinearGradient(
    gradient([color(1, 1, 1), color(0.80, 0.92, 1)], [0, 1]),
    start: CGPoint(x: 512, y: 802), end: CGPoint(x: 512, y: 222), options: []
)
context.endTransparencyLayer()
context.restoreGState()

// Hub.
context.addPath(FanArtwork.circle(center: center, radius: 58))
context.setFillColor(color(1, 1, 1))
context.fillPath()
context.addPath(FanArtwork.circle(center: center, radius: 24))
context.setFillColor(color(0.09, 0.50, 0.93))
context.fillPath()
context.restoreGState()

// Light catching the upper edge of the tile.
context.saveGState()
context.addPath(tilePath.copy(strokingWithWidth: 8, lineCap: .round, lineJoin: .round, miterLimit: 1))
context.clip()
context.addPath(tilePath)
context.clip()
context.drawLinearGradient(
    gradient([color(1, 1, 1, 0.65), color(1, 1, 1, 0.05), color(1, 1, 1, 0.2)], [0, 0.5, 1]),
    start: CGPoint(x: 512, y: 924), end: CGPoint(x: 512, y: 100), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
)
context.restoreGState()

let output = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "app_icon.png"
let data = NSBitmapImageRep(cgImage: context.makeImage()!).representation(using: .png, properties: [:])!
try data.write(to: URL(fileURLWithPath: output))
