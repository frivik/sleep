import Foundation
import SwiftData

enum ThermalKind: String, Codable, CaseIterable, Identifiable {
    case sauna, cold
    var id: String { rawValue }

    var title: String { self == .sauna ? "Sauna" : "Cold plunge" }
    var symbol: String { self == .sauna ? "flame.fill" : "snowflake" }

    var styles: [ThermalStyle] {
        self == .sauna ? [.finnish, .infrared, .steam] : [.plunge, .shower, .openWater]
    }

    var defaultTemperature: Double { self == .sauna ? 80 : 8 }
    var temperatureRange: ClosedRange<Double> { self == .sauna ? 40...120 : 0...25 }

    /// Temperature bands used for personal bests.
    var bands: [TemperatureBand] {
        switch self {
        case .sauna:
            [TemperatureBand(lower: 0, upper: 70, label: "Under 70 °C"),
             TemperatureBand(lower: 70, upper: 80, label: "70–79 °C"),
             TemperatureBand(lower: 80, upper: 90, label: "80–89 °C"),
             TemperatureBand(lower: 90, upper: 200, label: "90 °C and up")]
        case .cold:
            [TemperatureBand(lower: -5, upper: 5, label: "Under 5 °C"),
             TemperatureBand(lower: 5, upper: 10, label: "5–9 °C"),
             TemperatureBand(lower: 10, upper: 15, label: "10–14 °C"),
             TemperatureBand(lower: 15, upper: 100, label: "15 °C and up")]
        }
    }
}

struct TemperatureBand: Hashable, Identifiable {
    var lower: Double
    var upper: Double
    var label: String
    var id: String { label }
    func contains(_ t: Double) -> Bool { t >= lower && t < upper }
}

enum ThermalStyle: String, Codable, CaseIterable, Identifiable {
    case finnish, infrared, steam, plunge, shower, openWater
    var id: String { rawValue }
    var title: String {
        switch self {
        case .finnish: "Finnish"
        case .infrared: "Infrared"
        case .steam: "Steam"
        case .plunge: "Plunge / tub"
        case .shower: "Cold shower"
        case .openWater: "Open water"
        }
    }
}

/// One sauna or cold plunge visit, entered by hand.
@Model
final class ThermalSession {
    var id: UUID = UUID()
    var kindRaw: String = ThermalKind.sauna.rawValue
    var styleRaw: String = ThermalStyle.finnish.rawValue
    var start: Date = Date()
    var temperature: Double = 80
    /// Length of each round, in minutes.
    var rounds: [Double] = []
    /// 1 (hard) – 5 (great), 0 = not rated.
    var feeling: Int = 0
    var note: String = ""
    /// Sample data from "Try with demo data"; removed when demo mode is turned off.
    var isDemo: Bool = false

    init(kind: ThermalKind, style: ThermalStyle? = nil, start: Date = .now, temperature: Double? = nil, rounds: [Double] = [], feeling: Int = 0, note: String = "") {
        self.id = UUID()
        self.kindRaw = kind.rawValue
        self.styleRaw = (style ?? kind.styles[0]).rawValue
        self.start = start
        self.temperature = temperature ?? kind.defaultTemperature
        self.rounds = rounds
        self.feeling = feeling
        self.note = note
    }

    var kind: ThermalKind {
        get { ThermalKind(rawValue: kindRaw) ?? .sauna }
        set { kindRaw = newValue.rawValue }
    }

    var style: ThermalStyle {
        get { ThermalStyle(rawValue: styleRaw) ?? kind.styles[0] }
        set { styleRaw = newValue.rawValue }
    }

    var totalMinutes: Double { rounds.reduce(0, +) }
    var longestRound: Double { rounds.max() ?? 0 }
    /// Rough end time: rounds plus a few minutes between them.
    var end: Date { start.addingTimeInterval((totalMinutes + Double(max(0, rounds.count - 1)) * 5) * 60) }
}

enum NightTagKind: String, Codable, CaseIterable, Identifiable {
    case alcohol, lateMeal, hardTraining, travel, stress, caffeine, period, sick
    case nap, screens, warmRoom, sleepAid, relaxed
    var id: String { rawValue }

    var title: String {
        switch self {
        case .alcohol: "Alcohol"
        case .lateMeal: "Late meal"
        case .hardTraining: "Hard training"
        case .travel: "Travel / jet lag"
        case .stress: "Stress"
        case .caffeine: "Late caffeine"
        case .period: "Period"
        case .sick: "Feeling sick"
        case .nap: "Daytime nap"
        case .screens: "Screens in bed"
        case .warmRoom: "Warm bedroom"
        case .sleepAid: "Sleep aid / melatonin"
        case .relaxed: "Relaxing evening"
        }
    }

    var symbol: String {
        switch self {
        case .alcohol: "wineglass.fill"
        case .lateMeal: "fork.knife"
        case .hardTraining: "dumbbell.fill"
        case .travel: "airplane"
        case .stress: "brain.head.profile"
        case .caffeine: "cup.and.saucer.fill"
        case .period: "drop.fill"
        case .sick: "facemask.fill"
        case .nap: "powersleep"
        case .screens: "iphone"
        case .warmRoom: "thermometer.sun.fill"
        case .sleepAid: "pills.fill"
        case .relaxed: "leaf.fill"
        }
    }

    /// Tags that can raise night heart rate / temperature and so explain an illness warning.
    var explainsStrain: Bool {
        switch self {
        case .alcohol, .lateMeal, .hardTraining, .travel, .stress, .period, .warmRoom: true
        case .sick, .caffeine, .nap, .screens, .sleepAid, .relaxed: false
        }
    }
}

/// What happened before a night, tagged by the user. Keyed by the day you woke up.
@Model
final class NightTag {
    var day: Date = Date()
    var tagsRaw: [String] = []
    var note: String = ""
    var isDemo: Bool = false

    init(day: Date, tags: [NightTagKind] = []) {
        self.day = Calendar.current.startOfDay(for: day)
        self.tagsRaw = tags.map(\.rawValue)
    }

    var tags: Set<NightTagKind> {
        get { Set(tagsRaw.compactMap(NightTagKind.init(rawValue:))) }
        set { tagsRaw = newValue.map(\.rawValue).sorted() }
    }
}

enum FrivikSleepSchema {
    static let models: [any PersistentModel.Type] = [ThermalSession.self, NightTag.self]
}
