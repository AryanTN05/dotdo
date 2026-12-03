import Foundation

/// Dates and greetings as dotdo shows them.
enum Format {
    /// "Good morning", "Good afternoon" or "Good evening".
    static func greeting(_ date: Date) -> String {
        switch Calendar.autoupdatingCurrent.component(.hour, from: date) {
        case 5..<12: return "Good morning"
        case 12..<17: return "Good afternoon"
        default: return "Good evening"
        }
    }

    /// "Wednesday, 2 December"
    static func dayTitle(_ date: Date) -> String { format("EEEE, d MMMM", date) }

    /// "26 Nov"
    static func shortDate(_ date: Date) -> String { format("d MMM", date) }

    private static func format(_ pattern: String, _ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = pattern
        return f.string(from: date)
    }

    /// "Today 14:32", "Mon 09:10" within a week, else "26 Nov".
    static func when(_ date: Date, now: Date) -> String {
        let calendar = Calendar.autoupdatingCurrent
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        if calendar.isDate(date, inSameDayAs: now) {
            f.dateFormat = "HH:mm"
            return "Today \(f.string(from: date))"
        }
        if let days = calendar.dateComponents([.day], from: date, to: now).day, days < 7 {
            f.dateFormat = "EEE HH:mm"
        } else {
            f.dateFormat = "d MMM"
        }
        return f.string(from: date)
    }
}
