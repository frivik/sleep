import SwiftUI
import SwiftData

@main
struct FrivikSleepApp: App {
    private let container: ModelContainer
    @State private var model = AppModel()

    init() {
        let schema = Schema(FrivikSleepSchema.models)
        let inMemory = ProcessInfo.processInfo.arguments.contains("-inMemory")
        do {
            container = try ModelContainer(for: schema, configurations: [ModelConfiguration(schema: schema, isStoredInMemoryOnly: inMemory)])
        } catch {
            fatalError("Failed to open the Frivik Sleep database: \(error)")
        }
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-demoData") {
            let context = container.mainContext
            let existing = (try? context.fetchCount(FetchDescriptor<ThermalSession>(predicate: #Predicate { $0.isDemo }))) ?? 0
            if existing == 0 { DemoData.insert(DemoData.make(), into: context) }
        }
        // A beginner's log (4 sauna sessions), to check how charts look with little data.
        if ProcessInfo.processInfo.arguments.contains("-fewSessions") {
            let context = container.mainContext
            try? context.delete(model: ThermalSession.self)
            let plan: [(Double, Double, [Double])] = [(10, 80, [8, 10]), (7, 85, [10, 10, 8]), (3, 90, [10, 12]), (1, 85, [12, 12, 10])]
            for (daysAgo, temp, rounds) in plan {
                let start = Calendar.current.startOfDay(for: .now).addingTimeInterval(-daysAgo * 86400 + 19 * 3600)
                let s = ThermalSession(kind: .sauna, start: start, temperature: temp, rounds: rounds)
                s.isDemo = true
                context.insert(s)
            }
            try? context.save()
        }
        #endif
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
                .tint(Theme.accent)
        }
        .modelContainer(container)
    }
}
