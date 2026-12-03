import DotdoCore
import SwiftUI

/// dotdo's colours: an indigo-to-violet brand gradient, a warm "dot" colour from the logo, and one
/// colour per project. Text and surfaces come from `Ink` and follow light and dark mode.
enum Brand {
    static let indigo = Color(red: 0.39, green: 0.40, blue: 0.95)  // #6366F2
    static let violet = Color(red: 0.66, green: 0.33, blue: 0.97)  // #A855F7
    static let accent = Color(red: 0.49, green: 0.36, blue: 0.96)  // #7C5CF5, between the two
    static let dot = Color(red: 1.0, green: 0.69, blue: 0.28)      // #FFB047, the logo's dot
    static let green = Color(red: 0.20, green: 0.78, blue: 0.47)
    static let gradient = LinearGradient(colors: [indigo, violet], startPoint: .topLeading, endPoint: .bottomTrailing)
    static let barGradient = LinearGradient(colors: [violet, indigo], startPoint: .top, endPoint: .bottom)

    /// Project colours, given out in creation order so each project keeps its own.
    static let projects: [Color] = [
        Color(red: 0.23, green: 0.51, blue: 0.96),  // blue
        Color(red: 0.93, green: 0.29, blue: 0.60),  // pink
        Color(red: 0.98, green: 0.45, blue: 0.09),  // orange
        Color(red: 0.13, green: 0.77, blue: 0.37),  // green
        Color(red: 0.55, green: 0.36, blue: 0.96),  // violet
        Color(red: 0.08, green: 0.72, blue: 0.65),  // teal
        Color(red: 0.92, green: 0.70, blue: 0.03),  // yellow
        Color(red: 0.94, green: 0.27, blue: 0.27),  // red
    ]

    static func project(_ id: String, in board: Board) -> Color {
        projects[board.colorIndex(of: id) % projects.count]
    }
}

/// Text, lines and surfaces. Everything is derived from `.primary`, so it follows the system's light or
/// dark appearance; red appears only on errors.
enum Ink {
    static let ink = Color.primary
    static let muted = Color.secondary
    static let dim = Color.primary.opacity(0.4)
    static let faint = Color.primary.opacity(0.1)
    static let fill = Color.primary.opacity(0.06)
    static let hairline = Color.primary.opacity(0.1)
    static let hover = Color.primary.opacity(0.08)
    static let selected = Color.primary.opacity(0.12)
    static let accent = Brand.accent
    static let priority = Color.orange
    static let alert = Color.red
}

/// Fixed row sizes shared by the drop-down's views.
enum Metrics {
    static let taskRow: CGFloat = 30
    static let subtaskRow: CGFloat = 26
    static let completedToggle: CGFloat = 28
    static let add: CGFloat = 36
    static let corner: CGFloat = 12
}
