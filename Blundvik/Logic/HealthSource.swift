import Foundation
import HealthKit

protocol HealthSource {
    func load(days: Int) async throws -> HealthSnapshot
}

/// Reads what the Apple Watch wrote to Apple Health. Read-only: Blundvik never writes to Health.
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
        guard isAvailable else { throw HealthError.unavailable }
        let from = Calendar.current.date(byAdding: .day, value: -days, to: .now)!

        async let stages = sleep(from: from)
        async let hr = quantities(.heartRate, .count().unitDivided(by: .minute()), from: from)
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
        snapshot.stages = try await stages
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
        return snapshot
    }

    private func predicate(from: Date) -> NSPredicate {
        HKQuery.predicateForSamples(withStart: from, end: nil)
    }

    private func quantities(_ id: HKQuantityTypeIdentifier, _ unit: HKUnit, from: Date, scale: Double = 1) async throws -> [TimedValue] {
        let descriptor = HKSampleQueryDescriptor(
            predicates: [.quantitySample(type: HKQuantityType(id), predicate: predicate(from: from))],
            sortDescriptors: [SortDescriptor(\.startDate)]
        )
        do {
            return try await descriptor.result(for: store).map {
                TimedValue(date: $0.startDate, value: $0.quantity.doubleValue(for: unit) * scale)
            }
        } catch let error as HKError where error.code == .errorAuthorizationNotDetermined || error.code == .errorAuthorizationDenied {
            return []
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
