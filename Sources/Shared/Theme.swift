import CoreText
import SwiftUI

/// Black and white only, on a dark grey ground (not pitch black). There is no accent colour: a problem
/// is shown as an inverted label, and priority as a solid bar.
enum Ink {
    static let bg = Color(white: 0.11)  // the panel
    static let surface = Color(white: 0.15)  // cards and bars inside the panel
    static let ink = Color(white: 0.96)
    static let muted = Color(white: 0.62)
    static let dim = Color(white: 0.44)
    static let faint = Color(white: 0.26)  // unlit dots, disabled fills
    static let hairline = Color(white: 0.22)
    static let hover = Color(white: 0.18)
}

/// Doto for dot-matrix numerals and headers (capitals only, 22pt and up so the dots stay round),
/// Geist Mono for labels, Geist for task text.
/// All three are variable fonts under the SIL Open Font License, bundled in Resources/Fonts.
enum Typeface {
    private static let wght: UInt32 = 0x7767_6874  // 'wght'
    private static let rond: UInt32 = 0x524F_4E44  // 'ROND'

    static func doto(_ size: CGFloat = 22, weight: CGFloat = 700) -> Font {
        variable("Doto", size, [wght: weight, rond: 100])
    }

    static func mono(_ size: CGFloat, weight: CGFloat = 500) -> Font {
        variable("Geist Mono", size, [wght: weight])
    }

    static func sans(_ size: CGFloat, weight: CGFloat = 400) -> Font {
        variable("Geist", size, [wght: weight])
    }

    private static func variable(_ family: String, _ size: CGFloat, _ axes: [UInt32: CGFloat]) -> Font {
        let variations = Dictionary(
            uniqueKeysWithValues: axes.map { (NSNumber(value: $0.key), NSNumber(value: Double($0.value))) })
        let attributes: [CFString: Any] = [
            kCTFontFamilyNameAttribute: family,
            kCTFontVariationAttribute: variations,
        ]
        let descriptor = CTFontDescriptorCreateWithAttributes(attributes as CFDictionary)
        return Font(CTFontCreateWithFontDescriptor(descriptor, size, nil))
    }
}

/// Fixed row sizes shared by the drop-down's views.
enum Metrics {
    static let taskRow: CGFloat = 32
    static let subtaskRow: CGFloat = 28
    static let completedToggle: CGFloat = 34
    static let add: CGFloat = 40
    static let corner: CGFloat = 16
}
