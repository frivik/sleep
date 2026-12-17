import Foundation

/// What each tag does to your sleep: tagged nights compared with your other nights.
enum TagAnalytics {
    /// Tagged nights needed before a difference is shown (untagged nights need the usual 10).
    static let minimumTaggedNights = 5

    struct Summary: Identifiable {
        var tag: NightTagKind
        var nights: Int
        var sleepScore: Stats.Difference?
        var id: String { tag.rawValue }
    }

    /// Nights tagged `tag` vs nights without it. Sick nights are left out unless the tag is "Feeling sick".
    static func groups(_ reports: [NightReport], tag: NightTagKind) -> (with: [NightReport], without: [NightReport]) {
        let pool = tag == .sick ? reports : reports.filter { !$0.tags.contains(.sick) }
        return (pool.filter { $0.tags.contains(tag) }, pool.filter { !$0.tags.contains(tag) })
    }

    static func effects(_ reports: [NightReport], tag: NightTagKind) -> [ThermalAnalytics.Effect] {
        let (with, without) = groups(reports, tag: tag)
        return ThermalAnalytics.SleepMetric.allCases.map { metric in
            let a = with.compactMap(metric.value)
            let b = without.compactMap(metric.value)
            let enough = a.count >= minimumTaggedNights && b.count >= ThermalAnalytics.minimumNightsPerGroup
            return ThermalAnalytics.Effect(metric: metric, withSession: a.count, without: b.count,
                                           difference: enough ? Stats.difference(a, b) : nil, needed: minimumTaggedNights)
        }
    }

    /// Every tag you've used, most used first.
    static func summaries(_ reports: [NightReport]) -> [Summary] {
        NightTagKind.allCases.compactMap { tag in
            let (with, without) = groups(reports, tag: tag)
            guard !with.isEmpty else { return nil }
            let a = with.map { Double($0.sleepScore.value) }
            let b = without.map { Double($0.sleepScore.value) }
            let enough = a.count >= minimumTaggedNights && b.count >= ThermalAnalytics.minimumNightsPerGroup
            return Summary(tag: tag, nights: with.count, sleepScore: enough ? Stats.difference(a, b) : nil)
        }
        .sorted { $0.nights > $1.nights }
    }
}
