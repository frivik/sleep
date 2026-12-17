import Foundation

/// Progress, sleep effects and long-term trends for sauna and cold plunge.
enum ThermalAnalytics {
    struct WeekBucket: Identifiable, Hashable {
        var weekStart: Date
        var sessions: Int
        var minutes: Double
        var id: Date { weekStart }
    }

    static func weeks(_ sessions: [ThermalEntry], kind: ThermalKind, count: Int, now: Date = .now, calendar: Calendar = .current) -> [WeekBucket] {
        let thisWeek = calendar.dateInterval(of: .weekOfYear, for: now)!.start
        return (0..<count).reversed().map { back in
            let start = calendar.date(byAdding: .weekOfYear, value: -back, to: thisWeek)!
            let end = calendar.date(byAdding: .weekOfYear, value: 1, to: start)!
            let inWeek = sessions.filter { $0.kind == kind && $0.start >= start && $0.start < end }
            return WeekBucket(weekStart: start, sessions: inWeek.count, minutes: inWeek.reduce(0) { $0 + $1.minutes })
        }
    }

    /// Time span of the minutes chart.
    /// What the minutes chart shows: single sessions, or totals per week or month.
    enum HistoryRange: String, CaseIterable, Identifiable {
        case sessions, weeks, months
        var id: String { rawValue }

        var title: String {
            switch self {
            case .sessions: "Sessions"
            case .weeks: "Weeks"
            case .months: "Months"
            }
        }

        var unit: Calendar.Component { self == .months ? .month : .weekOfYear }

        /// Most recent sessions shown one by one.
        static let sessionCount = 12

        /// Weeks or months from the one with your first session to now, so a short history
        /// fills the chart instead of sitting at its right edge. At least 4 weeks / 3 months.
        func count(firstSession: Date?, now: Date = .now, calendar: Calendar = .current) -> Int {
            let (minimum, maximum) = self == .months ? (3, 12) : (4, 13)
            guard let first = firstSession,
                  let a = calendar.dateInterval(of: unit, for: first)?.start,
                  let b = calendar.dateInterval(of: unit, for: now)?.start else { return minimum }
            let elapsed = calendar.dateComponents([unit], from: a, to: b).value(for: unit) ?? 0
            return min(maximum, max(minimum, elapsed + 1))
        }

        /// One bar per session until there are enough weeks for weekly totals to say something.
        static func suggested(sessions: Int, firstSession: Date?, now: Date = .now) -> HistoryRange {
            guard let first = firstSession else { return .sessions }
            return sessions < 10 || now.timeIntervalSince(first) < 42 * 86400 ? .sessions : .weeks
        }
    }

    /// Minutes in one day or week, split by temperature band.
    struct HeatBucket: Identifiable, Hashable {
        var start: Date
        var end: Date
        var sessions: Int
        var minutes: Double
        /// Minutes per band label, in band order; bands without minutes are left out.
        var bands: [BandMinutes]
        var id: Date { start }
    }

    struct BandMinutes: Hashable {
        var label: String
        var minutes: Double
    }

    /// Totals per week or month (not for `.sessions`).
    static func buckets(_ sessions: [ThermalEntry], kind: ThermalKind, range: HistoryRange,
                        now: Date = .now, calendar: Calendar = .current) -> [HeatBucket] {
        let current = calendar.dateInterval(of: range.unit, for: now)!.start
        let first = sessions.filter { $0.kind == kind }.map(\.start).min()
        return (0..<range.count(firstSession: first, now: now, calendar: calendar)).reversed().map { back in
            let start = calendar.date(byAdding: range.unit, value: -back, to: current)!
            let end = calendar.date(byAdding: range.unit, value: 1, to: start)!
            let inside = sessions.filter { $0.kind == kind && $0.start >= start && $0.start < end }
            let bands = kind.bands.compactMap { band -> BandMinutes? in
                let m = inside.filter { band.contains($0.temperature) }.reduce(0) { $0 + $1.minutes }
                return m > 0 ? BandMinutes(label: band.label, minutes: m) : nil
            }
            return HeatBucket(start: start, end: end, sessions: inside.count,
                              minutes: inside.reduce(0) { $0 + $1.minutes }, bands: bands)
        }
    }

    /// Weeks in a row (up to and including this one, or last week if this one isn't done yet) with at least `target` sessions.
    static func streak(_ sessions: [ThermalEntry], kind: ThermalKind, target: Int, now: Date = .now, calendar: Calendar = .current) -> Int {
        guard target > 0 else { return 0 }
        let buckets = weeks(sessions, kind: kind, count: 104, now: now, calendar: calendar)
        var streak = 0
        for (i, bucket) in buckets.reversed().enumerated() {
            if bucket.sessions >= target { streak += 1 }
            else if i == 0 { continue } // this week may still be in progress
            else { break }
        }
        return streak
    }

    struct BandBest: Identifiable, Hashable {
        var band: TemperatureBand
        var longestRound: Double
        var longestSession: Double
        var sessions: Int
        var id: String { band.id }
    }

    static func bests(_ sessions: [ThermalEntry], kind: ThermalKind) -> [BandBest] {
        kind.bands.compactMap { band in
            let inBand = sessions.filter { $0.kind == kind && band.contains($0.temperature) }
            guard !inBand.isEmpty else { return nil }
            return BandBest(band: band, longestRound: inBand.map(\.longestRound).max() ?? 0,
                            longestSession: inBand.map(\.minutes).max() ?? 0, sessions: inBand.count)
        }
    }

    struct ProgressPoint: Identifiable, Hashable {
        var date: Date
        var longestRound: Double
        var total: Double
        var temperature: Double
        var id: Date { date }
    }

    static func progress(_ sessions: [ThermalEntry], kind: ThermalKind) -> [ProgressPoint] {
        sessions.filter { $0.kind == kind }.sorted { $0.start < $1.start }
            .map { ProgressPoint(date: $0.start, longestRound: $0.longestRound, total: $0.minutes, temperature: $0.temperature) }
    }

    // MARK: Effect on sleep

    enum SleepMetric: String, CaseIterable, Identifiable {
        case sleepScore, totalSleep, deep, efficiency, latency, sleepingHeartRate, hrv
        var id: String { rawValue }

        var title: String {
            switch self {
            case .sleepScore: "Sleep score"
            case .totalSleep: "Total sleep"
            case .deep: "Deep sleep"
            case .efficiency: "Efficiency"
            case .latency: "Time to fall asleep"
            case .sleepingHeartRate: "Sleeping heart rate"
            case .hrv: "HRV"
            }
        }

        var unit: String {
            switch self {
            case .sleepScore: "pts"
            case .totalSleep, .deep, .latency: "min"
            case .efficiency: "%"
            case .sleepingHeartRate: "bpm"
            case .hrv: "ms"
            }
        }

        var higherIsBetter: Bool { self != .latency && self != .sleepingHeartRate }

        func value(_ r: NightReport) -> Double? {
            switch self {
            case .sleepScore: Double(r.sleepScore.value)
            case .totalSleep: r.night.totalSleep / 60
            case .deep: r.night.deep / 60
            case .efficiency: r.night.efficiency * 100
            case .latency: r.night.latency.map { $0 / 60 }
            case .sleepingHeartRate: r.night.averageHeartRate
            case .hrv: r.night.hrvValue
            }
        }
    }

    static let minimumNightsPerGroup = 10

    struct Effect: Identifiable {
        var metric: SleepMetric
        var withSession: Int
        var without: Int
        var difference: Stats.Difference?
        /// Nights needed in the smaller group before a difference is shown.
        var needed: Int = ThermalAnalytics.minimumNightsPerGroup
        var id: String { metric.rawValue }
    }

    /// Compares nights after a session (ending within 12 h before sleep) with nights without one.
    /// Nights tagged sick or with alcohol are left out of both groups.
    static func effects(_ reports: [NightReport], kind: ThermalKind) -> [Effect] {
        let clean = reports.filter { !$0.tags.contains(.sick) && !$0.tags.contains(.alcohol) }
        let with = clean.filter { r in r.thermalBefore.contains { $0.kind == kind } }
        let without = clean.filter { r in !r.thermalBefore.contains { $0.kind == kind } }
        return SleepMetric.allCases.map { metric in
            let a = with.compactMap(metric.value)
            let b = without.compactMap(metric.value)
            let diff = (a.count >= minimumNightsPerGroup && b.count >= minimumNightsPerGroup) ? Stats.difference(a, b) : nil
            return Effect(metric: metric, withSession: a.count, without: b.count, difference: diff)
        }
    }

    struct TimingRow: Identifiable {
        var label: String
        var nights: Int
        var sleepScore: Double?
        var deepMinutes: Double?
        var latencyMinutes: Double?
        var id: String { label }
    }

    /// Sauna nights grouped by how long before bed the sauna ended.
    static func timing(_ reports: [NightReport]) -> [TimingRow] {
        let clean = reports.filter { !$0.tags.contains(.sick) && !$0.tags.contains(.alcohol) }
        let groups: [(String, ClosedRange<Double>?)] = [("No sauna", nil), ("Under 1 h before bed", 0...1),
                                                        ("1–3 h before bed", 1.0001...3), ("3–12 h before bed", 3.0001...12)]
        return groups.map { label, range in
            let nights = clean.filter { r in
                guard let h = r.saunaHoursBeforeBed else { return range == nil }
                return range?.contains(h) ?? false
            }
            return TimingRow(label: label, nights: nights.count,
                             sleepScore: Stats.mean(nights.map { Double($0.sleepScore.value) }),
                             deepMinutes: Stats.mean(nights.map { $0.night.deep / 60 }),
                             latencyMinutes: Stats.mean(nights.compactMap { $0.night.latency.map { $0 / 60 } }))
        }
    }

    // MARK: Long term

    enum LongTermMetric: String, CaseIterable, Identifiable {
        case restingHeartRate, hrv, vo2Max, systolic, sleepScore, workoutMinutes
        var id: String { rawValue }

        var title: String {
            switch self {
            case .restingHeartRate: "Resting heart rate"
            case .hrv: "HRV"
            case .vo2Max: "VO₂max"
            case .systolic: "Blood pressure (systolic)"
            case .sleepScore: "Sleep score"
            case .workoutMinutes: "Training (min/week)"
            }
        }

        var unit: String {
            switch self {
            case .restingHeartRate: "bpm"
            case .hrv: "ms"
            case .vo2Max: "ml/kg/min"
            case .systolic: "mmHg"
            case .sleepScore: "pts"
            case .workoutMinutes: "min"
            }
        }

        var evidence: String {
            switch self {
            case .restingHeartRate: "May fall slightly with heat acclimation. Weak evidence."
            case .hrv: "A 2025 trial found no lasting change beyond exercise alone."
            case .vo2Max: "Rose with sauna after training in small trials of runners."
            case .systolic: "Small drop at most; clearer with exercise + sauna and in people with heart risk."
            case .sleepScore: "Not tested in trials yet: your own data is the test."
            case .workoutMinutes: "Shown so you can see if training changed at the same time."
            }
        }

        var study: Study {
            switch self {
            case .restingHeartRate, .hrv: .kirby2021
            case .vo2Max, .systolic, .workoutMinutes: .sauna2022
            case .sleepScore: .haghayegh2019
            }
        }
    }

    struct MonthPoint: Identifiable, Hashable {
        var month: Date
        var saunaMinutesPerWeek: Double
        var value: Double?
        var id: Date { month }
    }

    static func monthly(_ metric: LongTermMetric, snapshot: HealthSnapshot, reports: [NightReport], sessions: [ThermalEntry],
                        months: Int = 12, now: Date = .now, calendar: Calendar = .current) -> [MonthPoint] {
        let thisMonth = calendar.dateInterval(of: .month, for: now)!.start
        return (0..<months).reversed().map { back in
            let start = calendar.date(byAdding: .month, value: -back, to: thisMonth)!
            let end = min(now, calendar.date(byAdding: .month, value: 1, to: start)!)
            let weeksInMonth = max(1, end.timeIntervalSince(start) / (7 * 86400))
            let sauna = sessions.filter { $0.kind == .sauna && $0.start >= start && $0.start < end }.reduce(0) { $0 + $1.minutes } / weeksInMonth
            func avg(_ series: [TimedValue]) -> Double? { Stats.mean(series.filter { $0.date >= start && $0.date < end }.map(\.value)) }
            let inMonth = reports.filter { $0.night.id >= start && $0.night.id < end }
            let value: Double?
            switch metric {
            case .restingHeartRate: value = avg(snapshot.restingHeartRate)
            case .hrv: value = Stats.mean(inMonth.compactMap { $0.night.hrvValue })
            case .vo2Max: value = avg(snapshot.vo2Max)
            case .systolic: value = avg(snapshot.systolic)
            case .sleepScore: value = Stats.mean(inMonth.map { Double($0.sleepScore.value) })
            case .workoutMinutes:
                let minutes = snapshot.workouts.filter { $0.start >= start && $0.start < end }.reduce(0) { $0 + $1.duration / 60 }
                value = snapshot.workouts.isEmpty ? nil : minutes / weeksInMonth
            }
            return MonthPoint(month: start, saunaMinutesPerWeek: sauna, value: value)
        }
    }

    struct BeforeAfter {
        var before: Double
        var after: Double
        var beforeLabel: String
        var afterLabel: String
    }

    /// Average in the 4 weeks before the first sauna vs the 4 weeks after the first 3 weeks of
    /// acclimation (Kirby 2021: most heat adaptation happens in the first 3 weeks).
    static func beforeAfter(_ metric: LongTermMetric, snapshot: HealthSnapshot, reports: [NightReport], sessions: [ThermalEntry]) -> BeforeAfter? {
        guard let first = sessions.filter({ $0.kind == .sauna }).map(\.start).min() else { return nil }
        let day: TimeInterval = 86400
        let beforeRange = first.addingTimeInterval(-28 * day)..<first
        let afterRange = first.addingTimeInterval(21 * day)..<first.addingTimeInterval(49 * day)
        guard afterRange.upperBound <= .now else { return nil }

        func values(_ range: Range<Date>) -> [Double] {
            switch metric {
            case .restingHeartRate: snapshot.restingHeartRate.filter { range.contains($0.date) }.map(\.value)
            case .hrv: reports.filter { range.contains($0.night.id) }.compactMap { $0.night.hrvValue }
            case .vo2Max: snapshot.vo2Max.filter { range.contains($0.date) }.map(\.value)
            case .systolic: snapshot.systolic.filter { range.contains($0.date) }.map(\.value)
            case .sleepScore: reports.filter { range.contains($0.night.id) }.map { Double($0.sleepScore.value) }
            case .workoutMinutes: snapshot.workouts.filter { range.contains($0.start) }.isEmpty ? [] :
                [snapshot.workouts.filter { range.contains($0.start) }.reduce(0) { $0 + $1.duration / 60 } / 4]
            }
        }
        guard let b = Stats.mean(values(beforeRange)), let a = Stats.mean(values(afterRange)) else { return nil }
        return BeforeAfter(before: b, after: a, beforeLabel: "4 weeks before starting", afterLabel: "Weeks 4–7 of sauna")
    }
}
