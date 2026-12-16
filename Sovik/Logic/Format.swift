import Foundation

enum Format {
    /// "7 h 32 min"
    static func duration(_ seconds: TimeInterval) -> String {
        let minutes = Int((seconds / 60).rounded())
        let h = minutes / 60, m = minutes % 60
        if h == 0 { return "\(m) min" }
        return m == 0 ? "\(h) h" : "\(h) h \(m) min"
    }

    /// "7:32"
    static func hoursMinutes(_ seconds: TimeInterval) -> String {
        let minutes = Int((seconds / 60).rounded())
        return String(format: "%d:%02d", minutes / 60, minutes % 60)
    }

    /// Minutes as "12 min" or "1:30" for cold rounds under ten minutes.
    static func roundLength(_ minutes: Double, kind: ThermalKind) -> String {
        if kind == .cold {
            let seconds = Int((minutes * 60).rounded())
            return String(format: "%d:%02d", seconds / 60, seconds % 60)
        }
        return "\(number(minutes, digits: minutes.truncatingRemainder(dividingBy: 1) == 0 ? 0 : 1)) min"
    }

    static func number(_ x: Double, digits: Int = 0) -> String {
        x.formatted(.number.precision(.fractionLength(digits)))
    }

    static func signed(_ x: Double, digits: Int = 0) -> String {
        let rounded = (x * pow(10, Double(digits))).rounded() / pow(10, Double(digits))
        let text = number(abs(rounded), digits: digits)
        if rounded > 0 { return "+" + text }
        if rounded < 0 { return "−" + text }
        return text
    }

    static func time(_ date: Date) -> String {
        date.formatted(date: .omitted, time: .shortened)
    }

    static func day(_ date: Date) -> String {
        let cal = Calendar.current
        if cal.isDateInToday(date) { return "Last night" }
        if cal.isDateInYesterday(date) { return "Night before last" }
        return date.formatted(.dateTime.weekday(.wide).day().month(.abbreviated))
    }
}
