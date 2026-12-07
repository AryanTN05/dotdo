import Foundation

/// Dates as dotdo shows them.
enum Format {
    /// "WED 2 DEC"
    static func dayLabel(_ date: Date) -> String { format("EEE d MMM", date).uppercased() }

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
