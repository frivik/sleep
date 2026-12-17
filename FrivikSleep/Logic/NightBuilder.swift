import Foundation

/// Turns raw Apple Health samples into nights.
enum NightBuilder {
    /// Gap between sleep samples that still counts as the same night.
    static let sessionGap: TimeInterval = 2 * 3600
    /// Shorter sleep periods are treated as naps and skipped.
    static let minimumMainSleep: TimeInterval = 3 * 3600
    /// Awake bouts longer than this count as an awakening (NSF sleep quality marker).
    static let awakeningThreshold: TimeInterval = 5 * 60

    static func build(from snapshot: HealthSnapshot, calendar: Calendar = .current) -> [Night] {
        let sleepIntervals = snapshot.stages.filter { $0.stage != .inBed && $0.end > $0.start }
        let inBed = snapshot.stages.filter { $0.stage == .inBed }.sorted { $0.start < $1.start }

        // Build sessions separately per source, then keep the best one per wake-up day.
        var bestPerDay: [Date: [StageInterval]] = [:]
        for (_, intervals) in Dictionary(grouping: sleepIntervals, by: \.source) {
            for session in sessions(intervals.sorted { $0.start < $1.start }) {
                let asleep = asleepTime(session)
                guard asleep >= minimumMainSleep, let end = session.map(\.end).max() else { continue }
                let day = calendar.startOfDay(for: end)
                if let existing = bestPerDay[day] {
                    let existingAsleep = asleepTime(existing)
                    let detail = Set(session.map(\.stage)).count
                    let existingDetail = Set(existing.map(\.stage)).count
                    if (detail, asleep) > (existingDetail, existingAsleep) { bestPerDay[day] = session }
                } else {
                    bestPerDay[day] = session
                }
            }
        }

        let heartRate = snapshot.heartRate.sorted { $0.date < $1.date }
        let hrv = snapshot.hrv.sorted { $0.date < $1.date }
        let rmssd = snapshot.rmssd.sorted { $0.date < $1.date }
        let resp = snapshot.respiratoryRate.sorted { $0.date < $1.date }
        let temp = snapshot.wristTemperature.sorted { $0.date < $1.date }
        let spo2 = snapshot.oxygenSaturation.sorted { $0.date < $1.date }
        let disturbances = snapshot.breathingDisturbances.sorted { $0.date < $1.date }

        return bestPerDay.map { day, session in
            makeNight(day: day, session: session, inBed: inBed,
                      heartRate: heartRate, hrv: hrv, rmssd: rmssd, resp: resp, temp: temp, spo2: spo2, disturbances: disturbances)
        }
        .sorted { $0.id < $1.id }
    }

    /// Splits sorted intervals into sessions separated by long gaps.
    static func sessions(_ sorted: [StageInterval]) -> [[StageInterval]] {
        var result: [[StageInterval]] = []
        var current: [StageInterval] = []
        var currentEnd = Date.distantPast
        for interval in sorted {
            if !current.isEmpty, interval.start.timeIntervalSince(currentEnd) > sessionGap {
                result.append(current)
                current = []
            }
            currentEnd = current.isEmpty ? interval.end : max(currentEnd, interval.end)
            current.append(interval)
        }
        if !current.isEmpty { result.append(current) }
        return result
    }

    static func asleepTime(_ intervals: [StageInterval]) -> TimeInterval {
        intervals.filter { $0.stage.isAsleep }.reduce(0) { $0 + $1.duration }
    }

    private static func makeNight(day: Date, session: [StageInterval], inBed: [StageInterval],
                                  heartRate: [TimedValue], hrv: [TimedValue], rmssd: [TimedValue], resp: [TimedValue],
                                  temp: [TimedValue], spo2: [TimedValue], disturbances: [TimedValue]) -> Night {
        let asleepIntervals = session.filter { $0.stage.isAsleep }.sorted { $0.start < $1.start }
        let sleepStart = asleepIntervals.first?.start ?? session[0].start
        let sleepEnd = asleepIntervals.map(\.end).max() ?? session[0].end

        func total(_ stage: SleepStage) -> TimeInterval {
            session.filter { $0.stage == stage }.reduce(0) { $0 + $1.duration }
        }
        let totalSleep = asleepTime(session)

        // Awake time between first and last sleep, including gaps without data.
        var awakenings = 0
        var cursor = sleepStart
        var awakeBout: TimeInterval = 0
        for interval in asleepIntervals {
            if interval.start > cursor {
                awakeBout += interval.start.timeIntervalSince(cursor)
            }
            if interval.end > cursor {
                if awakeBout > awakeningThreshold { awakenings += 1 }
                awakeBout = 0
                cursor = interval.end
            }
        }
        let waso = max(0, (sleepEnd.timeIntervalSince(sleepStart)) - totalSleep)

        // "In bed" (from the Sleep schedule / Sleep Focus) around this night.
        let bedCandidates = inBed.filter { $0.end > sleepStart.addingTimeInterval(-3 * 3600) && $0.start < sleepEnd.addingTimeInterval(3600) }
        let inBedStart = bedCandidates.map(\.start).min()
        let inBedEnd = bedCandidates.map(\.end).max()
        var latency: TimeInterval?
        if let s = inBedStart {
            let l = sleepStart.timeIntervalSince(s)
            if l >= 0, l < 3 * 3600 { latency = l }
        }

        // Vitals during sleep.
        let hrValues = Array(values(heartRate, from: sleepStart, to: sleepEnd))
        var lowest: Double?
        var lowestTime: Date?
        if !hrValues.isEmpty {
            // Lowest 3-sample average, to ignore single noisy readings.
            let k = min(3, hrValues.count)
            for i in 0...(hrValues.count - k) {
                let avg = hrValues[i..<(i + k)].map(\.value).reduce(0, +) / Double(k)
                if lowest == nil || avg < lowest! {
                    lowest = avg
                    lowestTime = hrValues[i + k / 2].date
                }
            }
        }

        let spo2Values = values(spo2, from: sleepStart, to: sleepEnd).map(\.value)

        return Night(
            id: day,
            sleepStart: sleepStart,
            sleepEnd: sleepEnd,
            inBedStart: inBedStart,
            inBedEnd: inBedEnd,
            stages: session.sorted { $0.start < $1.start },
            totalSleep: totalSleep,
            deep: total(.deep),
            rem: total(.rem),
            core: total(.core),
            awakeAfterOnset: waso,
            awakenings: awakenings,
            latency: latency,
            lowestHeartRate: lowest,
            lowestHeartRateTime: lowestTime,
            averageHeartRate: mean(hrValues.map(\.value)),
            hrv: mean(values(hrv, from: sleepStart, to: sleepEnd).map(\.value)),
            rmssd: mean(values(rmssd, from: sleepStart, to: sleepEnd).map(\.value)),
            respiratoryRate: mean(values(resp, from: sleepStart, to: sleepEnd).map(\.value)),
            wristTemperature: closest(temp, to: sleepEnd, from: sleepStart.addingTimeInterval(-3 * 3600), to: sleepEnd.addingTimeInterval(6 * 3600)),
            oxygenAverage: mean(spo2Values),
            oxygenLowest: spo2Values.min(),
            breathingDisturbances: closest(disturbances, to: sleepEnd, from: sleepStart.addingTimeInterval(-3 * 3600), to: sleepEnd.addingTimeInterval(12 * 3600))
        )
    }

    // MARK: Helpers on sorted series

    static func values(_ series: [TimedValue], from start: Date, to end: Date) -> ArraySlice<TimedValue> {
        let lo = lowerBound(series, start)
        var hi = lo
        while hi < series.count, series[hi].date <= end { hi += 1 }
        return series[lo..<hi]
    }

    static func lowerBound(_ series: [TimedValue], _ date: Date) -> Int {
        var lo = 0, hi = series.count
        while lo < hi {
            let mid = (lo + hi) / 2
            if series[mid].date < date { lo = mid + 1 } else { hi = mid }
        }
        return lo
    }

    static func closest(_ series: [TimedValue], to target: Date, from start: Date, to end: Date) -> Double? {
        values(series, from: start, to: end).min { abs($0.date.timeIntervalSince(target)) < abs($1.date.timeIntervalSince(target)) }?.value
    }

    static func mean<C: Collection>(_ values: C) -> Double? where C.Element == Double {
        values.isEmpty ? nil : values.reduce(0, +) / Double(values.count)
    }
}
