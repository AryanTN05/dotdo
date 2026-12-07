import SwiftUI

// Hooks for the README screenshots (scripts/make-docs.sh). In normal use they do nothing: docMode is
// false and a marker only records where its view is.

private struct DocModeKey: EnvironmentKey { static let defaultValue = false }
private struct DocActionsKey: EnvironmentKey { static let defaultValue: String? = nil }

extension EnvironmentValues {
    /// Rendering for the docs: text fields and pop-up menus draw as static look-alikes, because the
    /// off-screen renderer can't draw AppKit-backed controls.
    var docMode: Bool {
        get { self[DocModeKey.self] }
        set { self[DocModeKey.self] = newValue }
    }

    /// The task whose hover icons are drawn in the docs (there is no mouse to hover).
    var docShowActionsFor: String? {
        get { self[DocActionsKey.self] }
        set { self[DocActionsKey.self] = newValue }
    }
}

/// Where a numbered callout's arrow ends, or where its legend entry sits.
struct DocAnchor {
    let bounds: Anchor<CGRect>
    let point: UnitPoint
}

enum DocAnchorID: Hashable {
    case target(String)
    case legend(String)
}

struct DocAnchors: PreferenceKey {
    static let defaultValue: [DocAnchorID: DocAnchor] = [:]
    static func reduce(value: inout [DocAnchorID: DocAnchor], nextValue: () -> [DocAnchorID: DocAnchor]) {
        value.merge(nextValue()) { $1 }
    }
}

extension View {
    /// Marks this view as the target of the README callout named `id`. Adds to markers inside it
    /// rather than replacing them (a marked tab bar still holds the marked settings button).
    func docMarker(_ id: String, at point: UnitPoint = .trailing, if active: Bool = true) -> some View {
        transformAnchorPreference(key: DocAnchors.self, value: .bounds) { value, anchor in
            if active { value[.target(id)] = DocAnchor(bounds: anchor, point: point) }
        }
    }
}
