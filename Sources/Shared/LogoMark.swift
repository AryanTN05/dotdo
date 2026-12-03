import SwiftUI

/// The dotdo mark: a checkmark followed by a dot, "✓." (dot + do). One geometry in unit coordinates
/// (y down) is used for the app icon, the in-panel logo and the menu bar icon.
enum LogoGeometry {
    static let check: [CGPoint] = [CGPoint(x: 0.23, y: 0.52), CGPoint(x: 0.41, y: 0.69), CGPoint(x: 0.69, y: 0.32)]
    static let checkWidth: CGFloat = 0.1
    static let dot = CGPoint(x: 0.775, y: 0.655)
    static let dotRadius: CGFloat = 0.072
}

/// The check part of the mark, in a square of any size.
struct LogoCheck: Shape {
    func path(in rect: CGRect) -> Path {
        Path { p in
            let points = LogoGeometry.check.map { CGPoint(x: rect.minX + $0.x * rect.width, y: rect.minY + $0.y * rect.height) }
            p.addLines(points)
        }
    }
}

/// The full-colour logo: the mark in white and amber on the brand gradient, in a macOS squircle.
struct LogoMark: View {
    var size: CGFloat = 28

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.225, style: .continuous).fill(Brand.gradient)
            // A soft top highlight, as on macOS app icons.
            RoundedRectangle(cornerRadius: size * 0.225, style: .continuous)
                .fill(LinearGradient(colors: [.white.opacity(0.22), .clear], startPoint: .top, endPoint: .center))
            LogoCheck()
                .stroke(.white, style: StrokeStyle(lineWidth: size * LogoGeometry.checkWidth, lineCap: .round, lineJoin: .round))
                .shadow(color: .black.opacity(0.18), radius: size * 0.02, y: size * 0.01)
            Circle()
                .fill(Brand.dot)
                .frame(width: size * LogoGeometry.dotRadius * 2, height: size * LogoGeometry.dotRadius * 2)
                .position(x: size * LogoGeometry.dot.x, y: size * LogoGeometry.dot.y)
                .shadow(color: .black.opacity(0.18), radius: size * 0.02, y: size * 0.01)
        }
        .frame(width: size, height: size)
    }
}

/// The app icon: the logo on the macOS icon grid (824 of 1024, centred) with a drop shadow.
struct AppIconArt: View {
    var size: CGFloat = 1024

    var body: some View {
        LogoMark(size: size * 824 / 1024)
            .shadow(color: .black.opacity(0.3), radius: size * 0.02, y: size * 0.012)
            .frame(width: size, height: size)
    }
}

/// The iPhone app icon: full-bleed and opaque, because iOS rounds the corners itself.
struct AppIconFullBleed: View {
    var size: CGFloat = 1024

    var body: some View {
        ZStack {
            Rectangle().fill(Brand.gradient)
            Rectangle().fill(LinearGradient(colors: [.white.opacity(0.22), .clear], startPoint: .top, endPoint: .center))
            LogoCheck()
                .stroke(.white, style: StrokeStyle(lineWidth: size * LogoGeometry.checkWidth, lineCap: .round, lineJoin: .round))
                .shadow(color: .black.opacity(0.18), radius: size * 0.02, y: size * 0.01)
            Circle()
                .fill(Brand.dot)
                .frame(width: size * LogoGeometry.dotRadius * 2, height: size * LogoGeometry.dotRadius * 2)
                .position(x: size * LogoGeometry.dot.x, y: size * LogoGeometry.dot.y)
        }
        .frame(width: size, height: size)
    }
}
