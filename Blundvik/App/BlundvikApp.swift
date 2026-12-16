import SwiftUI
import SwiftData

@main
struct BlundvikApp: App {
    private let container: ModelContainer
    @State private var model = AppModel()

    init() {
        let schema = Schema(BlundvikSchema.models)
        let inMemory = ProcessInfo.processInfo.arguments.contains("-inMemory")
        do {
            container = try ModelContainer(for: schema, configurations: [ModelConfiguration(schema: schema, isStoredInMemoryOnly: inMemory)])
        } catch {
            fatalError("Failed to open the Blundvik database: \(error)")
        }
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-demoData") {
            let context = container.mainContext
            let existing = (try? context.fetchCount(FetchDescriptor<ThermalSession>(predicate: #Predicate { $0.isDemo }))) ?? 0
            if existing == 0 { DemoData.insert(DemoData.make(), into: context) }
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
