import SwiftUI
import Charts

enum Theme {
    // Colours from the app icon: a violet from the night sky and the moon's warm gold.
    static let accent = Color(red: 0.482, green: 0.424, blue: 0.941)          // 7B6CF0
    static let accentSecondary = Color(red: 0.612, green: 0.549, blue: 1.0)   // 9C8CFF
    static let moon = Color(red: 0.949, green: 0.710, blue: 0.267)            // F2B544, the icon's moon FFE3A3 made readable on white
    static let sauna = Color(red: 1.0, green: 0.45, blue: 0.22)
    static let cold = Color(red: 0.20, green: 0.75, blue: 0.95)
    static let good = Color(red: 0.30, green: 0.80, blue: 0.55)
    static let warn = Color(red: 1.0, green: 0.70, blue: 0.20)
    static let bad = Color(red: 1.0, green: 0.36, blue: 0.40)
    static let cardRadius: CGFloat = 20

    /// From night to morning, top to bottom.
    static var gradient: LinearGradient {
        LinearGradient(colors: [accent, moon], startPoint: .top, endPoint: .bottom)
    }

    static func scoreColor(_ value: Double) -> Color {
        switch value {
        case 85...: good
        case 70..<85: accent
        case 55..<70: warn
        default: bad
        }
    }

    static func color(for kind: ThermalKind) -> Color { kind == .sauna ? sauna : cold }

    static func stageColor(_ stage: SleepStage) -> Color {
        switch stage {
        case .awake, .inBed: Color(red: 1.0, green: 0.55, blue: 0.45)
        case .rem: Color(red: 0.40, green: 0.80, blue: 1.0)
        case .core, .asleep: Color(red: 0.36, green: 0.52, blue: 0.98)
        case .deep: Color(red: 0.42, green: 0.30, blue: 0.85)
        }
    }

    static func illnessColor(_ level: IllnessLevel) -> Color {
        switch level {
        case .none: good
        case .watch: warn
        case .elevated: Color(red: 1.0, green: 0.55, blue: 0.25)
        case .high: bad
        }
    }
}

struct CardModifier: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
    }
}

extension View {
    func card() -> some View { modifier(CardModifier()) }
}

struct ScoreRing: View {
    let value: Int
    let title: String
    var size: CGFloat = 130
    var lineWidth: CGFloat = 12

    var body: some View {
        let color = Theme.scoreColor(Double(value))
        ZStack {
            Circle().stroke(color.opacity(0.18), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: CGFloat(value) / 100)
                .stroke(AngularGradient(colors: [color.opacity(0.7), color], center: .center), style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
            VStack(spacing: 0) {
                Text("\(value)")
                    .font(.system(size: size * 0.32, weight: .bold, design: .rounded))
                    .monospacedDigit()
                Text(title)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(width: size, height: size)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title) \(value)")
    }
}

/// Horizontal bar 0–100.
struct ScoreBar: View {
    let value: Double
    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.secondary.opacity(0.15))
                Capsule().fill(Theme.scoreColor(value)).frame(width: max(6, geo.size.width * value / 100))
            }
        }
        .frame(height: 6)
    }
}

struct SectionHeader: View {
    let title: String
    var trailing: String? = nil
    var body: some View {
        HStack {
            Text(title).font(.title3.weight(.semibold))
            Spacer()
            if let trailing { Text(trailing).font(.subheadline).foregroundStyle(.secondary) }
        }
        .padding(.top, 8)
    }
}

struct StatTile: View {
    let title: String
    let value: String
    let symbol: String
    var tint: Color = Theme.accent

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(systemName: symbol).font(.subheadline.weight(.semibold)).foregroundStyle(tint)
            Text(value).font(.system(.title2, design: .rounded, weight: .bold)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.6)
            Text(title).font(.caption).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.8)
        }
        .card()
    }
}

struct StudyLink: View {
    let study: Study
    var body: some View {
        Link(destination: study.url) {
            Label(study.title, systemImage: "book.closed")
                .font(.caption)
                .multilineTextAlignment(.leading)
        }
    }
}

struct EmptyCard: View {
    let symbol: String
    let title: String
    let text: String
    var body: some View {
        VStack(spacing: 10) {
            ZStack(alignment: .bottomTrailing) {
                BayTile(time: .night, rise: 0.35, size: 72)
                Image(systemName: symbol)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.white)
                    .frame(width: 30, height: 30)
                    .background(Theme.accent, in: Circle())
                    .overlay(Circle().stroke(Color(uiColor: .secondarySystemGroupedBackground), lineWidth: 3))
                    .offset(x: 8, y: 8)
            }
            .padding(.bottom, 6)
            Text(title).font(.headline)
            Text(text).font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 24)
        .card()
    }
}

extension View {
    /// Calls `action` with the date under a tap on a chart's plot area (nil outside it).
    /// Unlike `chartXSelection`, the result stays after the finger lifts.
    func chartTap(_ action: @escaping (Date?) -> Void) -> some View {
        chartTapValue(Date.self, action)
    }

    /// Same for a chart with category (text) values on the x axis.
    func chartTapCategory(_ action: @escaping (String?) -> Void) -> some View {
        chartTapValue(String.self, action)
    }

    private func chartTapValue<V: Plottable>(_ type: V.Type, _ action: @escaping (V?) -> Void) -> some View {
        chartOverlay { proxy in
            GeometryReader { geo in
                Rectangle().fill(.clear).contentShape(Rectangle())
                    .onTapGesture { location in
                        guard let plot = proxy.plotFrame else { return action(nil) }
                        let frame = geo[plot]
                        let x = location.x - frame.origin.x
                        guard x >= 0, x <= frame.width else { return action(nil) }
                        action(proxy.value(atX: x, as: V.self))
                    }
            }
        }
    }
}
