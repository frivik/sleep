import SwiftUI
import SwiftData
import Charts

struct HeatColdView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.modelContext) private var context
    @Query(sort: \ThermalSession.start, order: .reverse) private var allSessions: [ThermalSession]
    @AppStorage(SettingsKey.saunaTarget) private var saunaTarget = 2
    @AppStorage(SettingsKey.coldTarget) private var coldTarget = 2
    @State private var kind: ThermalKind = .sauna
    @State private var editing: EditTarget?
    @State private var showAll = false
    /// nil: picked from how long you've been logging.
    @State private var historyRange: ThermalAnalytics.HistoryRange?
    @State private var selectedBucket: Date?
    @State private var selectedSession: String?

    struct EditTarget: Identifiable {
        var session: ThermalSession?
        var id: String { session.map { "\($0.persistentModelID)" } ?? "new" }
    }

    private var sessions: [ThermalSession] { allSessions.filter { $0.kind == kind } }
    private var entries: [ThermalEntry] { allSessions.map(\.entry) }
    private var target: Int { kind == .sauna ? saunaTarget : coldTarget }
    private var color: Color { Theme.color(for: kind) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Picker("Kind", selection: $kind) {
                        ForEach(ThermalKind.allCases) { Label($0.title, systemImage: $0.symbol).tag($0) }
                    }
                    .pickerStyle(.segmented)

                    weekCard

                    if sessions.isEmpty {
                        EmptyCard(symbol: kind.symbol, title: "No \(kind == .sauna ? "sauna" : "cold plunge") sessions yet",
                                  text: "Log temperature and the length of each round after a session. Frivik Sleep then shows your progress and how it affects your sleep.")
                    } else {
                        weeklyChart
                        progressChart
                        bestsCard
                        NavigationLink { EffectsView(kind: kind) } label: { effectTeaser }
                            .buttonStyle(.plain)
                        if kind == .sauna {
                            NavigationLink { LongTermView() } label: { longTermTeaser }
                                .buttonStyle(.plain)
                        }
                        recentCard
                    }
                    researchCard
                }
                .padding(.horizontal)
                .padding(.bottom, 24)
            }
            .background(Color(uiColor: .systemGroupedBackground))
            .navigationTitle("Sauna & Cold")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button { editing = EditTarget(session: nil) } label: { Image(systemName: "plus") }
                        .accessibilityLabel("Log session")
                }
            }
            .sheet(item: $editing) { target in
                SessionEditor(kind: kind, existing: target.session, previous: target.session == nil ? sessions.first : nil)
            }
        }
    }

    // MARK: Cards

    private var weekCard: some View {
        let week = ThermalAnalytics.weeks(entries, kind: kind, count: 1).first!
        let streak = target > 0 ? ThermalAnalytics.streak(entries, kind: kind, target: target) : 0
        return VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("This week").font(.subheadline).foregroundStyle(.secondary)
                    Text(target > 0 ? "\(week.sessions) of \(target) sessions" : "\(week.sessions) session\(week.sessions == 1 ? "" : "s")")
                        .font(.title2.weight(.bold))
                    Text("\(Format.roundLength(week.minutes, kind: kind))\(kind == .cold ? " min" : "") in total")
                        .font(.subheadline).foregroundStyle(.secondary)
                }
                Spacer()
                if target > 0 {
                    VStack(spacing: 2) {
                        Text("\(streak)").font(.title.weight(.bold)).foregroundStyle(color)
                        Text(streak == 1 ? "week streak" : "weeks streak").font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
            if target > 0 {
                ProgressView(value: min(1, Double(week.sessions) / Double(target))).tint(color)
            }
            Button {
                editing = EditTarget(session: nil)
            } label: {
                Label("Log \(kind == .sauna ? "sauna" : "cold plunge")", systemImage: kind.symbol).frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(color)
            .controlSize(.large)
            if kind == .sauna {
                Text("In a 20-year Finnish study, 2–3 sessions a week went with 24 % lower mortality and 4–7 with 40 % lower, compared with once a week.")
                    .font(.caption).foregroundStyle(.secondary)
            } else {
                Text("Even 30–90 seconds of cold a day went with 29 % fewer sick days in a trial of 3,000 people.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .card()
    }

    private var weeklyChart: some View {
        let range = historyRange ?? .suggested(sessions: sessions.count, firstSession: sessions.last?.start)
        return VStack(alignment: .leading, spacing: 10) {
            Text(range == .sessions ? "Your sessions" : range == .weeks ? "Minutes per week" : "Minutes per month")
                .font(.headline)
            Picker("Show", selection: Binding(get: { range }, set: { historyRange = $0; selectedBucket = nil; selectedSession = nil })) {
                ForEach(ThermalAnalytics.HistoryRange.allCases) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
            if range == .sessions { sessionsChart } else { totalsChart(range) }
        }
        .card()
    }

    /// The last sessions one by one: each block is a round, coloured by temperature.
    private var sessionsChart: some View {
        let recent = Array(sessions.prefix(ThermalAnalytics.HistoryRange.sessionCount).reversed())
        let keys = recent.indices.map { "\($0)" }
        let picked = selectedSession.flatMap { Int($0) }.flatMap { recent.indices.contains($0) ? recent[$0] : nil }
        let band = { (t: Double) in kind.bands.first { $0.contains(t) }?.label ?? "" }
        let gap = (recent.map(\.totalMinutes).max() ?? 1) * 0.015
        return VStack(alignment: .leading, spacing: 10) {
            Group {
                if let s = picked {
                    Text("\(s.start.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated))) · \(Int(s.temperature)) °C · "
                         + "\(s.rounds.count) round\(s.rounds.count == 1 ? "" : "s"): \(s.rounds.map { length($0) }.joined(separator: " + "))")
                } else {
                    Text("Your last \(recent.count) session\(recent.count == 1 ? "" : "s"). Each block is one round; colours show the temperature. Tap a bar for details.")
                }
            }
            .font(.caption).foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, minHeight: 32, alignment: .topLeading)

            Chart {
                ForEach(Array(recent.enumerated()), id: \.offset) { i, s in
                    ForEach(Array(s.rounds.enumerated()), id: \.offset) { r, minutes in
                        // Rounds stacked with a small gap between them.
                        let below = s.rounds.prefix(r).reduce(0, +)
                        BarMark(x: .value("Session", keys[i]),
                                yStart: .value("From", below), yEnd: .value("To", below + max(minutes - gap, minutes * 0.5)),
                                width: recent.count < 6 ? .fixed(44) : .ratio(0.7))
                            .foregroundStyle(by: .value("Temperature", band(s.temperature)))
                            .opacity(picked == nil || picked === s ? 1 : 0.35)
                            .cornerRadius(3)
                            .annotation(position: .top, spacing: 3) {
                                if r == s.rounds.count - 1 {
                                    Text("\(Int(s.temperature))°").font(.caption2).foregroundStyle(.secondary)
                                }
                            }
                    }
                }
            }
            .chartForegroundStyleScale(domain: kind.bands.map(\.label), range: bandColors)
            .chartXAxis {
                AxisMarks(values: keys) { value in
                    AxisValueLabel {
                        if let k = value.as(String.self), let i = Int(k), recent.indices.contains(i) {
                            Text(recent[i].start.formatted(.dateTime.day().month(.defaultDigits))).font(.caption2)
                        }
                    }
                }
            }
            .chartYAxisLabel("min")
            .chartTapCategory { key in
                selectedSession = (key == nil || key == selectedSession) ? nil : key
            }
            .chartLegend(position: .bottom, alignment: .leading)
            .frame(height: 200)
        }
    }

    /// Totals per week or month, from your first session (or a few periods back) to now.
    private func totalsChart(_ range: ThermalAnalytics.HistoryRange) -> some View {
        let buckets = ThermalAnalytics.buckets(entries, kind: kind, range: range)
        let picked = selectedBucket.flatMap { t in buckets.first { $0.start <= t && t < $0.end } }
        let total = buckets.reduce(0) { $0 + $1.minutes }
        let count = buckets.reduce(0) { $0 + $1.sessions }
        return VStack(alignment: .leading, spacing: 10) {
            Group {
                if let picked {
                    let when = range == .months ? picked.start.formatted(.dateTime.month(.wide).year())
                                                : "Week of \(picked.start.formatted(.dateTime.day().month(.abbreviated)))"
                    Text("\(when): \(picked.sessions) session\(picked.sessions == 1 ? "" : "s"), \(length(picked.minutes))"
                         + (picked.bands.isEmpty ? "" : " (" + picked.bands.map { "\(length($0.minutes)) at \($0.label)" }.joined(separator: ", ") + ")"))
                } else {
                    Text("\(count) session\(count == 1 ? "" : "s"), \(length(total)) in this period. Colours show the temperature; tap a bar for details.")
                }
            }
            .font(.caption).foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, minHeight: 32, alignment: .topLeading)

            Chart {
                ForEach(buckets) { b in
                    ForEach(b.bands, id: \.label) { part in
                        BarMark(x: .value("Period", label(b)), y: .value("Minutes", part.minutes),
                                width: buckets.count < 6 ? .fixed(44) : .ratio(0.7))
                            .foregroundStyle(by: .value("Temperature", part.label))
                            .opacity(picked == nil || picked == b ? 1 : 0.35)
                            .annotation(position: .top, spacing: 3) {
                                if part == b.bands.last { Text("\(b.sessions)×").font(.caption2).foregroundStyle(.secondary) }
                            }
                    }
                }
            }
            .chartForegroundStyleScale(domain: kind.bands.map(\.label), range: bandColors)
            .chartXScale(domain: buckets.map(label))
            .chartTapCategory { key in
                let tapped = key.flatMap { k in buckets.first { label($0) == k } }
                selectedBucket = (tapped == nil || tapped == picked) ? nil : tapped?.start
            }
            .chartXAxis {
                // Every bar gets a label when there's room, otherwise every third, ending at the latest.
                let shown = Set(buckets.enumerated().filter { buckets.count <= 6 || ($0.offset - buckets.count + 1) % 3 == 0 }.map { label($0.element) })
                AxisMarks { value in
                    if let key = value.as(String.self), shown.contains(key) {
                        AxisValueLabel(collisionResolution: .disabled)
                    }
                }
            }
            .chartYAxisLabel("min")
            .chartLegend(position: .bottom, alignment: .leading)
            .frame(height: 200)
        }
    }

    /// Axis label of a week or month bar (unique within the chart).
    private func label(_ b: ThermalAnalytics.HeatBucket) -> String {
        let calendar = Calendar.current
        let isMonth = calendar.dateComponents([.day], from: b.start, to: b.end).day ?? 0 > 7
        return isMonth ? b.start.formatted(.dateTime.month(.abbreviated)) : b.start.formatted(.dateTime.day().month(.abbreviated))
    }

    private func length(_ minutes: Double) -> String {
        Format.roundLength(minutes, kind: kind) + (kind == .cold ? " min" : "")
    }

    private var progressChart: some View {
        let points = ThermalAnalytics.progress(entries, kind: kind)
        return VStack(alignment: .leading, spacing: 10) {
            Text("Longest round").font(.headline)
            Text(kind == .sauna ? "How long you can stay in, by temperature." : "How long you stay in the cold, by water temperature.")
                .font(.subheadline).foregroundStyle(.secondary)
            Chart(points) { p in
                PointMark(x: .value("Date", p.date), y: .value("Minutes", p.longestRound))
                    .foregroundStyle(by: .value("Temperature", kind.bands.first { $0.contains(p.temperature) }?.label ?? ""))
                    .symbolSize(30)
                if points.count >= 4 {
                    LineMark(x: .value("Date", p.date), y: .value("Trend", p.longestRound))
                        .interpolationMethod(.catmullRom)
                        .foregroundStyle(color.opacity(0.3))
                        .lineStyle(StrokeStyle(lineWidth: 2))
                }
            }
            .chartForegroundStyleScale(domain: kind.bands.map(\.label), range: bandColors)
            .chartYAxisLabel("min")
            .frame(height: 180)
            if kind == .sauna {
                Text("Most heat adaptation happens in the first 3 weeks (9–12 sessions), then progress levels off.")
                    .font(.caption).foregroundStyle(.secondary)
            } else {
                Text("The gasp and fast breathing of cold shock fade after a few sessions and stay reduced for months.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .card()
    }

    private var bandColors: [Color] {
        kind == .sauna
            ? [Color(red: 1.0, green: 0.80, blue: 0.25), Color(red: 1.0, green: 0.58, blue: 0.20),
               Color(red: 0.93, green: 0.33, blue: 0.20), Color(red: 0.70, green: 0.10, blue: 0.22)]
            : [Color(red: 0.1, green: 0.3, blue: 0.9), Color.blue, Theme.cold, Color.teal]
    }

    private var bestsCard: some View {
        let bests = ThermalAnalytics.bests(entries, kind: kind)
        return VStack(alignment: .leading, spacing: 12) {
            Text("Personal bests").font(.headline)
            ForEach(bests) { b in
                HStack {
                    Text(b.band.label).font(.subheadline)
                    Spacer()
                    VStack(alignment: .trailing, spacing: 2) {
                        Text("\(Format.roundLength(b.longestRound, kind: kind))\(kind == .cold ? " min" : "") round")
                            .font(.subheadline.weight(.semibold)).monospacedDigit()
                        Text("\(Format.roundLength(b.longestSession, kind: kind))\(kind == .cold ? " min" : "") session · \(b.sessions)×")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
            if kind == .sauna, (allSessions.filter { $0.kind == .sauna }.map(\.totalMinutes).max() ?? 0) > 19 {
                Label("You've passed 19 minutes per session, the length linked to fewer sudden cardiac deaths.", systemImage: "checkmark.seal.fill")
                    .font(.caption).foregroundStyle(Theme.good)
            }
        }
        .card()
    }

    private var effectTeaser: some View {
        let effects = ThermalAnalytics.effects(model.reports, kind: kind)
        let ready = effects.contains { $0.difference != nil }
        let n = effects.first?.withSession ?? 0
        return HStack {
            VStack(alignment: .leading, spacing: 6) {
                Text("Effect on your sleep").font(.headline)
                if ready, let score = effects.first(where: { $0.metric == .sleepScore })?.difference {
                    let clear = effects.filter { $0.difference?.isClear == true }.map(\.metric.title)
                    Text(clear.isEmpty
                         ? "No clear difference yet (sleep score \(Format.signed(score.difference, digits: 1)))."
                         : "Clear difference in: \(clear.joined(separator: ", ")).")
                        .font(.subheadline)
                } else {
                    Text("\(n) of \(ThermalAnalytics.minimumNightsPerGroup) nights needed before comparing.")
                        .font(.subheadline).foregroundStyle(.secondary)
                }
            }
            Spacer()
            Image(systemName: "chevron.right").foregroundStyle(.tertiary)
        }
        .contentShape(Rectangle())
        .card()
    }

    private var longTermTeaser: some View {
        HStack {
            VStack(alignment: .leading, spacing: 6) {
                Text("Long-term health").font(.headline)
                Text("Resting heart rate, HRV, VO₂max and blood pressure next to your sauna minutes, month by month.")
                    .font(.subheadline).foregroundStyle(.secondary)
            }
            Spacer()
            Image(systemName: "chevron.right").foregroundStyle(.tertiary)
        }
        .contentShape(Rectangle())
        .card()
    }

    private var recentCard: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Sessions").font(.headline).padding(.bottom, 6)
            ForEach(showAll ? sessions : Array(sessions.prefix(8))) { s in
                Button { editing = EditTarget(session: s) } label: { SessionRow(session: s) }
                    .buttonStyle(.plain)
                    .contextMenu {
                        Button("Delete", systemImage: "trash", role: .destructive) {
                            context.delete(s)
                            try? context.save()
                        }
                    }
                Divider()
            }
            if sessions.count > 8 {
                Button(showAll ? "Show fewer" : "Show all \(sessions.count)") { showAll.toggle() }
                    .font(.subheadline).padding(.top, 6)
            }
        }
        .card()
    }

    private var researchCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("The research").font(.headline)
            ForEach(Study.allCases.filter { $0.topic == .heatCold && (kind == .sauna ? [.laukkanen2015, .haghayegh2019, .kirby2021, .sauna2022, .laukkanenDementia].contains($0) : [.cain2025, .buijze2016, .pinero2024].contains($0)) }) { study in
                VStack(alignment: .leading, spacing: 2) {
                    StudyLink(study: study)
                    Text(study.finding).font(.caption).foregroundStyle(.secondary)
                }
                .padding(.vertical, 2)
            }
        }
        .card()
    }
}

struct SessionRow: View {
    let session: ThermalSession
    var body: some View {
        let kind = session.kind
        HStack(spacing: 12) {
            Image(systemName: kind.symbol)
                .foregroundStyle(.white)
                .frame(width: 36, height: 36)
                .background(Theme.color(for: kind).gradient, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text(session.start.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated).hour().minute()))
                    .font(.subheadline.weight(.medium))
                Text(session.rounds.map { Format.roundLength($0, kind: kind) }.joined(separator: " + ") + " · \(session.style.title)")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                Text("\(Format.number(session.temperature)) °C").font(.subheadline.weight(.semibold)).monospacedDigit()
                Text("\(Format.roundLength(session.totalMinutes, kind: kind))\(kind == .cold ? " min" : "")").font(.caption).foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 6)
        .contentShape(Rectangle())
    }
}
