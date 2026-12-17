import Foundation

/// Sleep stages as Apple Watch writes them to HealthKit (`HKCategoryValueSleepAnalysis`).
enum SleepStage: String, Codable, CaseIterable {
    case inBed, awake, core, deep, rem, asleep

    var isAsleep: Bool { self == .core || self == .deep || self == .rem || self == .asleep }

    var title: String {
        switch self {
        case .inBed: "In bed"
        case .awake: "Awake"
        case .core: "Core"
        case .deep: "Deep"
        case .rem: "REM"
        case .asleep: "Asleep"
        }
    }

    /// Row in the hypnogram, top to bottom.
    var level: Int {
        switch self {
        case .awake, .inBed: 0
        case .rem: 1
        case .core, .asleep: 2
        case .deep: 3
        }
    }
}

struct StageInterval: Hashable {
    var stage: SleepStage
    var start: Date
    var end: Date
    /// HealthKit source (bundle id) so several apps writing sleep don't get double counted.
    var source: String = "watch"

    var duration: TimeInterval { end.timeIntervalSince(start) }
}

struct TimedValue: Hashable {
    var date: Date
    var value: Double
}

/// Everything read from Apple Health, before it is split into nights.
struct HealthSnapshot {
    var stages: [StageInterval] = []
    var heartRate: [TimedValue] = []          // bpm
    var hrv: [TimedValue] = []                // SDNN, ms (Apple's HRV value)
    var rmssd: [TimedValue] = []              // ms, computed from the beat-to-beat series behind each HRV reading
    var respiratoryRate: [TimedValue] = []    // breaths/min
    var wristTemperature: [TimedValue] = []   // °C, one per night (Series 8+)
    var oxygenSaturation: [TimedValue] = []   // %
    var breathingDisturbances: [TimedValue] = [] // per hour (Series 9+)
    var restingHeartRate: [TimedValue] = []   // bpm, daily
    var vo2Max: [TimedValue] = []             // ml/kg/min
    var systolic: [TimedValue] = []           // mmHg
    var diastolic: [TimedValue] = []          // mmHg
    var workouts: [DateInterval] = []

    var isEmpty: Bool { stages.isEmpty }

    /// Keeps everything that started before `cutoff` and takes the rest from `newer`
    /// (which was read from `cutoff` on), so a refresh only has to read the last few days.
    func merging(_ newer: HealthSnapshot, from cutoff: Date) -> HealthSnapshot {
        func keep(_ old: [TimedValue], _ new: [TimedValue]) -> [TimedValue] {
            old.filter { $0.date < cutoff } + new.filter { $0.date >= cutoff }
        }
        var s = self
        s.stages = stages.filter { $0.start < cutoff } + newer.stages.filter { $0.start >= cutoff }
        s.heartRate = keep(heartRate, newer.heartRate)
        s.hrv = keep(hrv, newer.hrv)
        s.rmssd = keep(rmssd, newer.rmssd)
        s.respiratoryRate = keep(respiratoryRate, newer.respiratoryRate)
        s.wristTemperature = keep(wristTemperature, newer.wristTemperature)
        s.oxygenSaturation = keep(oxygenSaturation, newer.oxygenSaturation)
        s.breathingDisturbances = keep(breathingDisturbances, newer.breathingDisturbances)
        s.restingHeartRate = keep(restingHeartRate, newer.restingHeartRate)
        s.vo2Max = keep(vo2Max, newer.vo2Max)
        s.systolic = keep(systolic, newer.systolic)
        s.diastolic = keep(diastolic, newer.diastolic)
        s.workouts = workouts.filter { $0.start < cutoff } + newer.workouts.filter { $0.start >= cutoff }
        return s
    }
}

/// One main sleep period, with the vitals measured during it.
struct Night: Identifiable, Hashable {
    /// Start of the calendar day you woke up on.
    var id: Date
    var sleepStart: Date
    var sleepEnd: Date
    var inBedStart: Date?
    var inBedEnd: Date?
    var stages: [StageInterval]

    var totalSleep: TimeInterval       // seconds asleep
    var deep: TimeInterval
    var rem: TimeInterval
    var core: TimeInterval
    var awakeAfterOnset: TimeInterval  // WASO
    var awakenings: Int                // awake bouts > 5 min
    var latency: TimeInterval?         // only when "in bed" was recorded

    var lowestHeartRate: Double?
    var lowestHeartRateTime: Date?
    var averageHeartRate: Double?
    /// SDNN, as Apple Health stores it.
    var hrv: Double?
    /// RMSSD from the beat-to-beat readings, when Health has them.
    var rmssd: Double?
    var respiratoryRate: Double?
    var wristTemperature: Double?
    var oxygenAverage: Double?
    var oxygenLowest: Double?
    var breathingDisturbances: Double?

    var day: Date { id }

    /// The HRV value used for scores: RMSSD when available (what sleep research and Oura use), else SDNN.
    var hrvValue: Double? { rmssd ?? hrv }
    var hrvMetric: String? { rmssd != nil ? "RMSSD" : hrv != nil ? "SDNN" : nil }
    var window: TimeInterval { sleepEnd.timeIntervalSince(sleepStart) }

    /// Time asleep / time in bed. Falls back to the first-to-last-sleep window when
    /// "in bed" wasn't recorded (then it only reflects time awake during the night).
    var efficiency: Double {
        let bed: TimeInterval
        if let s = inBedStart, let e = inBedEnd, e > s {
            bed = max(e, sleepEnd).timeIntervalSince(min(s, sleepStart))
        } else {
            bed = window
        }
        guard bed > 0 else { return 0 }
        return min(1, totalSleep / bed)
    }

    var hasInBed: Bool { inBedStart != nil }

    /// Where in the night the lowest heart rate happened: 0 = at sleep onset, 1 = at wake-up.
    var lowestHeartRatePosition: Double? {
        guard let t = lowestHeartRateTime, window > 0 else { return nil }
        return min(1, max(0, t.timeIntervalSince(sleepStart) / window))
    }
}
