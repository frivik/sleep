import SwiftUI
import Charts

struct TrendsView: View {
    @Environment(AppModel.self) private var model
    @State private var range = 30

    private var reports: [NightReport] {
        guard let last = model.reports.last?.night.id else { return [] }
        let from = last.addingTimeInterval(-Double(range) * 86400)
        return model.reports.filter { $0.night.id > from }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Picker("Range", selection: $range) {
                        Text("2 weeks").tag(14)
                        Text("Month").tag(30)
                        Text("3 months").tag(90)
                        Text("Year").tag(365)
                    }
                    .pickerStyle(.segmented)

                    if reports.isEmpty {
                        EmptyCard(symbol: "chart.xyaxis.line", title: "No data yet", text: "Trends appear once Frivik Sleep has a few nights of sleep.")
                    } else {
                        averages
                        TrendChart(title: "Sleep score", unit: "", points: reports.map { .init(date: $0.night.id, value: Double($0.sleepScore.value)) },
                                   color: Theme.accent, domain: 0...100)
                        TrendChart(title: "Total sleep", unit: "h", points: reports.map { .init(date: $0.night.id, value: $0.night.totalSleep / 3600) },
                                   color: Theme.accentSecondary, rule: 7, ruleLabel: "7 h", bars: true, digits: 1)
                        TrendChart(title: "Time awake during the night", unit: "min",
                                   points: reports.map { .init(date: $0.night.id, value: $0.night.awakeAfterOnset / 60) },
                                   color: Theme.stageColor(.awake), rule: 20, ruleLabel: "20 min", bars: true)
                        ScheduleChart(reports: reports)
                        ForEach([Vital.sleepingHeartRate, .hrv, .respiratoryRate], id: \.self) { vital in
                            TrendChart(title: vital == .hrv ? hrvTitle : vital.title, unit: vital.unit,
                                       points: reports.compactMap { r in
                                           r.reading(vital).map { .init(date: r.night.id, value: $0.value, low: $0.baseline?.low, high: $0.baseline?.high) }
                                       },
                                       color: vital == .hrv ? Theme.good : Theme.bad,
                                       digits: vital == .respiratoryRate ? 1 : 0)
                        }
                        TrendChart(title: "Wrist temperature vs normal", unit: "°C",
                                   points: reports.compactMap { r in
                                       r.reading(.wristTemperature).flatMap { reading in
                                           reading.deviation.map { .init(date: r.night.id, value: $0, low: -(reading.baseline?.spread ?? 0), high: reading.baseline?.spread ?? 0) }
                                       }
                                   },
                                   color: Theme.warn, rule: 0, digits: 2)
                        TagEffectsCard()
                    }
                }
                .padding(.horizontal)
                .padding(.bottom, 24)
            }
            .background(Color(uiColor: .systemGroupedBackground))
            .navigationTitle("Trends")
        }
    }

    private var hrvTitle: String {
        reports.last?.reading(.hrv)?.metric.map { "HRV (\($0))" } ?? "HRV"
    }

    private var averages: some View {
        let score = Stats.mean(reports.map { Double($0.sleepScore.value) }) ?? 0
        let sleep = Stats.mean(reports.map { $0.night.totalSleep }) ?? 0
        let sri = Stats.mean(reports.compactMap(\.regularity))
        return HStack(spacing: 12) {
            StatTile(title: "Avg score", value: "\(Int(score.rounded()))", symbol: "star.fill")
            StatTile(title: "Avg sleep", value: Format.hoursMinutes(sleep), symbol: "bed.double.fill")
            StatTile(title: "Avg SRI", value: sri.map { "\(Int($0.rounded()))" } ?? "–", symbol: "repeat")
        }
    }
}

struct TrendPoint: Identifiable {
    var date: Date
    var value: Double
    var low: Double? = nil
    var high: Double? = nil
    var id: Date { date }
}

struct TrendChart: View {
    let title: String
    let unit: String
    let points: [TrendPoint]
    var color: Color = Theme.accent
    var domain: ClosedRange<Double>? = nil
    var rule: Double? = nil
    var ruleLabel: String? = nil
    var bars = false
    var digits = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text(title).font(.headline)
                Spacer()
                if let last = points.last {
                    Text("\(Format.number(last.value, digits: digits)) \(unit)").font(.subheadline.weight(.semibold)).monospacedDigit()
                }
            }
            if points.isEmpty {
                Text("Not recorded by your watch.").font(.subheadline).foregroundStyle(.secondary)
            } else {
                chart.frame(height: 160)
            }
        }
        .card()
    }

    @ViewBuilder
    private var chart: some View {
        let base = Chart {
            ForEach(points) { p in
                if let low = p.low, let high = p.high {
                    AreaMark(x: .value("Night", p.date), yStart: .value("Low", low), yEnd: .value("High", high))
                        .foregroundStyle(Theme.good.opacity(0.15))
                        .interpolationMethod(.monotone)
                }
            }
            ForEach(points) { p in
                if bars {
                    BarMark(x: .value("Night", p.date, unit: .day), y: .value(title, p.value))
                        .foregroundStyle(color.gradient)
                        .cornerRadius(2)
                } else {
                    LineMark(x: .value("Night", p.date), y: .value(title, p.value))
                        .foregroundStyle(color)
                        .interpolationMethod(.monotone)
                    if points.count <= 45 {
                        PointMark(x: .value("Night", p.date), y: .value(title, p.value))
                            .foregroundStyle(color)
                            .symbolSize(18)
                    }
                }
            }
            if let rule {
                RuleMark(y: .value("Target", rule))
                    .foregroundStyle(.secondary)
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 3]))
                    .annotation(position: .top, alignment: .leading) {
                        if let ruleLabel { Text(ruleLabel).font(.caption2).foregroundStyle(.secondary) }
                    }
            }
        }
        if let domain {
            base.chartYScale(domain: domain)
        } else {
            base.chartYScale(domain: .automatic(includesZero: bars))
        }
    }
}

/// When you fell asleep and woke up each night, as bars on a clock axis.
struct ScheduleChart: View {
    let reports: [NightReport]

    /// Hours after 18:00 of the evening before.
    private func offset(_ date: Date, night: Date) -> Double {
        let evening = night.addingTimeInterval(-6 * 3600)
        return date.timeIntervalSince(evening) / 3600
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Sleep schedule").font(.headline)
            Chart(reports) { r in
                BarMark(x: .value("Night", r.night.id, unit: .day),
                        yStart: .value("Asleep", offset(r.night.sleepStart, night: r.night.id)),
                        yEnd: .value("Awake", offset(r.night.sleepEnd, night: r.night.id)))
                    .foregroundStyle(Theme.gradient)
                    .cornerRadius(2)
            }
            .chartYScale(domain: .automatic(includesZero: false, reversed: true))
            .chartYAxis {
                AxisMarks(values: .stride(by: 2)) { value in
                    AxisGridLine()
                    AxisValueLabel {
                        if let h = value.as(Double.self) {
                            Text("\(Int((h + 18).truncatingRemainder(dividingBy: 24))):00")
                        }
                    }
                }
            }
            .frame(height: 180)
            Text("Regular sleep and wake times are linked to better health, independent of how long you sleep.")
                .font(.caption).foregroundStyle(.secondary)
            StudyLink(study: .windred2024)
        }
        .card()
    }
}

/// Which tags go with better or worse sleep, from all your nights.
struct TagEffectsCard: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let summaries = TagAnalytics.summaries(model.reports)
        VStack(alignment: .leading, spacing: 12) {
            Text("What affects your sleep").font(.headline)
            if summaries.isEmpty {
                Text("Tag your days on Today (alcohol, late caffeine, screens in bed, stress…). After \(TagAnalytics.minimumTaggedNights) tagged nights, this shows how each one changes your sleep score.")
                    .font(.subheadline).foregroundStyle(.secondary)
            }
            ForEach(summaries) { s in
                NavigationLink { TagEffectsView(tag: s.tag) } label: {
                    HStack {
                        Image(systemName: s.tag.symbol).frame(width: 28).foregroundStyle(Theme.accent)
                        Text(s.tag.title)
                        Spacer()
                        if let d = s.sleepScore {
                            Text("\(Format.signed(d.difference, digits: 0)) pts")
                                .fontWeight(.semibold).monospacedDigit()
                                .foregroundStyle(d.isClear ? (d.difference > 0 ? Theme.good : Theme.bad) : .secondary)
                        } else {
                            Text("\(s.nights) of \(TagAnalytics.minimumTaggedNights) nights").foregroundStyle(.secondary)
                        }
                        Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(.tertiary)
                    }
                    .font(.subheadline)
                }
                .buttonStyle(.plain)
            }
            if !summaries.isEmpty {
                Text("Sleep score on tagged nights vs your other nights, from all your data. Grey means no clear difference yet.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .card()
    }
}

struct TagEffectsView: View {
    @Environment(AppModel.self) private var model
    let tag: NightTagKind

    var body: some View {
        let effects = TagAnalytics.effects(model.reports, tag: tag)
        List {
            Section {
                Text("Nights tagged \(tag.title.lowercased()) compared with your other nights\(tag == .sick ? "" : ", leaving out nights you felt sick"). The range shows how sure the estimate is: when it crosses zero, there's no clear difference yet. Tags often come together (a late meal with alcohol, say), so treat this as a hint, not proof.")
                    .font(.subheadline).foregroundStyle(.secondary)
            }
            Section("Difference on tagged nights") {
                ForEach(effects) { EffectRow(effect: $0) }
            }
            if let study {
                Section { StudyLink(study: study) }
            }
        }
        .navigationTitle(tag.title)
        .navigationBarTitleDisplayMode(.inline)
    }

    private var study: Study? {
        switch tag {
        case .alcohol: .pietila2018
        case .warmRoom: .krauchi
        case .sick: .alavi2022
        default: nil
        }
    }
}
