import SwiftUI
import SwiftData

/// Add or edit a sauna / cold plunge session by hand.
struct SessionEditor: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    let existing: ThermalSession?
    @State private var kind: ThermalKind
    @State private var style: ThermalStyle
    @State private var start: Date
    @State private var temperature: Double
    @State private var rounds: [Double]
    @State private var feeling: Int
    @State private var note: String

    init(kind: ThermalKind, existing: ThermalSession? = nil, previous: ThermalSession? = nil) {
        self.existing = existing
        let source = existing ?? previous
        _kind = State(initialValue: existing?.kind ?? kind)
        _style = State(initialValue: source?.style ?? kind.styles[0])
        _start = State(initialValue: existing?.start ?? .now)
        _temperature = State(initialValue: source?.temperature ?? kind.defaultTemperature)
        _rounds = State(initialValue: source?.rounds ?? (kind == .sauna ? [12, 12, 10] : [2]))
        _feeling = State(initialValue: existing?.feeling ?? 0)
        _note = State(initialValue: existing?.note ?? "")
    }

    var body: some View {
        NavigationStack {
            Form {
                if existing == nil {
                    Picker("Type", selection: $kind) {
                        ForEach(ThermalKind.allCases) { Label($0.title, systemImage: $0.symbol).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .listRowBackground(Color.clear)
                    .onChange(of: kind) { _, k in
                        style = k.styles[0]
                        temperature = k.defaultTemperature
                        rounds = k == .sauna ? [12, 12, 10] : [2]
                    }
                }

                Section {
                    DatePicker("Started", selection: $start, in: ...Date.now)
                    Picker(kind == .sauna ? "Sauna" : "Kind", selection: $style) {
                        ForEach(kind.styles) { Text($0.title).tag($0) }
                    }
                    VStack(alignment: .leading) {
                        HStack {
                            Text(kind == .sauna ? "Temperature" : "Water temperature")
                            Spacer()
                            Text("\(Format.number(temperature)) °C").monospacedDigit().fontWeight(.semibold)
                                .foregroundStyle(Theme.color(for: kind))
                        }
                        Slider(value: $temperature, in: kind.temperatureRange, step: 1)
                            .tint(Theme.color(for: kind))
                    }
                }

                Section {
                    ForEach(rounds.indices, id: \.self) { i in
                        RoundRow(index: i, minutes: Binding(
                            get: { rounds.indices.contains(i) ? rounds[i] : 0 },
                            set: { if rounds.indices.contains(i) { rounds[i] = $0 } }
                        ), kind: kind) {
                            withAnimation { if rounds.indices.contains(i) { rounds.remove(at: i) } }
                        }
                    }
                    .onDelete { rounds.remove(atOffsets: $0) }
                    Button {
                        rounds.append(rounds.last ?? (kind == .sauna ? 10 : 1))
                    } label: {
                        Label("Add round", systemImage: "plus.circle.fill")
                    }
                } header: {
                    Text("Rounds")
                } footer: {
                    Text("Total \(Format.roundLength(rounds.reduce(0, +), kind: kind))\(kind == .sauna ? "" : " min") in \(rounds.count) round\(rounds.count == 1 ? "" : "s").")
                }

                Section("How did it feel?") {
                    HStack {
                        ForEach(1...5, id: \.self) { i in
                            Button {
                                feeling = feeling == i ? 0 : i
                            } label: {
                                Image(systemName: i <= feeling ? "star.fill" : "star")
                                    .font(.title2)
                                    .foregroundStyle(i <= feeling ? Theme.color(for: kind) : .secondary)
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    TextField("Note", text: $note, axis: .vertical)
                }

                Section {
                    Text(safetyNote).font(.footnote).foregroundStyle(.secondary)
                }
            }
            .navigationTitle(existing == nil ? "Log session" : "Edit session")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save).disabled(rounds.isEmpty || rounds.allSatisfy { $0 <= 0 })
                }
            }
        }
    }

    private var safetyNote: String {
        kind == .sauna
            ? "Skip alcohol before the sauna, drink water, and leave if you feel dizzy. Talk to a doctor first if you have heart problems, low blood pressure or are pregnant."
            : "Never plunge alone in open water. Get in slowly and keep your breathing calm. After strength training, wait a few hours: cold right after lifting reduces muscle growth."
    }

    private func save() {
        let cleaned = rounds.filter { $0 > 0 }
        let session = existing ?? ThermalSession(kind: kind)
        session.kind = kind
        session.style = style
        session.start = start
        session.temperature = temperature
        session.rounds = cleaned
        session.feeling = feeling
        session.note = note
        if existing == nil { context.insert(session) }
        try? context.save()
        dismiss()
    }
}

private struct RoundRow: View {
    let index: Int
    @Binding var minutes: Double
    let kind: ThermalKind
    let onRemove: () -> Void

    var body: some View {
        HStack {
            Button(action: onRemove) {
                Image(systemName: "minus.circle.fill")
                    .font(.title3)
                    .foregroundStyle(.white, Theme.bad)
            }
            .buttonStyle(.borderless)
            .accessibilityLabel("Remove round \(index + 1)")
            Text("Round \(index + 1)")
            Spacer()
            Text(Format.roundLength(minutes, kind: kind) + (kind == .cold ? " min" : ""))
                .monospacedDigit().fontWeight(.semibold)
                .frame(minWidth: 70, alignment: .trailing)
            Stepper("", value: $minutes, in: 0...(kind == .sauna ? 60 : 20), step: kind == .sauna ? 1 : 0.25)
                .labelsHidden()
        }
    }
}
