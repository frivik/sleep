import Foundation
import SwiftData

/// Deterministic random numbers so demo data looks the same on every launch.
struct SeededRandom: RandomNumberGenerator {
    private var state: UInt64
    init(seed: UInt64) { state = seed }
    mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
    mutating func normal(_ mean: Double = 0, _ sd: Double = 1) -> Double {
        let u1 = Double.random(in: Double.ulpOfOne..<1, using: &self)
        let u2 = Double.random(in: 0..<1, using: &self)
        return mean + sd * (-2 * log(u1)).squareRoot() * cos(2 * .pi * u2)
    }
}

/// Eight months of made-up Apple Watch data plus sauna and cold sessions, so the app can be tried
/// in the simulator or without a watch. Includes a cold that starts two nights ago.
enum DemoData {
    static let days = 240
    /// Days before today on which a sauna habit started.
    static let saunaStartDaysAgo = 150

    struct Plan {
        var snapshot: HealthSnapshot
        var sessions: [ThermalSession]
        var tags: [(Date, [NightTagKind])]
    }

    static func make(now: Date = .now, calendar: Calendar = .current) -> Plan {
        var rng = SeededRandom(seed: 42)
        // Separate generator for the everyday tags, so adding them didn't change the rest of the demo.
        var tagRng = SeededRandom(seed: 7)
        var snapshot = HealthSnapshot()
        var sessions: [ThermalSession] = []
        var tags: [(Date, [NightTagKind])] = []
        let today = calendar.startOfDay(for: now)

        for daysAgo in stride(from: days, through: 0, by: -1) {
            let wakeDay = calendar.date(byAdding: .day, value: -daysAgo, to: today)!
            let eveningDay = calendar.date(byAdding: .day, value: -1, to: wakeDay)!
            let weekday = calendar.component(.weekday, from: eveningDay) // 1 = Sunday
            let weekend = weekday == 6 || weekday == 7
            let progress = Double(days - daysAgo) / Double(days) // 0 → 1 over the period
            let saunaPhase = daysAgo <= saunaStartDaysAgo

            // Sauna on Tue/Thu (and Sun later on), cold plunge after it from a month in.
            var saunaEnd: Date?
            if saunaPhase, weekday == 3 || weekday == 5 || (weekday == 1 && daysAgo < 90) {
                let weeksIn = Double(saunaStartDaysAgo - daysAgo) / 7
                let roundLength = min(16, 8 + weeksIn * 0.5 + rng.normal(0, 0.8)).rounded()
                let hour = weekday == 1 ? 16.0 : 19.0
                let start = eveningDay.addingTimeInterval(hour * 3600 + rng.normal(0, 1200))
                let temp = (min(90, 78 + weeksIn * 0.6) + rng.normal(0, 2)).rounded()
                let rounds = [roundLength, roundLength, max(5, roundLength - 3)]
                let sauna = ThermalSession(kind: .sauna, style: .finnish, start: start, temperature: temp, rounds: rounds,
                                           feeling: Int.random(in: 3...5, using: &rng))
                sauna.isDemo = true
                sessions.append(sauna)
                saunaEnd = sauna.end
                if daysAgo < saunaStartDaysAgo - 30 {
                    let weeksCold = Double(saunaStartDaysAgo - 30 - daysAgo) / 7
                    let seconds = min(180, 45 + weeksCold * 9 + rng.normal(0, 10)).rounded()
                    let cold = ThermalSession(kind: .cold, style: .plunge, start: sauna.end.addingTimeInterval(300),
                                              temperature: (8 + rng.normal(0, 1.5)).rounded(), rounds: [seconds / 60],
                                              feeling: Int.random(in: 2...5, using: &rng))
                    cold.isDemo = true
                    sessions.append(cold)
                }
            }

            // Lifestyle tags.
            var nightTags: [NightTagKind] = []
            if weekday == 7, rng.normal() > -0.3 { nightTags.append(.alcohol) }
            if weekday == 2 || weekday == 4, rng.normal() > 0.8 { nightTags.append(.hardTraining) }
            let everyday = daysAgo > 2 // keep the demo cold at the end free of other explanations
            if everyday, !weekend, Double.random(in: 0..<1, using: &tagRng) < 0.18 { nightTags.append(.caffeine) }
            if everyday, Double.random(in: 0..<1, using: &tagRng) < 0.2 { nightTags.append(.screens) }
            if everyday, !weekend, Double.random(in: 0..<1, using: &tagRng) < 0.1 { nightTags.append(.stress) }
            if everyday, Double.random(in: 0..<1, using: &tagRng) < 0.08 { nightTags.append(.lateMeal) }
            if everyday, weekend, Double.random(in: 0..<1, using: &tagRng) < 0.3 { nightTags.append(.relaxed) }
            let alcohol = nightTags.contains(.alcohol)
            let caffeine = nightTags.contains(.caffeine), screens = nightTags.contains(.screens)
            let stress = nightTags.contains(.stress), lateMeal = nightTags.contains(.lateMeal)

            // Illness: a cold building up over the last three nights.
            let illness: Double = daysAgo <= 2 ? [1.0, 0.75, 0.35][daysAgo] : 0
            if daysAgo == 0 { nightTags.append(.sick) }
            if !nightTags.isEmpty { tags.append((wakeDay, nightTags)) }

            // Bedtime and duration.
            let bedHour = (weekend ? 23.6 : 23.0) + rng.normal(0, saunaPhase ? 0.3 : 0.45)
            let latency = (max(3, rng.normal(saunaEnd != nil ? 9 : 13, 5)) + (caffeine ? 12 : 0) + (screens ? 8 : 0) + (stress ? 6 : 0)) * 60
            let inBedStart = eveningDay.addingTimeInterval(bedHour * 3600)
            let sleepStart = inBedStart.addingTimeInterval(latency)
            var duration = rng.normal(weekend ? 7.6 : 7.1, 0.5) * 3600
            duration -= alcohol ? 1200 : 0
            duration -= (caffeine ? 1500 : 0) + (screens ? 900 : 0) + (stress ? 1200 : 0)
            duration += illness * 2400
            let sleepEnd = sleepStart.addingTimeInterval(duration)

            snapshot.stages.append(StageInterval(stage: .inBed, start: inBedStart, end: sleepEnd.addingTimeInterval(300), source: "demo.phone"))
            let saunaBonus = saunaEnd.map { sleepStart.timeIntervalSince($0) < 4 * 3600 } ?? false
            snapshot.stages += hypnogram(from: sleepStart, to: sleepEnd, deepBoost: (saunaBonus ? 0.12 : 0) - (alcohol ? 0.15 : 0) - (caffeine ? 0.12 : 0) - (lateMeal ? 0.06 : 0),
                                         awakenings: (alcohol ? 3 : Int.random(in: 0...2, using: &rng)) + (stress ? 1 : 0), rng: &rng)

            // Vitals.
            let fitness = saunaPhase ? Double(saunaStartDaysAgo - daysAgo) / Double(saunaStartDaysAgo) : 0
            let baseHR = 54 - fitness * 2 + (alcohol ? 6 : 0) + illness * 7 + (lateMeal ? 3 : 0) + (stress ? 2 : 0) + rng.normal(0, 1)
            var t = sleepStart
            while t < sleepEnd {
                let pos = t.timeIntervalSince(sleepStart) / duration
                let curve = alcohol ? (1 - pos) * 4 : (pos < 0.4 ? -pos * 8 : -3.2 + (pos - 0.4) * 6)
                snapshot.heartRate.append(TimedValue(date: t, value: (baseHR + curve + rng.normal(0, 1.2)).rounded()))
                t = t.addingTimeInterval(300 + rng.normal(0, 30))
            }
            let baseHRV = 46 + fitness * 4 - (alcohol ? 14 : 0) - illness * 15 - (stress ? 6 : 0) - (lateMeal ? 4 : 0)
            for i in 0..<4 {
                let hrv = max(12, rng.normal(baseHRV, 6))
                let at = sleepStart.addingTimeInterval(Double(i) * duration / 4 + 1800)
                snapshot.hrv.append(TimedValue(date: at, value: hrv))
                // 1-minute RMSSD runs a little above SDNN at night.
                snapshot.rmssd.append(TimedValue(date: at, value: max(10, hrv * 1.12 + Double.random(in: -4...4, using: &tagRng))))
                snapshot.respiratoryRate.append(TimedValue(date: sleepStart.addingTimeInterval(Double(i) * duration / 4 + 900),
                                                           value: rng.normal(14.4 + illness * 1.6 + (alcohol ? 0.4 : 0), 0.25)))
                snapshot.oxygenSaturation.append(TimedValue(date: sleepStart.addingTimeInterval(Double(i) * duration / 4 + 1200),
                                                            value: min(100, rng.normal(96.5, 0.8)).rounded()))
            }
            snapshot.wristTemperature.append(TimedValue(date: sleepStart, value: rng.normal(34.9 + illness * 0.7 + (alcohol ? 0.15 : 0) + (saunaBonus ? 0.1 : 0), 0.1)))
            snapshot.breathingDisturbances.append(TimedValue(date: sleepEnd, value: max(0, rng.normal(alcohol ? 6 : 3, 1))))

            // Daily metrics.
            snapshot.restingHeartRate.append(TimedValue(date: wakeDay.addingTimeInterval(12 * 3600), value: (baseHR + 4 + rng.normal(0, 1)).rounded()))
            if daysAgo % 6 == 0 {
                snapshot.vo2Max.append(TimedValue(date: wakeDay.addingTimeInterval(10 * 3600), value: 43.5 + fitness * 2.5 + progress * 0.3 + rng.normal(0, 0.4)))
            }
            if daysAgo % 10 == 0 {
                let date = wakeDay.addingTimeInterval(8 * 3600)
                snapshot.systolic.append(TimedValue(date: date, value: (126 - fitness * 4 + rng.normal(0, 3)).rounded()))
                snapshot.diastolic.append(TimedValue(date: date, value: (81 - fitness * 2 + rng.normal(0, 2)).rounded()))
            }
            if weekday == 2 || weekday == 4 || weekday == 6 {
                let start = wakeDay.addingTimeInterval(18 * 3600)
                snapshot.workouts.append(DateInterval(start: start, duration: rng.normal(60, 10) * 60))
            }
        }
        return Plan(snapshot: snapshot, sessions: sessions, tags: tags)
    }

    /// 90-minute cycles: more deep sleep early, more REM later, with a few awakenings.
    private static func hypnogram(from start: Date, to end: Date, deepBoost: Double, awakenings: Int, rng: inout SeededRandom) -> [StageInterval] {
        var result: [StageInterval] = []
        let total = end.timeIntervalSince(start)
        let awakeAt = (0..<awakenings).map { _ in Double.random(in: 0.2...0.9, using: &rng) }.sorted()
        var t = start
        var cycle = 0
        func add(_ stage: SleepStage, _ seconds: Double) {
            let e = min(end, t.addingTimeInterval(seconds))
            guard e > t else { return }
            if seconds < 180, stage != .awake, !result.isEmpty {
                result[result.count - 1].end = e // too short to matter: extend the previous stage
            } else {
                result.append(StageInterval(stage: stage, start: t, end: e))
            }
            t = e
        }
        var nextAwake = 0
        while t < end {
            let pos = t.timeIntervalSince(start) / total
            if nextAwake < awakeAt.count, pos >= awakeAt[nextAwake] {
                add(.awake, rng.normal(7, 3) * 60)
                nextAwake += 1
            }
            let deepShare = max(0.02, 0.32 * (1 - pos) * (1 + deepBoost) - 0.05)
            let remShare = 0.12 + 0.25 * pos
            let length = 90 * 60 + rng.normal(0, 600)
            add(.core, length * 0.35)
            add(.deep, length * deepShare)
            add(.core, length * (0.65 - deepShare - remShare))
            add(.rem, length * remShare)
            cycle += 1
        }
        return result
    }

    @MainActor
    static func insert(_ plan: Plan, into context: ModelContext) {
        remove(from: context)
        plan.sessions.forEach { context.insert($0) }
        for (day, kinds) in plan.tags {
            let tag = NightTag(day: day, tags: kinds)
            tag.isDemo = true
            context.insert(tag)
        }
        try? context.save()
    }

    @MainActor
    static func remove(from context: ModelContext) {
        try? context.delete(model: ThermalSession.self, where: #Predicate { $0.isDemo })
        try? context.delete(model: NightTag.self, where: #Predicate { $0.isDemo })
        try? context.save()
    }
}
