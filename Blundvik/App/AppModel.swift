import Foundation
import Observation
import SwiftData

enum SettingsKey {
    static let healthConnected = "healthConnected"
    static let demoMode = "demoMode"
    static let age = "age"
    static let saunaTarget = "saunaTarget"
    static let coldTarget = "coldTarget"
}

enum AppTab: Hashable { case today, trends, heatCold, settings }

@MainActor
@Observable
final class AppModel {
    enum LoadState: Equatable { case idle, loading, loaded, failed(String) }

    var tab: AppTab = .today
    var state: LoadState = .idle
    var snapshot = HealthSnapshot()
    var nights: [Night] = []
    var reports: [NightReport] = []
    /// Index into `reports` of the night shown on Today (last = most recent).
    var selectedNight: Date?
    /// When Health was last read successfully.
    var lastUpdated: Date?
    /// A load or refresh is running (Today shows a small spinner while it has data).
    private(set) var isRefreshing = false

    private(set) var tags: [Date: Set<NightTagKind>] = [:]
    private(set) var sessions: [ThermalEntry] = []

    var healthConnected: Bool {
        didSet { UserDefaults.standard.set(healthConnected, forKey: SettingsKey.healthConnected) }
    }
    var demoMode: Bool {
        didSet { UserDefaults.standard.set(demoMode, forKey: SettingsKey.demoMode) }
    }
    var age: Int {
        didSet { UserDefaults.standard.set(age, forKey: SettingsKey.age); analyze() }
    }

    init() {
        let defaults = UserDefaults.standard
        healthConnected = defaults.bool(forKey: SettingsKey.healthConnected)
        #if DEBUG
        demoMode = defaults.bool(forKey: SettingsKey.demoMode) || ProcessInfo.processInfo.arguments.contains("-demoData")
        #else
        demoMode = false // demo data is only offered in development builds
        #endif
        age = defaults.object(forKey: SettingsKey.age) as? Int ?? 35
    }

    var hasSource: Bool { demoMode || healthConnected }

    var latest: NightReport? { reports.last }

    var current: NightReport? {
        if let d = selectedNight, let r = reports.first(where: { $0.id == d }) { return r }
        return reports.last
    }

    // MARK: Loading

    func connectHealth() async throws {
        try await HealthKitSource.shared.requestAuthorization()
        healthConnected = true
        if let a = HealthKitSource.shared.age() { age = a }
        await load()
    }

    /// Reads everything again (first launch, pull to refresh, "Reload data").
    func load() async {
        guard hasSource else { state = .idle; return }
        guard !isRefreshing else { return }
        isRefreshing = true
        defer { isRefreshing = false }
        if reports.isEmpty { state = .loading }
        do {
            if demoMode {
                snapshot = DemoData.make().snapshot
            } else {
                // Asks only for types added in an update (e.g. beat-to-beat data); otherwise returns at once.
                try? await HealthKitSource.shared.requestAuthorization()
                snapshot = try await HealthKitSource.shared.load(days: 400)
                startObserving()
            }
            await rebuild()
        } catch {
            state = .failed(error.localizedDescription)
        }
    }

    /// Quick update when the app comes to the front or Health reports new sleep: reads only the
    /// last few days and merges them in. Falls back to a full load if nothing is loaded yet.
    func refresh() async {
        guard hasSource else { return }
        if demoMode { if state != .loaded { await load() }; return }
        guard state == .loaded, !snapshot.isEmpty else {
            if state != .loading { await load() }
            return
        }
        guard !isRefreshing else { return }
        isRefreshing = true
        defer { isRefreshing = false }
        let cutoff = Calendar.current.date(byAdding: .day, value: -3, to: Calendar.current.startOfDay(for: .now))!
        do {
            let recent = try await HealthKitSource.shared.load(from: cutoff)
            snapshot = snapshot.merging(recent, from: cutoff)
            await rebuild()
        } catch {
            // Health is locked until the phone is first unlocked; keep showing what we have and try again next time.
        }
    }

    private func rebuild() async {
        let newestBefore = reports.last?.id
        let snap = snapshot
        nights = await Task.detached { NightBuilder.build(from: snap) }.value
        analyze()
        if let newest = reports.last?.id, newest != newestBefore { selectedNight = nil } // jump to a newly arrived night
        lastUpdated = .now
        state = .loaded
    }

    private var observing = false
    private func startObserving() {
        guard !observing else { return }
        observing = true
        HealthKitSource.shared.observeSleep { [weak self] in
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(3)) // let the rest of the night's samples land
                await self?.refresh()
            }
        }
    }

    /// Last night hasn't reached this iPhone yet: it's morning and the newest night is older than today.
    var waitingForLastNight: Bool {
        guard !demoMode, state == .loaded, let newest = reports.last?.id else { return false }
        let hour = Calendar.current.component(.hour, from: .now)
        return newest < Calendar.current.startOfDay(for: .now) && (4..<14).contains(hour)
    }

    /// Called whenever tags or sauna/cold sessions change.
    func update(tags: [NightTag], sessions: [ThermalSession]) {
        var map: [Date: Set<NightTagKind>] = [:]
        for t in tags { map[Calendar.current.startOfDay(for: t.day), default: []].formUnion(t.tags) }
        let entries = sessions.map(\.entry)
        guard map != self.tags || entries != self.sessions else { return }
        self.tags = map
        self.sessions = entries
        analyze()
    }

    func analyze() {
        reports = Analyzer.analyze(nights: nights, tags: tags, sessions: sessions, settings: AnalysisSettings(age: age))
    }

    func setDemoMode(_ on: Bool, context: ModelContext) async {
        demoMode = on
        if on {
            DemoData.insert(DemoData.make(), into: context)
        } else {
            DemoData.remove(from: context)
            snapshot = HealthSnapshot()
            nights = []
            reports = []
        }
        selectedNight = nil
        await load()
    }
}
