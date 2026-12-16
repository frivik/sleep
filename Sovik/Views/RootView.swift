import SwiftUI
import SwiftData

struct RootView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.scenePhase) private var scenePhase
    @Query private var tags: [NightTag]
    @Query private var sessions: [ThermalSession]

    var body: some View {
        @Bindable var model = model
        TabView(selection: $model.tab) {
            TodayView()
                .tabItem { Label("Today", systemImage: "moon.stars.fill") }
                .tag(AppTab.today)
            TrendsView()
                .tabItem { Label("Trends", systemImage: "chart.xyaxis.line") }
                .tag(AppTab.trends)
            HeatColdView()
                .tabItem { Label("Sauna & Cold", systemImage: "flame.fill") }
                .tag(AppTab.heatCold)
            SettingsView()
                .tabItem { Label("Settings", systemImage: "gearshape.fill") }
                .tag(AppTab.settings)
        }
        .task {
            model.update(tags: tags, sessions: sessions)
            await model.load()
        }
        .onChange(of: tags.map(\.tagsRaw)) { _, _ in model.update(tags: tags, sessions: sessions) }
        .onChange(of: tags.map(\.day)) { _, _ in model.update(tags: tags, sessions: sessions) }
        .onChange(of: sessions.map(\.entry)) { _, _ in model.update(tags: tags, sessions: sessions) }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active, model.state == .loaded { Task { await model.load() } }
        }
    }
}
