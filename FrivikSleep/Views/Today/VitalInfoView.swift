import SwiftUI

/// Plain-language background for each vital, shown when you tap it on Today.
extension Vital {
    var about: String {
        switch self {
        case .sleepingHeartRate:
            "Your average heart rate while asleep. At night your body runs on its \"rest and digest\" system, so heart rate drops well below your daytime level."
        case .lowestHeartRate:
            "The lowest point of your heart rate during the night (an average of 3 readings in a row, so one odd reading doesn't count). When it happens matters too: after a restful evening it usually comes in the first half of the night."
        case .hrv:
            "Heart rate variability: how much the time between heartbeats changes from beat to beat. More variation means your recovery system is in charge, so higher than your normal is good. It differs a lot between people and falls with age, so only your own normal counts."
        case .respiratoryRate:
            "Breaths per minute while asleep. It stays remarkably steady from night to night (most adults are between 12 and 20), which is why even a small rise stands out."
        case .wristTemperature:
            "How your skin temperature at the wrist during sleep differs from your normal. The exact temperature depends on the room and your bedding, so only the change is shown."
        case .oxygen:
            "The share of your red blood cells carrying oxygen. In healthy adults it is usually 95–100 %, at night as well."
        }
    }

    var howMeasured: String {
        switch self {
        case .sleepingHeartRate, .lowestHeartRate:
            "The green light on the back of your Apple Watch measures your pulse every few minutes while you sleep."
        case .hrv:
            "A few times a night your Watch records about a minute of beat-to-beat timing. Frivik Sleep calculates RMSSD from it, the measure sleep research uses. If those readings are missing, it uses Apple's SDNN value instead and says so."
        case .respiratoryRate:
            "Your Watch counts breaths from the tiny movements of your wrist while you lie still asleep."
        case .wristTemperature:
            "Apple Watch Series 8, Ultra and later take a reading every few seconds during sleep. Health keeps one value per night."
        case .oxygen:
            "Your Watch shines red and infrared light into your wrist now and then in the background. Readings fail more often when you move or the band is loose, so some nights have only a few."
        }
    }

    var raisesOrLowers: String {
        switch self {
        case .sleepingHeartRate:
            "Goes up with alcohol, a late or heavy meal, hard or late training, a warm bedroom, stress and the start of an illness. Comes down over weeks as your fitness improves."
        case .lowestHeartRate:
            "Alcohol, late meals and training in the evening raise it and push it later in the night, a sign your body was still busy instead of recovering."
        case .hrv:
            "Drops after alcohol (more with every drink), during illness, stress, poor sleep and after very hard training. Rises with regular exercise, good sleep and calm evenings."
        case .respiratoryRate:
            "Changes little with day-to-day life. A rise of 1 or more breaths per minute over your normal is one of the clearer signs that your body is fighting an infection. Alcohol can raise it slightly."
        case .wristTemperature:
            "Rises with fever and infection, alcohol, a warm room or heavy bedding, and in the second half of the menstrual cycle (by about 0.3 °C). A sauna in the evening can raise it slightly too."
        case .oxygen:
            "Altitude lowers it. A night with repeated low readings can point to breathing pauses in sleep. Watch readings aren't medical-grade, so if you regularly see values under 90 % or snore heavily, talk to a doctor."
        }
    }

    var studies: [Study] {
        switch self {
        case .sleepingHeartRate: [.alavi2022, .mishra2020]
        case .lowestHeartRate: [.benDov2007]
        case .hrv: [.kinnunen2020, .munoz2015, .pietila2018]
        case .respiratoryRate: [.tempredict]
        case .wristTemperature: [.tempredict, .krauchi]
        case .oxygen: []
        }
    }
}

struct VitalInfoView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let reading: VitalReading
    /// The night shown on Today; the chart covers the 30 nights up to it.
    let night: Date

    private var vital: Vital { reading.vital }
    private var digits: Int { vital == .wristTemperature ? 2 : vital == .respiratoryRate ? 1 : 0 }

    private var points: [TrendPoint] {
        model.reports.filter { $0.id <= night && night.timeIntervalSince($0.id) < 30 * 86400 }.compactMap { r in
            guard let x = r.reading(vital) else { return nil }
            if vital == .wristTemperature {
                return x.deviation.map { TrendPoint(date: r.id, value: $0, low: -(x.baseline?.spread ?? 0), high: x.baseline?.spread ?? 0) }
            }
            return TrendPoint(date: r.id, value: x.value, low: x.baseline?.low, high: x.baseline?.high)
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    summary
                    TrendChart(title: "Last 30 nights", unit: vital.unit, points: points,
                               color: vital.higherIsBetter ? Theme.good : Theme.bad,
                               rule: vital == .wristTemperature ? 0 : nil, digits: digits)
                    section("What it is", vital.about)
                    section("How your Watch measures it", vital.howMeasured)
                    section("What moves it", vital.raisesOrLowers)
                    if !vital.studies.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Research").font(.headline)
                            ForEach(vital.studies) { StudyLink(study: $0) }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .card()
                    }
                }
                .padding(.horizontal)
                .padding(.bottom, 24)
            }
            .background(Color(uiColor: .systemGroupedBackground))
            .navigationTitle(vital.title + (reading.metric.map { " (\($0))" } ?? ""))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        .presentationDetents([.large])
    }

    private var summary: some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: vital.symbol).font(.title).foregroundStyle(Theme.accent).frame(width: 36)
            VStack(alignment: .leading, spacing: 4) {
                if vital == .wristTemperature, let dev = reading.deviation {
                    Text("\(Format.signed(dev, digits: 2)) °C").font(.title2.weight(.bold)).monospacedDigit()
                } else {
                    Text("\(Format.number(reading.value, digits: digits)) \(vital.unit)").font(.title2.weight(.bold)).monospacedDigit()
                }
                Text(comparison).font(.subheadline).foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }

    private var comparison: String {
        guard let b = reading.baseline, let dev = reading.deviation else {
            return "Frivik Sleep is still learning your normal; it needs \(Analyzer.minimumBaselineNights) nights with this reading."
        }
        let range = vital == .wristTemperature
            ? "\(Format.signed(-b.spread, digits: 2)) to \(Format.signed(b.spread, digits: 2)) °C"
            : "\(Format.number(b.low, digits: digits))–\(Format.number(b.high, digits: digits)) \(vital.unit)"
        let amount = "\(Format.number(abs(dev), digits: digits)) \(vital.unit)"
        let shift = vital == .wristTemperature || abs(dev) < pow(10, -Double(digits)) ? ""
            : ". This night was \(amount) \(dev < 0 ? "below" : "above") your typical value"
        return "Your usual range is \(range), from the last \(b.count) nights\(shift)."
    }

    private func section(_ title: String, _ text: String) -> some View {
        InfoSection(title: title, text: text)
    }
}

/// Breathing disturbances aren't compared with a personal normal (Apple already judges them), so they get their own sheet.
struct BreathingInfoView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let night: Night

    private var points: [TrendPoint] {
        model.reports.filter { $0.id <= night.id && night.id.timeIntervalSince($0.id) < 30 * 86400 }
            .compactMap { r in r.night.breathingDisturbances.map { TrendPoint(date: r.id, value: $0) } }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(alignment: .top, spacing: 14) {
                        Image(systemName: "wind").font(.title).foregroundStyle(Theme.accent).frame(width: 36)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(Format.number(night.breathingDisturbances ?? 0, digits: 1)).font(.title2.weight(.bold)).monospacedDigit()
                            Text(average.map { "Per hour of sleep. Your average over the last 30 nights is \(Format.number($0, digits: 1))." } ?? "Per hour of sleep.")
                                .font(.subheadline).foregroundStyle(.secondary)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .card()
                    TrendChart(title: "Last 30 nights", unit: "", points: points, color: Theme.accent, bars: true, digits: 1)
                    InfoSection(title: "What it is",
                                text: "Short interruptions in normal breathing while you sleep, counted per hour. A few are normal for everyone. When they happen often, night after night, they can be a sign of sleep apnea, where the airway keeps narrowing or closing during sleep.")
                    InfoSection(title: "How your Watch measures it",
                                text: "Apple Watch Series 9, Ultra 2 and later use the motion sensor to notice the small wrist movements that come with a disturbed breath. Apple looks at 30 nights together and, if it sees signs of moderate to severe sleep apnea, sends a notification. Single nights vary a lot, so look at the trend.")
                    InfoSection(title: "What moves it",
                                text: "Goes up with alcohol and sleeping pills (they relax the throat muscles), sleeping on your back, a blocked nose or cold, and weight gain. Side sleeping, less alcohol in the evening and a clear nose bring it down.")
                    InfoSection(title: "When to see a doctor",
                                text: "If your Watch sends a sleep apnea notification, or you snore loudly, wake up gasping or are sleepy during the day despite enough sleep. A sleep study can say for sure; the Watch can't diagnose it.")
                }
                .padding(.horizontal)
                .padding(.bottom, 24)
            }
            .background(Color(uiColor: .systemGroupedBackground))
            .navigationTitle("Breathing disturbances")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
    }

    private var average: Double? { Stats.mean(points.map(\.value)) }
}

struct InfoSection: View {
    let title: String
    let text: String
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.headline)
            Text(text).font(.subheadline).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }
}
