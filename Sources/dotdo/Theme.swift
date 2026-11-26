import AppKit
import CoreText
import DotdoCore
import SwiftUI

/// Monochrome. Red appears only when something went wrong.
enum Ink {
    static let bg = Color.black
    static let ink = Color(white: 0.96)
    static let muted = Color(white: 0.58)
    static let dim = Color(white: 0.38)
    static let faint = Color(white: 0.2)
    static let hairline = Color(white: 0.16)
    static let hover = Color(white: 0.08)
    static let alert = Color(red: 0.84, green: 0.1, blue: 0.13)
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

enum Fonts {
    static let families = ["Doto", "Geist", "Geist Mono"]

    /// Registers the bundled fonts for this process. Missing fonts are logged; the UI then falls back to system fonts.
    static func register() {
        guard let dir = Bundle.main.resourceURL?.appendingPathComponent("Fonts"),
            let files = try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)
        else {
            NSLog("dotdo: no Fonts folder in the app bundle; using system fonts")
            return
        }
        for file in files where file.pathExtension == "ttf" {
            var error: Unmanaged<CFError>?
            if !CTFontManagerRegisterFontsForURL(file as CFURL, .process, &error) {
                let reason = error?.takeRetainedValue().localizedDescription ?? "unknown error"
                NSLog("dotdo: font %@ not registered: %@", file.lastPathComponent, reason)
            }
        }
        let available = Set(CTFontManagerCopyAvailableFontFamilyNames() as? [String] ?? [])
        for family in families where !available.contains(family) {
            NSLog("dotdo: font family %@ missing after registration; using a system font", family)
        }
    }
}

/// Fixed sizes. The panel's height is computed from these, so views must use the same numbers.
enum Metrics {
    static let pill = CGSize(width: 232, height: 40)
    static let width: CGFloat = 320
    static let pad: CGFloat = 14
    static let header: CGFloat = 36
    static let divider: CGFloat = 14
    static let banner: CGFloat = 26
    static let projectRow: CGFloat = 34
    static let taskRow: CGFloat = 32
    static let add: CGFloat = 40
    static let maxHeight: CGFloat = 520
    static let corner: CGFloat = 22

    @MainActor
    static func size(for screen: Screen, store: Store) -> CGSize {
        let rows: Int
        let rowHeight: CGFloat
        switch screen {
        case .pill:
            return pill
        case .projects:
            rows = store.board.activeProjects.count
            rowHeight = projectRow
        case .project(let id):
            rows = store.board.visibleTasks(in: id, since: store.dayStart).count
            rowHeight = taskRow
        }
        let fixed = pad * 2 + header + divider + add + (store.problems.isEmpty ? 0 : banner)
        return CGSize(width: width, height: min(fixed + CGFloat(max(rows, 1)) * rowHeight, maxHeight))
    }
}
