import XCTest
@testable import Blundvik

final class BlundvikTests: XCTestCase {
    let cal: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Europe/Berlin")!
        return c
    }()

    private func date(_ day: Int, _ hour: Double) -> Date {
        let base = cal.date(from: DateComponents(year: 2026, month: 3, day: day))!
        return base.addingTimeInterval(hour * 3600)
    }

    /// A simple night: asleep 23:00 → 07:00 with a 20-minute awakening at 03:00.
    private func snapshot(nights: Int = 1, hr: Double = 55) -> HealthSnapshot {
        var s = HealthSnapshot()
        for n in 0..<nights {
            let d = 1 + n
            s.stages.append(StageInterval(stage: .inBed, start: date(d, 22.75), end: date(d, 31.1), source: "phone"))
            s.stages.append(StageInterval(stage: .core, start: date(d, 23), end: date(d, 24), source: "watch"))
            s.stages.append(StageInterval(stage: .deep, start: date(d, 24), end: date(d, 25), source: "watch"))
            s.stages.append(StageInterval(stage: .core, start: date(d, 25), end: date(d, 27), source: "watch"))
            s.stages.append(StageInterval(stage: .awake, start: date(d, 27), end: date(d, 27 + 1.0 / 3), source: "watch"))
            s.stages.append(StageInterval(stage: .rem, start: date(d, 27 + 1.0 / 3), end: date(d, 29), source: "watch"))
            s.stages.append(StageInterval(stage: .core, start: date(d, 29), end: date(d, 31), source: "watch"))
            for i in 0..<40 {
                s.heartRate.append(TimedValue(date: date(d, 23 + Double(i) * 0.2), value: hr + (i == 10 ? -5 : 0)))
            }
            s.hrv.append(TimedValue(date: date(d, 26), value: 50))
            s.respiratoryRate.append(TimedValue(date: date(d, 26), value: 14))
            s.wristTemperature.append(TimedValue(date: date(d, 23), value: 34.8))
        }
        return s
    }

    func testNightBuilderComputesDurationsAndContinuity() {
        let nights = NightBuilder.build(from: snapshot(), calendar: cal)
        XCTAssertEqual(nights.count, 1)
        let n = nights[0]
        XCTAssertEqual(n.id, cal.startOfDay(for: date(2, 7)))
        XCTAssertEqual(n.totalSleep, 7 * 3600 + 40 * 60, accuracy: 1)
        XCTAssertEqual(n.deep, 3600, accuracy: 1)
        XCTAssertEqual(n.awakeAfterOnset, 20 * 60, accuracy: 1)
        XCTAssertEqual(n.awakenings, 1)
        XCTAssertEqual(n.latency ?? -1, 15 * 60, accuracy: 1)
        XCTAssertEqual(n.wristTemperature, 34.8)
        // Lowest 3-sample average includes the single low reading.
        XCTAssertEqual(n.lowestHeartRate ?? 0, 55 - 5.0 / 3, accuracy: 0.01)
    }

    func testNapsAreSkipped() {
        var s = HealthSnapshot()
        s.stages = [StageInterval(stage: .core, start: date(1, 14), end: date(1, 15))]
        XCTAssertTrue(NightBuilder.build(from: s, calendar: cal).isEmpty)
    }

    func testDuplicateSourcesKeepOneNight() {
        var s = snapshot()
        s.stages.append(StageInterval(stage: .asleep, start: date(1, 23), end: date(1, 31), source: "otherApp"))
        let nights = NightBuilder.build(from: s, calendar: cal)
        XCTAssertEqual(nights.count, 1)
        XCTAssertEqual(nights[0].deep, 3600, accuracy: 1) // the detailed watch session wins
    }

    func testIdenticalNightsGiveFullRegularity() {
        let nights = NightBuilder.build(from: snapshot(nights: 7), calendar: cal)
        let sri = Analyzer.sleepRegularity(nights: nights, endingAt: nights.count - 1, calendar: cal)
        XCTAssertEqual(sri ?? 0, 100, accuracy: 0.5)
    }

    func testIllnessWarningNeedsSeveralSignals() {
        var s = snapshot(nights: 20)
        // Natural variation so the baseline has some spread.
        for i in s.heartRate.indices { s.heartRate[i].value += Double(i % 3) - 1 }
        var nights = NightBuilder.build(from: s, calendar: cal)
        var last = nights[nights.count - 1]
        last.averageHeartRate = (last.averageHeartRate ?? 55) + 8
        last.hrv = 30
        last.respiratoryRate = 16
        last.wristTemperature = 35.5
        nights[nights.count - 1] = last

        let reports = Analyzer.analyze(nights: nights, tags: [:], sessions: [], calendar: cal)
        XCTAssertEqual(reports.last?.illness.level, .high)
        XCTAssertEqual(reports.last?.illness.signals.count, 4)
        XCTAssertEqual(reports[10].illness.level, IllnessLevel.none)

        // Alcohol explains it and lowers the warning by one level.
        let tagged = Analyzer.analyze(nights: nights, tags: [last.id: [.alcohol]], sessions: [], calendar: cal)
        XCTAssertEqual(tagged.last?.illness.level, .elevated)
        XCTAssertEqual(tagged.last?.illness.explanations, ["Alcohol"])
    }

    func testSleepScoreRewardsGoodNight() {
        let nights = NightBuilder.build(from: snapshot(nights: 10), calendar: cal)
        let reports = Analyzer.analyze(nights: nights, tags: [:], sessions: [], calendar: cal)
        let score = reports.last!.sleepScore
        XCTAssertGreaterThan(score.value, 85)
        XCTAssertEqual(score.components.first { $0.id == "duration" }?.score, 100)
    }

    func testSaunaBonusInHealthScore() {
        let nights = NightBuilder.build(from: snapshot(nights: 10), calendar: cal)
        let end = nights.last!.sleepEnd
        let sessions = (0..<12).map { i -> ThermalEntry in
            let start = end.addingTimeInterval(-Double(i + 1) * 2 * 86400)
            return ThermalEntry(kind: .sauna, start: start, end: start.addingTimeInterval(2400), temperature: 85, minutes: 30, longestRound: 12)
        }
        let without = Analyzer.analyze(nights: nights, tags: [:], sessions: [], calendar: cal).last!.healthScore
        let with = Analyzer.analyze(nights: nights, tags: [:], sessions: sessions, calendar: cal).last!.healthScore
        XCTAssertTrue(with.components.contains { $0.id == "sauna" })
        XCTAssertGreaterThanOrEqual(with.value, without.value)
    }

    func testWelchDifference() {
        let d = Stats.difference([10, 11, 12, 13, 14], [5, 6, 7, 8, 9])!
        XCTAssertEqual(d.difference, 5, accuracy: 1e-9)
        XCTAssertTrue(d.isClear)
        XCTAssertNil(Stats.difference([1], [2, 3]))
    }

    func testBestsAndStreak() {
        let now = date(28, 12)
        let sessions = (0..<6).map { i -> ThermalEntry in
            let start = now.addingTimeInterval(-Double(i) * 3.5 * 86400)
            return ThermalEntry(kind: .sauna, start: start, end: start, temperature: i < 3 ? 85 : 75, minutes: 30 + Double(i), longestRound: 10 + Double(i))
        }
        let bests = ThermalAnalytics.bests(sessions, kind: .sauna)
        XCTAssertEqual(bests.map(\.band.label), ["70–79 °C", "80–89 °C"])
        XCTAssertEqual(bests.first { $0.band.label == "80–89 °C" }?.longestRound, 12)
        XCTAssertGreaterThanOrEqual(ThermalAnalytics.streak(sessions, kind: .sauna, target: 1, now: now, calendar: cal), 2)
    }

    func testDemoDataProducesAnIllnessWarning() {
        let plan = DemoData.make()
        let nights = NightBuilder.build(from: plan.snapshot)
        XCTAssertGreaterThan(nights.count, 200)
        var tags: [Date: Set<NightTagKind>] = [:]
        for (day, kinds) in plan.tags { tags[Calendar.current.startOfDay(for: day), default: []].formUnion(kinds) }
        let reports = Analyzer.analyze(nights: nights, tags: tags, sessions: plan.sessions.map(\.entry))
        XCTAssertGreaterThanOrEqual(reports.last!.illness.level, .elevated)
        let effects = ThermalAnalytics.effects(reports, kind: .sauna)
        XCTAssertNotNil(effects.first { $0.metric == .sleepScore }?.difference)
    }
}
