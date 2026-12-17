import Foundation
import HealthKit

protocol HealthSource {
    func load(days: Int) async throws -> HealthSnapshot
}

/// Reads what the Apple Watch wrote to Apple Health. Read-only: Frivik Sleep never writes to Health.
final class HealthKitSource: HealthSource {
    static let shared = HealthKitSource()
    private let store = HKHealthStore()

    enum HealthError: LocalizedError {
        case unavailable
        case missingEntitlement

        var errorDescription: String? {
            switch self {
            case .unavailable: "Apple Health isn't available on this device."
            case .missingEntitlement: "This build doesn't include the HealthKit capability. In Xcode, add it under Signing & Capabilities, then build again."
            }
        }
    }

    var isAvailable: Bool { HKHealthStore.isHealthDataAvailable() }

    private var quantityTypes: [HKQuantityTypeIdentifier] {
        var ids: [HKQuantityTypeIdentifier] = [
            .heartRate, .heartRateVariabilitySDNN, .respiratoryRate, .appleSleepingWristTemperature,
            .oxygenSaturation, .restingHeartRate, .vo2Max, .bloodPressureSystolic, .bloodPressureDiastolic,
        ]
        if #available(iOS 18.0, *) { ids.append(.appleSleepingBreathingDisturbances) }
        return ids
    }

    private var readTypes: Set<HKObjectType> {
        var types = Set<HKObjectType>(quantityTypes.map { HKQuantityType($0) })
        types.insert(HKCategoryType(.sleepAnalysis))
        types.insert(HKObjectType.workoutType())
        types.insert(HKSeriesType.heartbeat())
        types.insert(HKCharacteristicType(.dateOfBirth))
        return types
    }

    func requestAuthorization() async throws {
        guard isAvailable else { throw HealthError.unavailable }
        do {
            try await store.requestAuthorization(toShare: [], read: readTypes)
        } catch {
            if (error as NSError).localizedDescription.lowercased().contains("entitlement") { throw HealthError.missingEntitlement }
            throw error
        }
    }

    /// Age from the date of birth in Health, if the user shared it.
    func age() -> Int? {
        guard let birth = try? store.dateOfBirthComponents(), let date = Calendar.current.date(from: birth) else { return nil }
        return Calendar.current.dateComponents([.year], from: date, to: .now).year
    }

    func load(days: Int) async throws -> HealthSnapshot {
        try await load(from: Calendar.current.date(byAdding: .day, value: -days, to: .now)!)
    }

    /// Reads everything that starts at or after `from`.
    func load(from: Date) async throws -> HealthSnapshot {
        guard isAvailable else { throw HealthError.unavailable }

        // Sleep first: heart rate and beat-to-beat data are only read around sleep, which keeps
        // the load fast (a year of all-day heart rate is hundreds of thousands of samples).
        let stages = try await sleep(from: from)
        let windows = Self.sleepWindows(stages)

        async let hr = quantities(.heartRate, .count().unitDivided(by: .minute()), from: from, within: windows)
        async let hrv = quantities(.heartRateVariabilitySDNN, .secondUnit(with: .milli), from: from)
        async let resp = quantities(.respiratoryRate, .count().unitDivided(by: .minute()), from: from)
        async let temp = quantities(.appleSleepingWristTemperature, .degreeCelsius(), from: from)
        async let spo2 = quantities(.oxygenSaturation, .percent(), from: from, scale: 100)
        async let rhr = quantities(.restingHeartRate, .count().unitDivided(by: .minute()), from: from)
        async let vo2 = quantities(.vo2Max, HKUnit(from: "ml/kg*min"), from: from)
        async let sys = quantities(.bloodPressureSystolic, .millimeterOfMercury(), from: from)
        async let dia = quantities(.bloodPressureDiastolic, .millimeterOfMercury(), from: from)
        async let workouts = workouts(from: from)

        var snapshot = HealthSnapshot()
        snapshot.stages = stages
        snapshot.heartRate = try await hr
        snapshot.hrv = try await hrv
        snapshot.respiratoryRate = try await resp
        snapshot.wristTemperature = try await temp
        snapshot.oxygenSaturation = try await spo2
        snapshot.restingHeartRate = try await rhr
        snapshot.vo2Max = try await vo2
        snapshot.systolic = try await sys
        snapshot.diastolic = try await dia
        snapshot.workouts = try await workouts
        if #available(iOS 18.0, *) {
            snapshot.breathingDisturbances = (try? await quantities(.appleSleepingBreathingDisturbances, .count(), from: from)) ?? []
        }
        snapshot.rmssd = (try? await rmssd(from: from, within: windows)) ?? []
        return snapshot
    }

    /// Calls `handler` whenever new sleep data arrives in Health while the app is running
    /// (the Watch usually syncs last night a few minutes after you wake up).
    func observeSleep(_ handler: @escaping @Sendable () -> Void) {
        guard isAvailable, observer == nil else { return }
        let query = HKObserverQuery(sampleType: HKCategoryType(.sleepAnalysis), predicate: nil) { _, completion, error in
            if error == nil { handler() }
            completion()
        }
        observer = query
        store.execute(query)
    }
    private var observer: HKObserverQuery?

    /// Sleep periods padded by an hour on each side, merged where they overlap.
    static func sleepWindows(_ stages: [StageInterval]) -> [DateInterval] {
        let pad: TimeInterval = 3600
        var result: [DateInterval] = []
        for s in stages.filter({ $0.stage != .inBed && $0.end > $0.start }).sorted(by: { $0.start < $1.start }) {
            let start = s.start.addingTimeInterval(-pad), end = s.end.addingTimeInterval(pad)
            if let last = result.last, start <= last.end {
                result[result.count - 1] = DateInterval(start: last.start, end: max(last.end, end))
            } else {
                result.append(DateInterval(start: start, end: end))
            }
        }
        return result
    }

    private func predicate(from: Date) -> NSPredicate {
        HKQuery.predicateForSamples(withStart: from, end: nil)
    }

    private func predicate(within windows: [DateInterval]) -> NSPredicate {
        NSCompoundPredicate(orPredicateWithSubpredicates: windows.map {
            HKQuery.predicateForSamples(withStart: $0.start, end: $0.end, options: .strictStartDate)
        })
    }

    private func quantities(_ id: HKQuantityTypeIdentifier, _ unit: HKUnit, from: Date, within windows: [DateInterval]? = nil,
                            scale: Double = 1) async throws -> [TimedValue] {
        // Many windows go in batches, so no single query gets a huge predicate.
        let predicates: [NSPredicate]
        if let windows {
            let recent = windows.filter { $0.end > from }
            predicates = stride(from: 0, to: recent.count, by: 40).map { i in
                NSCompoundPredicate(andPredicateWithSubpredicates: [predicate(from: from), predicate(within: Array(recent[i..<min(i + 40, recent.count)]))])
            }
        } else {
            predicates = [predicate(from: from)]
        }
        var result: [TimedValue] = []
        do {
            for p in predicates {
                let descriptor = HKSampleQueryDescriptor(
                    predicates: [.quantitySample(type: HKQuantityType(id), predicate: p)],
                    sortDescriptors: [SortDescriptor(\.startDate)]
                )
                result += try await descriptor.result(for: store).map {
                    TimedValue(date: $0.startDate, value: $0.quantity.doubleValue(for: unit) * scale)
                }
            }
        } catch let error as HKError where error.code == .errorAuthorizationNotDetermined || error.code == .errorAuthorizationDenied {
            return []
        }
        return result.sorted { $0.date < $1.date }
    }

    // MARK: RMSSD

    /// RMSSD for every beat-to-beat series recorded around sleep. Each series is read once and cached.
    private func rmssd(from: Date, within windows: [DateInterval]) async throws -> [TimedValue] {
        let recent = windows.filter { $0.end > from }
        guard !recent.isEmpty else { return [] }
        var cache = RMSSDCache.load()
        var result: [TimedValue] = []
        for i in stride(from: 0, to: recent.count, by: 40) {
            let p = NSCompoundPredicate(andPredicateWithSubpredicates: [predicate(from: from), predicate(within: Array(recent[i..<min(i + 40, recent.count)]))])
            let query = HKSampleQueryDescriptor(predicates: [.sample(type: HKSeriesType.heartbeat(), predicate: p)],
                                                sortDescriptors: [SortDescriptor(\.startDate)])
            for case let series as HKHeartbeatSeriesSample in try await query.result(for: store) {
                let key = series.uuid.uuidString
                let value: Double
                if let cached = cache[key] {
                    value = cached
                } else {
                    value = HRVMath.rmssd(try await beats(of: series)) ?? -1
                    cache[key] = value
                }
                if value > 0 { result.append(TimedValue(date: series.startDate, value: value)) }
            }
        }
        RMSSDCache.save(cache)
        return result
    }

    private func beats(of series: HKHeartbeatSeriesSample) async throws -> [HRVMath.Beat] {
        try await withCheckedThrowingContinuation { continuation in
            var beats: [HRVMath.Beat] = []
            let query = HKHeartbeatSeriesQuery(heartbeatSeries: series) { _, time, gap, done, error in
                if let error { continuation.resume(throwing: error); return }
                beats.append(HRVMath.Beat(time: time, precededByGap: gap))
                if done { continuation.resume(returning: beats) }
            }
            store.execute(query)
        }
    }

    private func sleep(from: Date) async throws -> [StageInterval] {
        let descriptor = HKSampleQueryDescriptor(
            predicates: [.categorySample(type: HKCategoryType(.sleepAnalysis), predicate: predicate(from: from))],
            sortDescriptors: [SortDescriptor(\.startDate)]
        )
        return try await descriptor.result(for: store).compactMap { sample in
            let stage: SleepStage
            switch HKCategoryValueSleepAnalysis(rawValue: sample.value) {
            case .inBed: stage = .inBed
            case .awake: stage = .awake
            case .asleepCore: stage = .core
            case .asleepDeep: stage = .deep
            case .asleepREM: stage = .rem
            case .asleepUnspecified: stage = .asleep
            default: return nil
            }
            return StageInterval(stage: stage, start: sample.startDate, end: sample.endDate,
                                 source: sample.sourceRevision.source.bundleIdentifier)
        }
    }

    private func workouts(from: Date) async throws -> [DateInterval] {
        let descriptor = HKSampleQueryDescriptor(
            predicates: [.workout(predicate(from: from))],
            sortDescriptors: [SortDescriptor(\.startDate)]
        )
        return try await descriptor.result(for: store).map { DateInterval(start: $0.startDate, end: max($0.startDate, $0.endDate)) }
    }
}

/// RMSSD per heartbeat series (by sample id), so each series is only read from Health once.
/// −1 marks a series that was too noisy to use.
enum RMSSDCache {
    private static var url: URL {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0].appendingPathComponent("rmssd.json")
    }

    static func load() -> [String: Double] {
        (try? JSONDecoder().decode([String: Double].self, from: Data(contentsOf: url))) ?? [:]
    }

    static func save(_ cache: [String: Double]) {
        try? JSONEncoder().encode(cache).write(to: url, options: .atomic)
    }
}
