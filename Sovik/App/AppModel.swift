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

    func load() async {
        guard hasSource else { state = .idle; return }
        state = .loading
        do {
            if demoMode {
                snapshot = DemoData.make().snapshot
            } else {
                snapshot = try await HealthKitSource.shared.load(days: 400)
            }
            let snap = snapshot
            nights = await Task.detached { NightBuilder.build(from: snap) }.value
            analyze()
            state = .loaded
        } catch {
            state = .failed(error.localizedDescription)
        }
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
