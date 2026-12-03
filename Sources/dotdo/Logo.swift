import AppKit
import SwiftUI

enum MenuBarGlyph {
    /// The mark alone, as a template image so macOS tints it for light and dark menu bars.
    static func image() -> NSImage {
        let side: CGFloat = 18
        let image = NSImage(size: NSSize(width: side, height: side), flipped: true) { rect in
            NSColor.black.set()
            let check = NSBezierPath()
            for (i, point) in LogoGeometry.check.enumerated() {
                let p = NSPoint(x: point.x * rect.width, y: point.y * rect.height)
                if i == 0 { check.move(to: p) } else { check.line(to: p) }
            }
            check.lineWidth = side * 0.13
            check.lineCapStyle = .round
            check.lineJoinStyle = .round
            check.stroke()
            let r = side * 0.085
            let c = NSPoint(x: LogoGeometry.dot.x * rect.width, y: LogoGeometry.dot.y * rect.height)
            NSBezierPath(ovalIn: NSRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)).fill()
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "dotdo"
        return image
    }
}

#if DEBUG
    /// Writes the app icon's PNGs for an .iconset, then quits. Run by scripts/make-icon.sh.
    @MainActor
    enum IconRenderer {
        static func run(outDir: URL) {
            do {
                try FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)
                for points in [16, 32, 128, 256, 512] {
                    for scale in [1, 2] {
                        let name = scale == 1 ? "icon_\(points)x\(points).png" : "icon_\(points)x\(points)@2x.png"
                        try write(pixels: points * scale, to: outDir.appendingPathComponent(name))
                    }
                }
                try write(pixels: 16, menuBar: true, to: outDir.deletingLastPathComponent().appendingPathComponent("menubar-preview.png"))
                // The iPhone icon: one opaque 1024 px square; iOS rounds the corners.
                let phone = ImageRenderer(content: AppIconFullBleed(size: 1024))
                phone.scale = 1
                phone.isOpaque = true
                guard let image = phone.cgImage,
                    let png = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])
                else { throw CocoaError(.fileWriteUnknown) }
                try png.write(to: outDir.deletingLastPathComponent().appendingPathComponent("ios-icon.png"))
                print("wrote icon PNGs to \(outDir.path)")
                exit(0)
            } catch {
                print("icon: \(error.localizedDescription)")
                exit(1)
            }
        }

        private static func write(pixels: Int, menuBar: Bool = false, to url: URL) throws {
            let image: CGImage?
            if menuBar {
                image = MenuBarGlyph.image().cgImage(forProposedRect: nil, context: nil, hints: nil)
            } else {
                let renderer = ImageRenderer(content: AppIconArt(size: CGFloat(pixels)))
                renderer.scale = 1
                image = renderer.cgImage
            }
            guard let image, let png = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]) else {
                throw CocoaError(.fileWriteUnknown)
            }
            try png.write(to: url)
        }
    }
#endif
