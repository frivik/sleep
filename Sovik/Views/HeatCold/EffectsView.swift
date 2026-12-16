import SwiftUI
import SwiftData
import Charts

/// Compares your nights after a session with nights without one.
struct EffectsView: View {
    @Environment(AppModel.self) private var model
    let kind: ThermalKind

    var body: some View {
        let effects = ThermalAnalytics.effects(model.reports, kind: kind)
        List {
            Section {
                Text("Your nights after a \(kind == .sauna ? "sauna" : "cold plunge") (ending up to 12 hours before sleep) compared with your other nights. Nights tagged with alcohol or sickness are left out. The range shows how sure the estimate is: when it crosses zero, there's no clear difference yet.")
                    .font(.subheadline).foregroundStyle(.secondary)
            }
            Section("Difference on nights after a session") {
                ForEach(effects) { e in
                    EffectRow(effect: e)
                }
            }
            if kind == .sauna {
                Section {
                    ForEach(ThermalAnalytics.timing(model.reports)) { row in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(row.label)
                                Text("\(row.nights) nights").font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            VStack(alignment: .trailing, spacing: 2) {
                                Text(row.sleepScore.map { "Score \(Int($0.rounded()))" } ?? "–").monospacedDigit()
                                Text([row.deepMinutes.map { "deep \(Int($0.rounded())) min" },
                                      row.latencyMinutes.map { "asleep in \(Int($0.rounded())) min" }]
                                    .compactMap { $0 }.joined(separator: " · "))
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                } header: {
                    Text("By timing")
                } footer: {
                    Text("Warming up 1–2 hours before bed helps you fall asleep about 10 minutes faster: heat moves to your hands and feet and your core cools down afterwards. A sauna right before bed can keep you too warm.")
                }
                Section { StudyLink(study: .haghayegh2019); StudyLink(study: .krauchi) }
            } else {
                Section {
                    StudyLink(study: .cain2025)
                } footer: {
                    Text("A 2025 meta-analysis found lower stress 12 hours after cold immersion and better sleep quality, but the sleep data came only from men.")
                }
            }
        }
        .navigationTitle("Effect on your sleep")
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct EffectRow: View {
    let effect: ThermalAnalytics.Effect

    var body: some View {
        let m = effect.metric
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(m.title)
                Spacer()
                if let d = effect.difference {
                    Text("\(Format.signed(d.difference, digits: 1)) \(m.unit)")
                        .fontWeight(.semibold).monospacedDigit()
                        .foregroundStyle(color(d))
                } else {
                    Text("\(min(effect.withSession, effect.without))/\(ThermalAnalytics.minimumNightsPerGroup) nights")
                        .font(.subheadline).foregroundStyle(.secondary)
                }
            }
            if let d = effect.difference {
                Text("Range \(Format.signed(d.low, digits: 1)) to \(Format.signed(d.high, digits: 1)) · \(d.countA) vs \(d.countB) nights")
                    .font(.caption).foregroundStyle(.secondary)
                IntervalBar(difference: d)
            }
        }
        .padding(.vertical, 2)
    }

    private func color(_ d: Stats.Difference) -> Color {
        guard d.isClear else { return .secondary }
        let better = (d.difference > 0) == effect.metric.higherIsBetter
        return better ? Theme.good : Theme.bad
    }
}

private struct IntervalBar: View {
    let difference: Stats.Difference
    var body: some View {
        GeometryReader { geo in
            let extent = max(abs(difference.low), abs(difference.high), 0.001) * 1.2
            let x = { (v: Double) in CGFloat((v + extent) / (2 * extent)) * geo.size.width }
            ZStack(alignment: .leading) {
                Rectangle().fill(Color.secondary.opacity(0.3)).frame(width: 1, height: 12).offset(x: x(0))
                Capsule().fill(Theme.accent.opacity(0.35)).frame(width: max(2, x(difference.high) - x(difference.low)), height: 6).offset(x: x(difference.low))
                Circle().fill(Theme.accent).frame(width: 10, height: 10).offset(x: x(difference.difference) - 5)
            }
            .frame(maxHeight: .infinity)
        }
        .frame(height: 12)
    }
}

/// Monthly health metrics next to sauna minutes per week.
struct LongTermView: View {
    @Environment(AppModel.self) private var model
    @State private var metric: ThermalAnalytics.LongTermMetric = .restingHeartRate

    var body: some View {
        let points = ThermalAnalytics.monthly(metric, snapshot: model.snapshot, reports: model.reports, sessions: model.sessions)
        let beforeAfter = ThermalAnalytics.beforeAfter(metric, snapshot: model.snapshot, reports: model.reports, sessions: model.sessions)
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Picker("Metric", selection: $metric) {
                    ForEach(ThermalAnalytics.LongTermMetric.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.menu)

                VStack(alignment: .leading, spacing: 10) {
                    Text("Last 12 months").font(.headline)
                    Chart {
                        ForEach(points) { p in
                            BarMark(x: .value("Month", p.month, unit: .month), y: .value("Sauna", p.saunaMinutesPerWeek))
                                .foregroundStyle(Theme.sauna.opacity(0.35))
                                .position(by: .value("Series", "Sauna"))
                        }
                    }
                    .chartYAxisLabel("sauna min/week")
                    .chartXScale(domain: xDomain(points))
                    .frame(height: 110)
                    let values = points.filter { $0.value != nil }
                    if values.isEmpty {
                        Text("No \(metric.title.lowercased()) data in Apple Health yet.").font(.subheadline).foregroundStyle(.secondary)
                    } else {
                        Chart(values) { p in
                            LineMark(x: .value("Month", p.month, unit: .month), y: .value(metric.title, p.value ?? 0))
                                .foregroundStyle(Theme.accent)
                                .interpolationMethod(.monotone)
                            PointMark(x: .value("Month", p.month, unit: .month), y: .value(metric.title, p.value ?? 0))
                                .foregroundStyle(Theme.accent)
                        }
                        .chartYScale(domain: .automatic(includesZero: false))
                        .chartXScale(domain: xDomain(points))
                        .chartYAxisLabel(metric.unit)
                        .frame(height: 160)
                    }
                }
                .card()

                if let ba = beforeAfter {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Before and after starting").font(.headline)
                        HStack {
                            StatTile(title: ba.beforeLabel, value: Format.number(ba.before, digits: 1), symbol: "calendar.badge.minus", tint: .secondary)
                            StatTile(title: ba.afterLabel, value: Format.number(ba.after, digits: 1), symbol: "calendar.badge.plus", tint: Theme.sauna)
                        }
                        Text("\(Format.signed(ba.after - ba.before, digits: 1)) \(metric.unit). The first 3 weeks are skipped because that's when your body adapts to the heat.")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    .card()
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text("What research says").font(.headline)
                    Text(metric.evidence).font(.subheadline)
                    StudyLink(study: metric.study)
                    Divider()
                    Text("These lines moved together; that doesn't mean the sauna caused it. Training, season, illness and alcohol change these numbers too — check the training chart for the same months.")
                        .font(.caption).foregroundStyle(.secondary)
                }
                .card()
            }
            .padding(.horizontal)
            .padding(.bottom, 24)
        }
        .background(Color(uiColor: .systemGroupedBackground))
        .navigationTitle("Long-term health")
        .navigationBarTitleDisplayMode(.inline)
    }

    /// Same time axis for both charts so the months line up.
    private func xDomain(_ points: [ThermalAnalytics.MonthPoint]) -> ClosedRange<Date> {
        let start = points.first?.month ?? .now
        let end = Calendar.current.date(byAdding: .month, value: 1, to: points.last?.month ?? .now) ?? .now
        return start...end
    }
}
