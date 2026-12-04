import AppKit
import Foundation

guard CommandLine.arguments.count > 1 else {
    fputs("Usage: generate-icon.swift <output-icns-path>\n", stderr)
    exit(1)
}

let outputICNS = URL(fileURLWithPath: CommandLine.arguments[1])
let tempIconset = FileManager.default.temporaryDirectory.appendingPathComponent("DawnMac-\(UUID().uuidString).iconset", isDirectory: true)
try FileManager.default.createDirectory(at: tempIconset, withIntermediateDirectories: true)

func renderIcon(pixelSize: Int) -> NSBitmapImageRep {
    let size = NSSize(width: pixelSize, height: pixelSize)
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: pixelSize,
        pixelsHigh: pixelSize,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    )!
    rep.size = size

    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)

    let s = CGFloat(pixelSize)
    let inset = s * 0.08
    let cardRect = NSRect(x: inset, y: inset, width: s - inset * 2, height: s - inset * 2)
    let cornerRadius = cardRect.width * 0.225
    let cardPath = NSBezierPath(roundedRect: cardRect, xRadius: cornerRadius, yRadius: cornerRadius)

    // Dawn sky-to-sunset gradient background
    let gradient = NSGradient(colors: [
        NSColor(calibratedRed: 0.16, green: 0.36, blue: 0.88, alpha: 1.0),
        NSColor(calibratedRed: 0.45, green: 0.30, blue: 0.86, alpha: 1.0),
        NSColor(calibratedRed: 0.94, green: 0.46, blue: 0.34, alpha: 1.0)
    ])!
    gradient.draw(in: cardPath, angle: -45)

    // Subtle inner highlight border
    NSColor.white.withAlphaComponent(0.24).setStroke()
    cardPath.lineWidth = max(1.0, s * 0.015)
    cardPath.stroke()

    // Draw 2x2 rounded tiles representing Dawn Launcher category grid
    let gridArea = cardRect.insetBy(dx: cardRect.width * 0.21, dy: cardRect.height * 0.21)
    let gap = gridArea.width * 0.12
    let tileSize = (gridArea.width - gap) / 2.0
    let tileRadius = tileSize * 0.26

    let tileColors: [NSColor] = [
        NSColor.white.withAlphaComponent(0.95),
        NSColor(calibratedRed: 1.0, green: 0.86, blue: 0.45, alpha: 0.95),
        NSColor(calibratedRed: 0.65, green: 0.92, blue: 1.0, alpha: 0.95),
        NSColor.white.withAlphaComponent(0.90)
    ]

    let positions: [(CGFloat, CGFloat)] = [
        (gridArea.minX, gridArea.minY + tileSize + gap),
        (gridArea.minX + tileSize + gap, gridArea.minY + tileSize + gap),
        (gridArea.minX, gridArea.minY),
        (gridArea.minX + tileSize + gap, gridArea.minY)
    ]

    for (idx, pos) in positions.enumerated() {
        let tileRect = NSRect(x: pos.0, y: pos.1, width: tileSize, height: tileSize)
        let tilePath = NSBezierPath(roundedRect: tileRect, xRadius: tileRadius, yRadius: tileRadius)
        tileColors[idx].setFill()
        tilePath.fill()
    }

    NSGraphicsContext.restoreGraphicsState()
    return rep
}

let entries: [(String, Int)] = [
    ("icon_16x16.png", 16),
    ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32),
    ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128),
    ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256),
    ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512),
    ("icon_512x512@2x.png", 1024)
]

for (filename, size) in entries {
    let rep = renderIcon(pixelSize: size)
    if let png = rep.representation(using: .png, properties: [:]) {
        try png.write(to: tempIconset.appendingPathComponent(filename))
    }
}

try FileManager.default.createDirectory(at: outputICNS.deletingLastPathComponent(), withIntermediateDirectories: true)
let process = Process()
process.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
process.arguments = ["-c", "icns", tempIconset.path, "-o", outputICNS.path]
try process.run()
process.waitUntilExit()
try? FileManager.default.removeItem(at: tempIconset)
exit(process.terminationStatus)
