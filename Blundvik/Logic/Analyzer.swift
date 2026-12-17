import Foundation

/// A sauna or cold session as the analysis sees it (independent of SwiftData).
struct ThermalEntry: Hashable {
    var kind: ThermalKind
    var start: Date
    var end: Date
    var temperature: Double
    var minutes: Double
    var longestRound: Double
}

extension ThermalSession {
    var entry: ThermalEntry {
        ThermalEntry(kind: kind, start: start, end: end, temperature: temperature, minutes: totalMinutes, longestRound: longestRound)
    }
}

/// Vitals compared with the user's own normal.
enum Vital: String, CaseIterable, Identifiable {
    case sleepingHeartRate, lowestHeartRate, hrv, respiratoryRate, wristTemperature, oxygen
    var id: String { rawValue }

    var title: String {
        switch self {
        case .sleepingHeartRate: "Sleeping heart rate"
        case .lowestHeartRate: "Lowest heart rate"
        case .hrv: "HRV"
        case .respiratoryRate: "Breathing rate"
        case .wristTemperature: "Wrist temperature"
        case .oxygen: "Blood oxygen"
        }
    }

    var unit: String {
        switch self {
        case .sleepingHeartRate, .lowestHeartRate: "bpm"
        case .hrv: "ms"
        case .respiratoryRate: "/min"
        case .wristTemperature: "°C"
        case .oxygen: "%"
        }
    }

    var symbol: String {
        switch self {
        case .sleepingHeartRate: "heart.fill"
        case .lowestHeartRate: "arrow.down.heart.fill"
        case .hrv: "waveform.path.ecg"
        case .respiratoryRate: "lungs.fill"
        case .wristTemperature: "thermometer.medium"
        case .oxygen: "drop.degreesign.fill"
        }
    }

    /// Smallest spread used for z-scores, so a very steady baseline doesn't make tiny changes look huge.
    func minimumSpread(center: Double) -> Double {
        switch self {
        case .sleepingHeartRate, .lowestHeartRate: 1.5
        case .hrv: max(3, center * 0.08)
        case .respiratoryRate: 0.4
        case .wristTemperature: 0.15
        case .oxygen: 0.8
        }
    }

    /// Higher is better for HRV and oxygen; lower is better for the others.
    var higherIsBetter: Bool { self == .hrv || self == .oxygen }

    func value(of night: Night) -> Double? {
        switch self {
        case .sleepingHeartRate: night.averageHeartRate
        case .lowestHeartRate: night.lowestHeartRate
        case .hrv: night.hrvValue
        case .respiratoryRate: night.respiratoryRate
        case .wristTemperature: night.wristTemperature
        case .oxygen: night.oxygenAverage
        }
    }
}

struct Baseline: Hashable {
    var center: Double
    var spread: Double
    var count: Int
    var low: Double { center - spread }
    var high: Double { center + spread }
}

struct VitalReading: Identifiable, Hashable {
    var vital: Vital
    var value: Double
    var baseline: Baseline?
    /// "RMSSD" or "SDNN" for HRV.
    var metric: String? = nil
    var id: String { vital.rawValue }

    var z: Double? { baseline.map { ($0.spread > 0) ? (value - $0.center) / $0.spread : 0 } }
    var deviation: Double? { baseline.map { value - $0.center } }
}

struct ScoreComponent: Identifiable, Hashable {
    var id: String
    var title: String
    var score: Double      // 0–100
    var weight: Double
    var detail: String
    var study: Study?
}

struct Score: Hashable {
    var value: Int
    var components: [ScoreComponent]

    init(components: [ScoreComponent], bonus: Double = 0) {
        self.components = components
        let totalWeight = components.reduce(0) { $0 + $1.weight }
        let raw = totalWeight > 0 ? components.reduce(0) { $0 + $1.score * $1.weight } / totalWeight : 0
        value = Int(Stats.clamp(raw + bonus, 0, 100).rounded())
    }

    var label: String {
        switch value {
        case 85...: "Excellent"
        case 70..<85: "Good"
        case 55..<70: "Fair"
        default: "Pay attention"
        }
    }
}

enum IllnessLevel: Int, Comparable, Hashable {
    case none, watch, elevated, high
    static func < (a: Self, b: Self) -> Bool { a.rawValue < b.rawValue }

    var title: String {
        switch self {
        case .none: "No signs of strain"
        case .watch: "Keep an eye on it"
        case .elevated: "Signs of strain"
        case .high: "Strong signs of strain"
        }
    }
}

struct IllnessSignal: Hashable, Identifiable {
    var vital: Vital
    var value: Double
    var deviation: Double
    var z: Double
    var id: String { vital.rawValue }
}

struct IllnessAssessment: Hashable {
    var level: IllnessLevel
    var signals: [IllnessSignal]
    /// Tags or sessions that could explain the signals instead of an infection.
    var explanations: [String]
    var hasBaseline: Bool
}

struct NightReport: Identifiable, Hashable {
    var night: Night
    var sleepScore: Score
    var healthScore: Score
    var illness: IllnessAssessment
    var vitals: [VitalReading]
    var regularity: Double?
    var tags: Set<NightTagKind>
    /// Sessions that ended in the 12 hours before falling asleep.
    var thermalBefore: [ThermalEntry]
    /// Earlier nights the vitals were compared with (up to 60 days back).
    var baselineNights: Int = 0
    var id: Date { night.id }

    /// Baselines are still being learned (under two weeks of nights).
    var isCalibrating: Bool { baselineNights < Analyzer.calibratedNights }

    func reading(_ vital: Vital) -> VitalReading? { vitals.first { $0.vital == vital } }

    /// Hours between the end of the last sauna and falling asleep.
    var saunaHoursBeforeBed: Double? {
        thermalBefore.filter { $0.kind == .sauna }.map { night.sleepStart.timeIntervalSince($0.end) / 3600 }.min()
    }
}

struct AnalysisSettings {
    var age: Int = 35
}

/// Scores every night against the user's own history.
enum Analyzer {
    static let baselineDays = 60
    static let minimumBaselineNights = 7
    /// Nights after which a baseline is considered settled.
    static let calibratedNights = 14

    static func analyze(nights: [Night], tags: [Date: Set<NightTagKind>], sessions: [ThermalEntry],
                        settings: AnalysisSettings = AnalysisSettings(), calendar: Calendar = .current) -> [NightReport] {
        let sorted = nights.sorted { $0.id < $1.id }
        var reports: [NightReport] = []
        reports.reserveCapacity(sorted.count)

        for (index, night) in sorted.enumerated() {
            let nightTags = tags[night.id] ?? []
            let before = sessions.filter { $0.end <= night.sleepStart && night.sleepStart.timeIntervalSince($0.end) < 12 * 3600 }

            // Baseline: earlier nights in the last 60 days, without "sick" tags.
            let from = calendar.date(byAdding: .day, value: -baselineDays, to: night.id)!
            let history = sorted[..<index].filter { $0.id >= from && !(tags[$0.id]?.contains(.sick) ?? false) }

            var readings: [VitalReading] = []
            for vital in Vital.allCases {
                guard let value = vital.value(of: night) else { continue }
                readings.append(VitalReading(vital: vital, value: value, baseline: baseline(vital, history, like: night),
                                             metric: vital == .hrv ? night.hrvMetric : nil))
            }

            let regularity = sleepRegularity(nights: sorted, endingAt: index, calendar: calendar)
            let sleep = sleepScore(night: night, regularity: regularity, readings: readings, settings: settings)

            let previous = reports.last.flatMap { calendar.isDate($0.night.id, inSameDayAs: calendar.date(byAdding: .day, value: -1, to: night.id)!) ? $0 : nil }
            let illness = assessIllness(readings: readings, tags: nightTags, before: before, night: night, previous: previous?.illness)

            let weekScores = reports.suffix(6).filter { night.id.timeIntervalSince($0.night.id) <= 7 * 86400 }.map { Double($0.sleepScore.value) } + [Double(sleep.value)]
            let health = healthScore(sleep: sleep, weekAverage: Stats.mean(weekScores) ?? Double(sleep.value),
                                     readings: readings, sessions: sessions, night: night)

            reports.append(NightReport(night: night, sleepScore: sleep, healthScore: health, illness: illness,
                                       vitals: readings, regularity: regularity, tags: nightTags, thermalBefore: before,
                                       baselineNights: history.count))
        }
        return reports
    }

    /// For HRV the baseline uses the same measure as `night` (RMSSD and SDNN aren't comparable).
    static func baseline(_ vital: Vital, _ history: [Night], like night: Night? = nil) -> Baseline? {
        let values: [Double]
        if vital == .hrv, let night {
            values = history.compactMap { night.rmssd != nil ? $0.rmssd : $0.hrv }
        } else {
            values = history.compactMap { vital.value(of: $0) }
        }
        guard values.count >= minimumBaselineNights, let center = Stats.median(values) else { return nil }
        let spread = max(Stats.robustSD(values) ?? 0, vital.minimumSpread(center: center))
        return Baseline(center: center, spread: spread, count: values.count)
    }

    // MARK: Sleep Regularity Index

    /// Sleep Regularity Index (Phillips et al.) over the last 7 days: the chance of being in the
    /// same state (asleep/awake) 24 hours apart, scaled to −100…100. Uses 5-minute epochs and only
    /// pairs of consecutive days that both have a recorded night.
    static func sleepRegularity(nights: [Night], endingAt index: Int, calendar: Calendar = .current) -> Double? {
        let end = nights[index]
        let window = nights[...index].filter { end.id.timeIntervalSince($0.id) < 7 * 86400 }
        guard window.count >= 4, let first = window.first else { return nil }
        let byDay = Dictionary(window.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })

        // One flag per 5-minute epoch, from 4 h before the first night to a day after the last.
        let epoch: TimeInterval = 300
        let origin = first.sleepStart.addingTimeInterval(-4 * 3600)
        let count = Int(end.sleepEnd.addingTimeInterval(30 * 3600).timeIntervalSince(origin) / epoch) + 1
        var asleep = [Bool](repeating: false, count: max(0, count))
        for night in window {
            for interval in night.stages where interval.stage.isAsleep {
                let a = max(0, Int((interval.start.timeIntervalSince(origin) / epoch).rounded(.up)))
                let b = min(asleep.count, Int((interval.end.timeIntervalSince(origin) / epoch).rounded(.up)))
                if a < b { for i in a..<b { asleep[i] = true } }
            }
        }

        let perDay = Int(86400 / epoch)
        var same = 0, total = 0
        for night in window {
            guard let next = calendar.date(byAdding: .day, value: 1, to: night.id), byDay[next] != nil else { continue }
            let startIndex = Int(night.sleepStart.addingTimeInterval(-4 * 3600).timeIntervalSince(origin) / epoch)
            for i in startIndex..<(startIndex + perDay) where i >= 0 && i + perDay < asleep.count {
                if asleep[i] == asleep[i + perDay] { same += 1 }
                total += 1
            }
        }
        guard total >= 3 * 288 else { return nil }
        return -100 + 200 * Double(same) / Double(total)
    }

    // MARK: Sleep score

    static func sleepScore(night: Night, regularity: Double?, readings: [VitalReading], settings: AnalysisSettings) -> Score {
        var parts: [ScoreComponent] = []
        let hours = night.totalSleep / 3600
        let older = settings.age >= 65

        let durationCurve: [(Double, Double)] = older
            ? [(4, 0), (5, 25), (6, 55), (7, 100), (8, 100), (9, 90), (10, 75)]
            : [(4, 0), (5, 25), (6, 55), (7, 100), (9, 100), (10, 85), (11, 65)]
        parts.append(ScoreComponent(
            id: "duration", title: "Total sleep", score: Stats.interpolate(hours, durationCurve), weight: 30,
            detail: "\(Format.duration(night.totalSleep)) asleep. Aim for \(older ? "7–8" : "7–9") hours.",
            study: .watson2015))

        let eff = night.efficiency
        parts.append(ScoreComponent(
            id: "efficiency", title: "Sleep efficiency", score: Stats.interpolate(eff, [(0.65, 0), (0.75, 45), (0.85, 85), (0.9, 100)]), weight: 15,
            detail: "\(Int((eff * 100).rounded())) % of the night asleep\(night.hasInBed ? "" : " (from first to last sleep; no time in bed recorded)"). Good is 85 % or more.",
            study: .ohayon2017))

        let wasoMinutes = night.awakeAfterOnset / 60
        let continuity = 0.6 * Stats.interpolate(wasoMinutes, [(20, 100), (40, 70), (60, 45), (90, 0)])
            + 0.4 * Stats.interpolate(Double(night.awakenings), [(1, 100), (2, 80), (3, 60), (5, 20)])
        parts.append(ScoreComponent(
            id: "continuity", title: "Staying asleep", score: continuity, weight: 15,
            detail: "\(Int(wasoMinutes.rounded())) min awake during the night, \(night.awakenings) awakening\(night.awakenings == 1 ? "" : "s") over 5 min.",
            study: .ohayon2017))

        if let latency = night.latency {
            let m = latency / 60
            parts.append(ScoreComponent(
                id: "latency", title: "Falling asleep", score: Stats.interpolate(m, [(0, 85), (5, 100), (15, 100), (30, 80), (45, 50), (60, 20)]), weight: 5,
                detail: "\(Int(m.rounded())) min to fall asleep. Good is 30 min or less.",
                study: .ohayon2017))
        }

        if let sri = regularity {
            parts.append(ScoreComponent(
                id: "regularity", title: "Regularity", score: Stats.interpolate(sri, [(40, 0), (60, 45), (75, 80), (85, 100)]), weight: 15,
                detail: "Sleep Regularity Index \(Int(sri.rounded())) over the last week. Regular sleep and wake times matter as much as duration.",
                study: .windred2024))
        }

        // Only when stages were recorded: sleep written as plain "asleep" (older watches, other apps) has none.
        if night.totalSleep > 0, night.deep + night.rem + night.core > 0 {
            // Age norms (Ohayon 2004).
            let deepNorm = settings.age < 30 ? 0.13 : settings.age < 50 ? 0.11 : settings.age < 65 ? 0.09 : 0.07
            let remNorm = settings.age < 65 ? 0.20 : 0.18
            let deepShare = night.deep / night.totalSleep
            let remShare = night.rem / night.totalSleep
            let s = 100 * (0.5 * min(1, deepShare / deepNorm) + 0.5 * min(1, remShare / remNorm))
            parts.append(ScoreComponent(
                id: "stages", title: "Deep and REM sleep", score: s, weight: 10,
                detail: "Deep \(Format.duration(night.deep)) (\(Int((deepShare * 100).rounded())) %), REM \(Format.duration(night.rem)) (\(Int((remShare * 100).rounded())) %). Stages are estimates, so they count little.",
                study: .appleStages))
        }

        if let hr = readings.first(where: { $0.vital == .sleepingHeartRate }), let z = hr.z, let dev = hr.deviation {
            var s = Stats.interpolate(z, [(0, 100), (1, 80), (2, 50), (3, 20)])
            var note = ""
            if let pos = night.lowestHeartRatePosition, pos > 0.85 {
                s = max(0, s - 15)
                note = " Your lowest heart rate came late in the night, a sign your body was still busy recovering."
            }
            parts.append(ScoreComponent(
                id: "heart", title: "Night heart rate", score: s, weight: 10,
                detail: "\(Format.signed(dev, digits: 0)) bpm vs your normal.\(note)",
                study: .benDov2007))
        }

        return Score(components: parts)
    }

    // MARK: Health score

    static func healthScore(sleep: Score, weekAverage: Double, readings: [VitalReading], sessions: [ThermalEntry], night: Night) -> Score {
        var parts: [ScoreComponent] = []
        parts.append(ScoreComponent(id: "sleep", title: "Last night's sleep", score: Double(sleep.value), weight: 35,
                                    detail: "Sleep score \(sleep.value).", study: .ohayon2017))
        parts.append(ScoreComponent(id: "week", title: "Sleep this week", score: weekAverage, weight: 15,
                                    detail: "Average sleep score \(Int(weekAverage.rounded())) over the last 7 nights.", study: .watson2015))

        func add(_ vital: Vital, weight: Double, curve: [(Double, Double)], study: Study, describe: (Double) -> String) {
            guard let r = readings.first(where: { $0.vital == vital }), let z = r.z, let dev = r.deviation else { return }
            parts.append(ScoreComponent(id: vital.rawValue, title: vital.title, score: Stats.interpolate(z, curve), weight: weight,
                                        detail: describe(dev), study: study))
        }
        add(.sleepingHeartRate, weight: 15, curve: [(0, 100), (1, 80), (2, 50), (3, 20)], study: .alavi2022) {
            "\(Format.signed($0, digits: 0)) bpm vs your normal."
        }
        add(.hrv, weight: 15, curve: [(-3, 20), (-2, 50), (-1, 80), (0, 100)], study: .kinnunen2020) {
            "\(Format.signed($0, digits: 0)) ms vs your normal."
        }
        add(.respiratoryRate, weight: 10, curve: [(0.5, 100), (1.5, 60), (3, 10)], study: .tempredict) {
            "\(Format.signed($0, digits: 1)) breaths/min vs your normal."
        }
        if let t = readings.first(where: { $0.vital == .wristTemperature }), let dev = t.deviation {
            parts.append(ScoreComponent(id: "temperature", title: "Wrist temperature",
                                        score: Stats.interpolate(abs(dev), [(0.1, 100), (0.3, 80), (0.5, 50), (1.0, 10)]), weight: 10,
                                        detail: "\(Format.signed(dev, digits: 2)) °C vs your normal.", study: .tempredict))
        }

        // Small bonus for a regular sauna habit (observational evidence, so kept small).
        let weekly = saunaSessionsPerWeek(sessions, endingAt: night.sleepEnd)
        let bonus: Double = weekly >= 4 ? 3 : weekly >= 2 ? 2 : weekly >= 1 ? 1 : 0
        if bonus > 0 {
            parts.append(ScoreComponent(id: "sauna", title: "Sauna habit", score: 100, weight: 0,
                                        detail: "\(Format.number(weekly, digits: 1)) sessions a week over the last 4 weeks: +\(Int(bonus)) points.",
                                        study: .laukkanen2015))
        }
        return Score(components: parts, bonus: bonus)
    }

    static func saunaSessionsPerWeek(_ sessions: [ThermalEntry], endingAt end: Date) -> Double {
        let from = end.addingTimeInterval(-28 * 86400)
        return Double(sessions.filter { $0.kind == .sauna && $0.start >= from && $0.start <= end }.count) / 4
    }

    // MARK: Illness

    static func assessIllness(readings: [VitalReading], tags: Set<NightTagKind>, before: [ThermalEntry],
                              night: Night, previous: IllnessAssessment?) -> IllnessAssessment {
        var signals: [IllnessSignal] = []
        var hasBaseline = false
        for r in readings {
            guard let z = r.z, let dev = r.deviation else { continue }
            hasBaseline = true
            let flagged: Bool
            switch r.vital {
            case .sleepingHeartRate: flagged = z >= 1.5 && dev >= 3
            case .hrv: flagged = z <= -1.5
            case .respiratoryRate: flagged = z >= 1.5 && dev >= 0.8
            case .wristTemperature: flagged = z >= 1.5 && dev >= 0.4
            case .lowestHeartRate, .oxygen: flagged = false
            }
            if flagged { signals.append(IllnessSignal(vital: r.vital, value: r.value, deviation: dev, z: z)) }
        }

        var level: IllnessLevel
        switch signals.count {
        case 3...: level = .high
        case 2: level = (previous?.level ?? .none) >= .elevated ? .high : .elevated
        case 1: level = (previous?.signals.isEmpty == false) ? .watch : .none
        default: level = .none
        }

        var explanations = tags.filter(\.explainsStrain).map(\.title).sorted()
        if let sauna = before.filter({ $0.kind == .sauna }).map({ night.sleepStart.timeIntervalSince($0.end) / 3600 }).min(), sauna < 4 {
            explanations.append("Sauna \(Format.number(sauna, digits: 1)) h before bed")
        }
        if tags.contains(.sick), level < .watch, !signals.isEmpty { level = .watch }
        if !explanations.isEmpty, level > .none, !tags.contains(.sick) {
            level = IllnessLevel(rawValue: level.rawValue - 1) ?? .none
        }
        return IllnessAssessment(level: level, signals: signals, explanations: explanations, hasBaseline: hasBaseline)
    }
}
