import SwiftUI
import SwiftData

struct TodayView: View {
    @Environment(AppModel.self) private var model
    @State private var scoreSheet: ScoreSheet?
    @State private var showTags = false

    enum ScoreSheet: String, Identifiable {
        case sleep, health
        var id: String { rawValue }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    content
                }
                .padding(.horizontal)
                .padding(.bottom, 24)
            }
            .background(Color(uiColor: .systemGroupedBackground))
            .navigationTitle("Today")
            // The start screen goes straight to last night; the title only labels the back button.
            .toolbar(.hidden, for: .navigationBar)
            .refreshable { await model.load() }
            .sheet(item: $scoreSheet) { kind in
                if let report = model.current {
                    ScoreDetailView(title: kind == .sleep ? "Sleep score" : "Health score",
                                    score: kind == .sleep ? report.sleepScore : report.healthScore,
                                    intro: kind == .sleep
                                        ? "How well you slept, from the markers sleep research agrees on: duration, efficiency, staying asleep and regularity. Sleep stages count little because watches estimate them less accurately."
                                        : "How recovered your body looks: last night's and this week's sleep plus heart rate, HRV, breathing rate and temperature compared with your own normal.")
                }
            }
            .sheet(isPresented: $showTags) {
                if let report = model.current { TagSheet(day: report.night.id) }
            }
        }
    }

    @ViewBuilder
    private var content: some View {
        if !model.hasSource {
            WelcomeCard()
        } else if model.state == .loading && model.reports.isEmpty {
            ProgressView("Reading Apple Health…").frame(maxWidth: .infinity).padding(.top, 80)
        } else if case .failed(let message) = model.state, model.reports.isEmpty {
            EmptyCard(symbol: "exclamationmark.triangle", title: "Couldn't read Apple Health", text: message)
        } else if let report = model.current {
            if model.waitingForLastNight { WaitingCard() }
            if model.isRefreshing {
                ProgressView().frame(maxWidth: .infinity)
            }
            NightSwitcher(report: report)
            scores(report)
            if report.isCalibrating { CalibrationCard(report: report) }
            IllnessCard(report: report, showTags: { showTags = true })
            summary(report)
            HypnogramCard(night: report.night)
            VitalsCard(report: report)
            TagsCard(report: report, showTags: { showTags = true })
            if let updated = model.lastUpdated, !model.demoMode {
                Text("Updated \(updated.formatted(date: .omitted, time: .shortened)). Pull down to read Apple Health again.")
                    .font(.caption).foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
            }
        } else {
            EmptyCard(symbol: "applewatch", title: "No nights yet",
                      text: "Wear your Apple Watch to bed with Sleep tracking turned on. Your first night will appear here the next morning.")
        }
    }

    private func scores(_ report: NightReport) -> some View {
        HStack(spacing: 12) {
            Button { scoreSheet = .sleep } label: {
                VStack(spacing: 8) {
                    ScoreRing(value: report.sleepScore.value, title: "Sleep")
                    Text(report.sleepScore.label).font(.subheadline.weight(.medium))
                }
                .frame(maxWidth: .infinity)
                .card()
            }
            Button { scoreSheet = .health } label: {
                VStack(spacing: 8) {
                    ScoreRing(value: report.healthScore.value, title: "Health")
                    Text(report.healthScore.label).font(.subheadline.weight(.medium))
                }
                .frame(maxWidth: .infinity)
                .card()
            }
        }
        .buttonStyle(.plain)
    }

    private func summary(_ report: NightReport) -> some View {
        let n = report.night
        return LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
            StatTile(title: "Total sleep", value: Format.hoursMinutes(n.totalSleep), symbol: "bed.double.fill")
            StatTile(title: "Efficiency", value: "\(Int((n.efficiency * 100).rounded())) %", symbol: "gauge.with.dots.needle.67percent")
            StatTile(title: "Asleep – awake", value: "\(Format.time(n.sleepStart)) – \(Format.time(n.sleepEnd))", symbol: "clock.fill")
            StatTile(title: "Regularity (SRI)", value: report.regularity.map { "\(Int($0.rounded()))" } ?? "–", symbol: "repeat")
        }
    }
}

/// Shown in the morning until the Watch has sent last night to the iPhone.
private struct WaitingCard: View {
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "applewatch.radiowaves.left.and.right").font(.title2).foregroundStyle(Theme.accent)
            VStack(alignment: .leading, spacing: 4) {
                Text("Waiting for last night").font(.headline)
                Text("Your Apple Watch sends the night to your iPhone after you wake up, usually within a few minutes once the Watch is unlocked and near your phone. This page updates on its own.")
                    .font(.subheadline).foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }
}

/// Baselines need about two weeks of nights before comparisons settle.
struct CalibrationCard: View {
    let report: NightReport

    var body: some View {
        let n = report.baselineNights
        let target = Analyzer.calibratedNights
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("Learning your normal", systemImage: "hourglass").font(.headline)
                Spacer()
                Text("\(n) of \(target) nights").font(.subheadline.weight(.semibold)).monospacedDigit().foregroundStyle(.secondary)
            }
            ProgressView(value: Double(min(n, target)), total: Double(target)).tint(Theme.accent)
            Text(n < Analyzer.minimumBaselineNights
                 ? "Heart rate, HRV, breathing and temperature are compared with your own normal, which takes about two weeks to learn. Those comparisons and the illness warning start after \(Analyzer.minimumBaselineNights) nights; until then the scores use research norms only."
                 : "Your normal range is set but still settling. Until night \(target), vital comparisons and the illness warning can jump around more than they will later.")
                .font(.subheadline).foregroundStyle(.secondary)
        }
        .card()
    }
}

private struct NightSwitcher: View {
    @Environment(AppModel.self) private var model
    let report: NightReport

    /// "Last night" over the full date; older nights show the weekday over the date, so nothing repeats.
    private var isRecent: Bool {
        let cal = Calendar.current
        return cal.isDateInToday(report.night.id) || cal.isDateInYesterday(report.night.id)
    }

    private var title: String {
        isRecent ? Format.day(report.night.id) : report.night.id.formatted(.dateTime.weekday(.wide))
    }

    private var subtitle: String {
        isRecent ? report.night.id.formatted(.dateTime.weekday(.wide).day().month(.wide))
                 : report.night.id.formatted(.dateTime.day().month(.wide))
    }

    var body: some View {
        let index = model.reports.firstIndex { $0.id == report.id } ?? 0
        HStack {
            arrow("chevron.left", label: "Previous night", disabled: index == 0) { select(index - 1) }
            Spacer()
            VStack(spacing: 3) {
                Text(title).font(.title3.weight(.semibold))
                Text(subtitle).font(.subheadline.weight(.medium)).foregroundStyle(.secondary)
            }
            Spacer()
            arrow("chevron.right", label: "Next night", disabled: index >= model.reports.count - 1) { select(index + 1) }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 10)
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
        .padding(.top, 8)
    }

    private func arrow(_ symbol: String, label: LocalizedStringKey, disabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.body.weight(.semibold))
                .frame(width: 40, height: 40)
                .foregroundStyle(.primary)
                .background(Color(uiColor: .tertiarySystemFill), in: Circle())
        }
        .buttonStyle(.plain)
        .disabled(disabled)
        .opacity(disabled ? 0.3 : 1)
        .accessibilityLabel(Text(label))
    }

    private func select(_ i: Int) {
        guard model.reports.indices.contains(i) else { return }
        model.selectedNight = i == model.reports.count - 1 ? nil : model.reports[i].id
    }
}

private struct WelcomeCard: View {
    @Environment(AppModel.self) private var model
    @Environment(\.modelContext) private var context
    @State private var error: String?
    @State private var busy = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            BayTile(time: .night, size: 64)
            Text("Understand your sleep").font(.title2.weight(.bold))
            Text("Frivik Sleep reads the sleep and vitals your Apple Watch records and scores them against current sleep research and your own normal. It also watches for early signs of illness and tracks your sauna and cold plunge sessions.")
                .foregroundStyle(.secondary)
            Label("Everything stays on your iPhone. No account, no ads.", systemImage: "lock.fill")
                .font(.subheadline)
            Button {
                busy = true
                Task {
                    do { try await model.connectHealth() } catch { self.error = error.localizedDescription }
                    busy = false
                }
            } label: {
                Label("Connect Apple Health", systemImage: "heart.fill").frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .disabled(busy)
            #if DEBUG
            Button {
                Task { await model.setDemoMode(true, context: context) }
            } label: {
                Text("Try with demo data").frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .controlSize(.large)
            #endif
            if let error { Text(error).font(.footnote).foregroundStyle(Theme.bad) }
        }
        .card()
        .padding(.top, 8)
    }
}

struct ScoreDetailView: View {
    let title: String
    let score: Score
    let intro: String
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack {
                        ScoreRing(value: score.value, title: score.label, size: 110)
                        Text(intro).font(.subheadline).foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 6)
                }
                Section("What went into it") {
                    ForEach(score.components) { part in
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text(part.title).font(.headline)
                                Spacer()
                                Text(part.weight > 0 ? "\(Int(part.score.rounded()))" : "bonus")
                                    .font(.headline).monospacedDigit()
                                    .foregroundStyle(Theme.scoreColor(part.score))
                            }
                            if part.weight > 0 { ScoreBar(value: part.score) }
                            Text(part.detail).font(.subheadline).foregroundStyle(.secondary)
                            if let study = part.study { StudyLink(study: study) }
                        }
                        .padding(.vertical, 4)
                    }
                }
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
    }
}
