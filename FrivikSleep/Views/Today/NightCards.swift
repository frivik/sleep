import SwiftUI
import SwiftData
import Charts

enum TagStore {
    static func tag(for day: Date, context: ModelContext) -> NightTag? {
        let start = Calendar.current.startOfDay(for: day)
        let end = start.addingTimeInterval(86400)
        let descriptor = FetchDescriptor<NightTag>(predicate: #Predicate { $0.day >= start && $0.day < end })
        return try? context.fetch(descriptor).first
    }

    static func set(_ kind: NightTagKind, on: Bool, day: Date, context: ModelContext) {
        let tag = tag(for: day, context: context) ?? {
            let t = NightTag(day: day)
            context.insert(t)
            return t
        }()
        var tags = tag.tags
        if on { tags.insert(kind) } else { tags.remove(kind) }
        tag.tags = tags
        try? context.save()
    }
}

// MARK: Illness

struct IllnessCard: View {
    @Environment(\.modelContext) private var context
    let report: NightReport
    let showTags: () -> Void

    var body: some View {
        let a = report.illness
        if !a.hasBaseline {
            if !report.isCalibrating {
                Label("The illness warning needs heart rate, HRV, breathing rate or wrist temperature from your Apple Watch.", systemImage: "applewatch.slash")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .card()
            }
        } else if a.level == .none && a.signals.isEmpty {
            Label(a.level.title, systemImage: "checkmark.shield.fill")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(Theme.good)
                .card()
        } else {
            let color = Theme.illnessColor(a.level)
            VStack(alignment: .leading, spacing: 12) {
                Label(a.level.title, systemImage: a.level >= .elevated ? "exclamationmark.triangle.fill" : "eye.fill")
                    .font(.headline)
                    .foregroundStyle(color)
                Text(message(a))
                    .font(.subheadline)
                ForEach(a.signals) { s in
                    HStack {
                        Image(systemName: s.vital.symbol).frame(width: 22).foregroundStyle(color)
                        Text(s.vital.title)
                        Spacer()
                        Text("\(Format.signed(s.deviation, digits: s.vital == .wristTemperature ? 2 : s.vital == .respiratoryRate ? 1 : 0)) \(s.vital.unit)")
                            .monospacedDigit().fontWeight(.semibold)
                    }
                    .font(.subheadline)
                }
                if !a.explanations.isEmpty {
                    Text("Could also be: \(a.explanations.joined(separator: ", ")).")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                HStack {
                    let sick = report.tags.contains(.sick)
                    Button(sick ? "Marked as sick" : "I feel sick") {
                        TagStore.set(.sick, on: !sick, day: report.night.id, context: context)
                    }
                    .buttonStyle(.borderedProminent).tint(color)
                    Button("Something else…", action: showTags).buttonStyle(.bordered)
                }
                .font(.subheadline)
                Text("Not a diagnosis. Your body may be fighting something, or reacting to alcohol, training, travel or stress. Rest helps either way.")
                    .font(.caption).foregroundStyle(.secondary)
                StudyLink(study: .alavi2022)
            }
            .card()
            .overlay(RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous).stroke(color.opacity(0.5), lineWidth: 1.5))
        }
    }

    private func message(_ a: IllnessAssessment) -> String {
        switch a.level {
        case .high: "Several vitals are well outside your normal range, a pattern that often shows up a day or two before a cold or flu."
        case .elevated: "Two vitals are outside your normal range. This can be an early sign of illness."
        case .watch: "One vital has been outside your normal range for two nights."
        case .none: "One vital is outside your normal range, probably explained by what you tagged."
        }
    }
}

// MARK: Hypnogram

struct HypnogramCard: View {
    let night: Night
    /// Time under the finger while touching the chart.
    @State private var selected: Date?

    /// Chart row per stage: Awake on top, Deep at the bottom.
    private static func row(_ stage: SleepStage) -> Double { Double(3 - stage.level) }
    private static let labels = [3: "Awake", 2: "REM", 1: "Core", 0: "Deep"]

    /// Stages in time order, with gaps between samples shown as awake (they count as awake time).
    private var segments: [StageInterval] {
        let sorted = night.stages.filter { $0.stage != .inBed && $0.end > $0.start }.sorted { $0.start < $1.start }
        var result: [StageInterval] = []
        for s in sorted {
            if let last = result.last {
                if s.start > last.end {
                    result.append(StageInterval(stage: .awake, start: last.end, end: s.start))
                }
                // Clip overlaps so segments follow each other.
                var clipped = s
                clipped.start = max(s.start, last.end)
                guard clipped.end > clipped.start else { continue }
                let lastRow = Self.row(result[result.count - 1].stage)
                if Self.row(clipped.stage) == lastRow, clipped.start.timeIntervalSince(result[result.count - 1].end) < 60 {
                    result[result.count - 1].end = clipped.end // same row, back to back: one block
                } else {
                    result.append(clipped)
                }
            } else {
                result.append(s)
            }
        }
        return result
    }

    var body: some View {
        let segs = segments
        let picked = selected.flatMap { t in segs.first { $0.start <= t && t < $0.end } }
        VStack(alignment: .leading, spacing: 12) {
            Text("Sleep stages").font(.headline)
            Chart {
                ForEach(Array(segs.enumerated()), id: \.offset) { i, s in
                    let r = Self.row(s.stage)
                    RectangleMark(
                        xStart: .value("Start", s.start),
                        xEnd: .value("End", s.end),
                        yStart: .value("Row", r - 0.38),
                        yEnd: .value("Row", r + 0.38)
                    )
                    .foregroundStyle(Theme.stageColor(s.stage))
                    .opacity(picked == nil || picked == s ? 1 : 0.35)
                    .cornerRadius(3)
                    if i + 1 < segs.count, segs[i + 1].start.timeIntervalSince(s.end) < 60 {
                        let next = Self.row(segs[i + 1].stage)
                        if next != r {
                            RuleMark(x: .value("Change", s.end), yStart: .value("From", min(r, next) + 0.38), yEnd: .value("To", max(r, next) - 0.38))
                                .foregroundStyle(Color.secondary.opacity(0.35))
                                .lineStyle(StrokeStyle(lineWidth: 1))
                        }
                    }
                }
                if let picked, let t = selected {
                    RuleMark(x: .value("Selected", t))
                        .foregroundStyle(Color.secondary.opacity(0.5))
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 3]))
                        .annotation(position: .top, spacing: 2, overflowResolution: .init(x: .fit(to: .chart), y: .disabled)) {
                            StageCallout(segment: picked)
                        }
                }
            }
            .chartTap { t in
                // Tapping the block that's already shown hides it again.
                let tapped = t.flatMap { t in segs.first { $0.start <= t && t < $0.end } }
                selected = (tapped == nil || tapped == picked) ? nil : t
            }
            .chartYScale(domain: -0.5...3.5)
            .chartXScale(domain: (segs.first?.start ?? night.sleepStart)...(segs.last?.end ?? night.sleepEnd))
            .chartYAxis {
                AxisMarks(position: .leading, values: [0.0, 1.0, 2.0, 3.0]) { value in
                    AxisValueLabel {
                        if let v = value.as(Double.self), let label = Self.labels[Int(v)] {
                            Text(label).font(.caption2)
                        }
                    }
                }
            }
            .chartXAxis {
                AxisMarks(values: .stride(by: .hour, count: 2)) { _ in
                    AxisGridLine()
                    AxisValueLabel(format: .dateTime.hour())
                }
            }
            .frame(height: 170)
            .padding(.top, 34) // room for the callout above the chart
            Text("Tap a block to see its times.")
                .font(.caption).foregroundStyle(.secondary)

            HStack(spacing: 0) {
                stageTotal("Deep", night.deep, .deep)
                stageTotal("Core", night.core, .core)
                stageTotal("REM", night.rem, .rem)
                stageTotal("Awake", night.awakeAfterOnset, .awake)
            }
        }
        .card()
    }

    private struct StageCallout: View {
        let segment: StageInterval
        var body: some View {
            VStack(spacing: 1) {
                Text(segment.stage == .asleep ? "Asleep" : segment.stage.title).font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.stageColor(segment.stage))
                Text("\(Format.time(segment.start))–\(Format.time(segment.end)) · \(Format.duration(segment.duration))")
                    .font(.caption2).monospacedDigit().foregroundStyle(.primary)
            }
            .padding(.horizontal, 8).padding(.vertical, 4)
            .background(Color(uiColor: .secondarySystemBackground), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
    }

    private func stageTotal(_ title: String, _ seconds: TimeInterval, _ stage: SleepStage) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 4) {
                Circle().fill(Theme.stageColor(stage)).frame(width: 8, height: 8)
                Text(title).font(.caption).foregroundStyle(.secondary)
            }
            Text(Format.duration(seconds)).font(.subheadline.weight(.semibold)).monospacedDigit()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: Vitals

struct VitalsCard: View {
    let report: NightReport
    @State private var info: VitalReading?
    @State private var showBreathing = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Vitals vs your normal").font(.headline)
            if report.vitals.isEmpty {
                Text("No vitals recorded for this night.").font(.subheadline).foregroundStyle(.secondary)
            }
            ForEach(report.vitals) { r in
                Button { info = r } label: { VitalRow(reading: r).contentShape(Rectangle()) }
                    .buttonStyle(.plain)
                    .accessibilityHint("Shows what this vital means")
            }
            if let bd = report.night.breathingDisturbances {
                Button { showBreathing = true } label: {
                    HStack {
                        Image(systemName: "wind").frame(width: 24).foregroundStyle(Theme.accent)
                        Text("Breathing disturbances")
                        Image(systemName: "info.circle").font(.caption).foregroundStyle(.tertiary)
                        Spacer()
                        Text(Format.number(bd, digits: 1)).monospacedDigit().fontWeight(.semibold)
                    }
                    .font(.subheadline)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint("Shows what breathing disturbances mean")
            }
            Text("The band shows your usual range over the last 60 nights. Tap a vital to learn more.")
                .font(.caption).foregroundStyle(.secondary)
        }
        .card()
        .sheet(item: $info) { VitalInfoView(reading: $0, night: report.night.id) }
        .sheet(isPresented: $showBreathing) { BreathingInfoView(night: report.night) }
    }
}

struct VitalRow: View {
    let reading: VitalReading

    private var digits: Int {
        switch reading.vital {
        case .wristTemperature: 2
        case .respiratoryRate: 1
        default: 0
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Image(systemName: reading.vital.symbol).frame(width: 24).foregroundStyle(tint)
                Text(reading.vital.title)
                if let metric = reading.metric { Text(metric).font(.caption).foregroundStyle(.secondary) }
                Image(systemName: "info.circle").font(.caption).foregroundStyle(.tertiary)
                Spacer()
                if reading.vital == .wristTemperature, let dev = reading.deviation {
                    Text("\(Format.signed(dev, digits: 2)) °C").monospacedDigit().fontWeight(.semibold)
                } else {
                    Text("\(Format.number(reading.value, digits: digits)) \(reading.vital.unit)").monospacedDigit().fontWeight(.semibold)
                }
            }
            .font(.subheadline)
            if let b = reading.baseline {
                RangeBar(value: reading.value, baseline: b, tint: tint)
            } else {
                Text("Learning your normal…").font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private var tint: Color {
        guard let z = reading.z else { return Theme.accent }
        let bad = reading.vital.higherIsBetter ? -z : z
        if bad >= 2 { return Theme.bad }
        if bad >= 1 { return Theme.warn }
        return Theme.good
    }
}

struct RangeBar: View {
    let value: Double
    let baseline: Baseline
    let tint: Color

    var body: some View {
        GeometryReader { geo in
            let lo = baseline.center - 3 * baseline.spread
            let hi = baseline.center + 3 * baseline.spread
            let x = { (v: Double) in CGFloat(Stats.clamp((v - lo) / (hi - lo))) * geo.size.width }
            ZStack(alignment: .leading) {
                Capsule().fill(Color.secondary.opacity(0.12)).frame(height: 6)
                Capsule().fill(Theme.good.opacity(0.35))
                    .frame(width: x(baseline.high) - x(baseline.low), height: 6)
                    .offset(x: x(baseline.low))
                Circle().fill(tint).frame(width: 12, height: 12)
                    .offset(x: x(value) - 6)
            }
            .frame(maxHeight: .infinity)
        }
        .frame(height: 12)
    }
}

// MARK: Tags

struct TagsCard: View {
    let report: NightReport
    let showTags: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Before this night").font(.headline)
                Spacer()
                Button("Tag", systemImage: "tag", action: showTags).font(.subheadline)
            }
            let thermal = report.thermalBefore
            if report.tags.isEmpty && thermal.isEmpty {
                Text("Tag alcohol, late meals, screens in bed or travel. Frivik Sleep uses tags to explain changes and, in Trends, shows what each one does to your sleep.")
                    .font(.subheadline).foregroundStyle(.secondary)
            }
            FlowChips(items: report.tags.sorted { $0.rawValue < $1.rawValue }.map { ($0.title, $0.symbol, Theme.accent) }
                      + thermal.map { entry in
                          let hours = report.night.sleepStart.timeIntervalSince(entry.end) / 3600
                          return ("\(entry.kind.title) \(Format.number(entry.minutes)) min, \(Format.number(hours, digits: 1)) h before bed",
                                  entry.kind.symbol, Theme.color(for: entry.kind))
                      })
        }
        .card()
    }
}

struct FlowChips: View {
    let items: [(String, String, Color)]
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(items.indices, id: \.self) { i in
                let (title, symbol, color) = items[i]
                Label(title, systemImage: symbol)
                    .font(.subheadline)
                    .padding(.horizontal, 10).padding(.vertical, 6)
                    .background(color.opacity(0.15), in: Capsule())
                    .foregroundStyle(color)
            }
        }
    }
}

struct TagSheet: View {
    let day: Date
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query private var allTags: [NightTag]

    private var current: Set<NightTagKind> {
        let start = Calendar.current.startOfDay(for: day)
        return allTags.first { Calendar.current.isDate($0.day, inSameDayAs: start) }?.tags ?? []
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(NightTagKind.allCases) { kind in
                        Button {
                            TagStore.set(kind, on: !current.contains(kind), day: day, context: context)
                        } label: {
                            HStack {
                                Label(kind.title, systemImage: kind.symbol)
                                Spacer()
                                if current.contains(kind) { Image(systemName: "checkmark").foregroundStyle(Theme.accent) }
                            }
                        }
                        .foregroundStyle(.primary)
                    }
                } footer: {
                    Text("Tagged nights explain illness warnings, and \"Feeling sick\" nights are kept out of your normal range. Alcohol is known to lower night-time recovery in a dose-dependent way.")
                }
                Section {
                    StudyLink(study: .pietila2018)
                } footer: {
                    Text("After 5 tagged nights, Trends → What affects your sleep compares them with your other nights.")
                }
            }
            .navigationTitle(Format.day(day))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        .presentationDetents([.medium, .large])
    }
}
