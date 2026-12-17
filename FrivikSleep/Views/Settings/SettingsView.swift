import SwiftUI
import SwiftData

struct SettingsView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.modelContext) private var context
    @AppStorage(SettingsKey.saunaTarget) private var saunaTarget = 2
    @AppStorage(SettingsKey.coldTarget) private var coldTarget = 2
    @State private var error: String?

    var body: some View {
        @Bindable var model = model
        NavigationStack {
            Form {
                Section {
                    if model.healthConnected {
                        Label("Connected to Apple Health", systemImage: "checkmark.circle.fill").foregroundStyle(Theme.good)
                        Button("Reload data") { Task { await model.load() } }
                    } else {
                        Button {
                            Task {
                                do { try await model.connectHealth() } catch { self.error = error.localizedDescription }
                            }
                        } label: { Label("Connect Apple Health", systemImage: "heart.fill") }
                    }
                    #if DEBUG
                    Toggle("Demo data", isOn: Binding(get: { model.demoMode }, set: { on in
                        Task { await model.setDemoMode(on, context: context) }
                    }))
                    #endif
                    if let error { Text(error).font(.footnote).foregroundStyle(Theme.bad) }
                } header: {
                    Text("Data")
                } footer: {
                    Text("Frivik Sleep only reads from Apple Health. To change what it can read, open the Health app → your profile → Apps → Frivik Sleep.\(demoFooter)")
                }

                Section {
                    Stepper("Age: \(model.age)", value: $model.age, in: 16...100)
                } footer: {
                    Text("Used for sleep duration targets and deep/REM sleep norms, which change with age.")
                }

                Section {
                    Stepper("Sauna: \(targetLabel(saunaTarget))", value: $saunaTarget, in: 0...7)
                    Stepper("Cold plunge: \(targetLabel(coldTarget))", value: $coldTarget, in: 0...7)
                } header: {
                    Text("Weekly targets")
                } footer: {
                    Text("Set a target to 0 to turn off its weekly goal and streak.")
                }

                Section("How Frivik Sleep works") {
                    NavigationLink("The science") { ScienceView() }
                    NavigationLink("About the scores") { AboutScoresView() }
                }

                Section {
                    Label("No account, no ads, no analytics, no network. Everything stays on this iPhone.", systemImage: "lock.fill")
                        .font(.subheadline)
                } footer: {
                    Text("Frivik Sleep is not a medical device and doesn't diagnose anything. If something worries you, talk to a doctor.")
                }
            }
            .navigationTitle("Settings")
        }
    }
}

private func targetLabel(_ target: Int) -> String { target == 0 ? "off" : "\(target)× a week" }

private var demoFooter: String {
    #if DEBUG
    " Demo data (development builds only) replaces your Health data with eight made-up months until you turn it off."
    #else
    ""
    #endif
}

struct ScienceView: View {
    var body: some View {
        List {
            ForEach(Study.Topic.allCases, id: \.self) { topic in
                Section(topic.rawValue) {
                    ForEach(Study.allCases.filter { $0.topic == topic }) { study in
                        VStack(alignment: .leading, spacing: 4) {
                            Link(study.title, destination: study.url).font(.subheadline.weight(.semibold))
                            Text(study.finding).font(.caption).foregroundStyle(.secondary)
                        }
                        .padding(.vertical, 2)
                    }
                }
            }
        }
        .navigationTitle("The science")
    }
}

struct AboutScoresView: View {
    var body: some View {
        List {
            Section("Sleep score") {
                row("Total sleep", "30 %", "7–9 h is best (7–8 h from 65).")
                row("Sleep efficiency", "15 %", "Time asleep vs time in bed; 85 % or more is good.")
                row("Staying asleep", "15 %", "Minutes awake and awakenings over 5 min.")
                row("Regularity", "15 %", "Sleep Regularity Index over the last 7 days.")
                row("Deep and REM", "10 %", "Against age norms; kept low because stages are estimates.")
                row("Night heart rate", "10 %", "Compared with your own normal; a late low point costs points.")
                row("Falling asleep", "5 %", "Only when your sleep schedule records time in bed.")
            }
            Section("Health score") {
                row("Last night's sleep", "35 %", "The sleep score above.")
                row("Sleep this week", "15 %", "Average of the last 7 nights.")
                row("Sleeping heart rate", "15 %", "Higher than normal lowers it.")
                row("HRV", "15 %", "Lower than normal lowers it. RMSSD from the Watch's beat-to-beat readings, or Apple's SDNN when those are missing.")
                row("Breathing rate", "10 %", "Higher than normal lowers it.")
                row("Wrist temperature", "10 %", "Any shift from normal lowers it.")
                row("Sauna habit", "+1 to +3", "1, 2–3 or 4+ sessions a week over the last 4 weeks.")
            }
            Section("Illness warning") {
                Text("Each night, heart rate, HRV, breathing rate and wrist temperature are compared with your previous 60 nights. Two or more clearly out of range → signs of strain; three, or two nights in a row → strong signs. Tags like alcohol or a late sauna lower the warning, because they cause the same changes.")
                    .font(.subheadline)
            }
        }
        .navigationTitle("About the scores")
    }

    private func row(_ title: String, _ weight: String, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(title).font(.subheadline.weight(.semibold))
                Spacer()
                Text(weight).font(.subheadline).monospacedDigit().foregroundStyle(.secondary)
            }
            Text(text).font(.caption).foregroundStyle(.secondary)
        }
    }
}
