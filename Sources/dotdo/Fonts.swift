import AppKit
import CoreText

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
