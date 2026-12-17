import XCTest
@testable import FrivikSleep

final class FrivikSleepTests: XCTestCase {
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

    // MARK: Edge cases

    func testNightAcrossDaylightSavingChange() {
        // Clocks jump from 02:00 to 03:00 on 29 March 2026 in Berlin. date() adds real hours,
        // so 23:00 → +8 h of real time ends at 08:00 local.
        var s = HealthSnapshot()
        s.stages = [StageInterval(stage: .core, start: date(28, 23), end: date(28, 27)),
                    StageInterval(stage: .deep, start: date(28, 27), end: date(28, 28)),
                    StageInterval(stage: .rem, start: date(28, 28), end: date(28, 31))]
        let nights = NightBuilder.build(from: s, calendar: cal)
        XCTAssertEqual(nights.count, 1)
        XCTAssertEqual(nights[0].id, cal.date(from: DateComponents(year: 2026, month: 3, day: 29)))
        XCTAssertEqual(nights[0].totalSleep, 8 * 3600, accuracy: 1)
        XCTAssertEqual(nights[0].awakeAfterOnset, 0, accuracy: 1)
    }

    func testRegularityAcrossDaylightSavingWeek() {
        var s = HealthSnapshot()
        for d in 24...31 {
            s.stages.append(StageInterval(stage: .core, start: date(d, 23), end: date(d, 30.5)))
        }
        let nights = NightBuilder.build(from: s, calendar: cal)
        XCTAssertEqual(nights.count, 8)
        let sri = Analyzer.sleepRegularity(nights: nights, endingAt: nights.count - 1, calendar: cal)
        XCTAssertNotNil(sri)
        XCTAssertGreaterThan(sri ?? 0, 80) // a one-hour clock change shifts a single night, not the whole week
    }

    func testSplitSleepWithShortBreakIsOneNight() {
        var s = HealthSnapshot()
        s.stages = [StageInterval(stage: .core, start: date(1, 23), end: date(1, 26)),
                    StageInterval(stage: .core, start: date(1, 27.5), end: date(1, 31))]
        let nights = NightBuilder.build(from: s, calendar: cal)
        XCTAssertEqual(nights.count, 1)
        XCTAssertEqual(nights[0].totalSleep, 6.5 * 3600, accuracy: 1)
        XCTAssertEqual(nights[0].awakeAfterOnset, 1.5 * 3600, accuracy: 1)
        XCTAssertEqual(nights[0].awakenings, 1)
    }

    func testLongBreakKeepsTheLongerSleep() {
        var s = HealthSnapshot()
        s.stages = [StageInterval(stage: .core, start: date(1, 23), end: date(1, 26)),
                    StageInterval(stage: .core, start: date(1, 28.5), end: date(1, 32.5))]
        let nights = NightBuilder.build(from: s, calendar: cal)
        XCTAssertEqual(nights.count, 1)
        XCTAssertEqual(nights[0].totalSleep, 4 * 3600, accuracy: 1)
    }

    func testNightWithoutStagesOrVitals() {
        var s = HealthSnapshot()
        for d in 1...10 {
            s.stages.append(StageInterval(stage: .asleep, start: date(d, 23), end: date(d, 31), source: "otherApp"))
        }
        let nights = NightBuilder.build(from: s, calendar: cal)
        let reports = Analyzer.analyze(nights: nights, tags: [:], sessions: [], calendar: cal)
        let last = reports.last!
        XCTAssertEqual(last.night.deep, 0)
        XCTAssertNil(last.sleepScore.components.first { $0.id == "stages" }) // no stages: not scored as zero
        XCTAssertGreaterThan(last.sleepScore.value, 85)
        XCTAssertTrue(last.vitals.isEmpty)
        XCTAssertFalse(last.illness.hasBaseline)
        XCTAssertEqual(last.healthScore.components.map(\.id), ["sleep", "week"])
    }

    func testEmptySnapshot() {
        XCTAssertTrue(NightBuilder.build(from: HealthSnapshot(), calendar: cal).isEmpty)
        XCTAssertTrue(Analyzer.analyze(nights: [], tags: [:], sessions: [], calendar: cal).isEmpty)
    }

    func testCalibrationCountsEarlierNights() {
        let reports = Analyzer.analyze(nights: NightBuilder.build(from: snapshot(nights: 16), calendar: cal), tags: [:], sessions: [], calendar: cal)
        XCTAssertEqual(reports[0].baselineNights, 0)
        XCTAssertNil(reports[5].reading(.sleepingHeartRate)?.baseline) // under 7 nights: no comparison yet
        XCTAssertTrue(reports[10].isCalibrating)
        XCTAssertNotNil(reports[10].reading(.sleepingHeartRate)?.baseline)
        XCTAssertEqual(reports[15].baselineNights, 15)
        XCTAssertFalse(reports[15].isCalibrating)
    }

    // MARK: HRV

    private func beats(_ intervals: [Double], gapBefore: Set<Int> = []) -> [HRVMath.Beat] {
        var t = 0.0
        var result = [HRVMath.Beat(time: 0, precededByGap: false)]
        for (i, rr) in intervals.enumerated() {
            t += rr
            result.append(HRVMath.Beat(time: t, precededByGap: gapBefore.contains(i + 1)))
        }
        return result
    }

    func testRMSSDOfAlternatingIntervals() {
        let rr = (0..<40).map { $0 % 2 == 0 ? 1.0 : 1.05 }
        XCTAssertEqual(HRVMath.rmssd(beats(rr)) ?? 0, 50, accuracy: 0.01)
    }

    func testRMSSDSkipsGapsAndArtifacts() {
        var rr = (0..<40).map { $0 % 2 == 0 ? 1.0 : 1.05 }
        rr[20] = 2.05 // missed beat: twice as long
        XCTAssertEqual(HRVMath.rmssd(beats(rr, gapBefore: [10])) ?? 0, 50, accuracy: 0.01)
        XCTAssertNil(HRVMath.rmssd(beats([1, 1.05, 1, 1.05, 1]))) // too short
    }

    func testHRVBaselineUsesTheSameMeasure() {
        var nights = NightBuilder.build(from: snapshot(nights: 12), calendar: cal) // SDNN 50 only
        nights[11].rmssd = 60
        var report = Analyzer.analyze(nights: nights, tags: [:], sessions: [], calendar: cal).last!
        XCTAssertEqual(report.reading(.hrv)?.value, 60)
        XCTAssertEqual(report.reading(.hrv)?.metric, "RMSSD")
        XCTAssertNil(report.reading(.hrv)?.baseline) // no RMSSD history to compare with yet

        for i in nights.indices { nights[i].rmssd = 60 }
        report = Analyzer.analyze(nights: nights, tags: [:], sessions: [], calendar: cal).last!
        XCTAssertEqual(report.reading(.hrv)?.baseline?.center, 60)
    }

    // MARK: Loading

    func testSnapshotMergeReplacesRecentDays() {
        let old = snapshot(nights: 5)
        let cutoff = date(4, 12)
        var newer = HealthSnapshot()
        newer.stages = old.stages.filter { $0.start >= cutoff }
        newer.hrv = [TimedValue(date: date(5, 26), value: 70)]
        let merged = old.merging(newer, from: cutoff)
        XCTAssertEqual(merged.stages.count, old.stages.count)
        // Nights 1–3 are kept; night 4's reading is after the cutoff, so the newer read (only night 5) replaces it.
        XCTAssertEqual(merged.hrv.map(\.value), [50, 50, 50, 70])
        XCTAssertEqual(merged.heartRate.count, old.heartRate.filter { $0.date < cutoff }.count)
    }

    func testSleepWindowsArePaddedAndMerged() {
        let stages = [StageInterval(stage: .core, start: date(1, 23), end: date(1, 25)),
                      StageInterval(stage: .rem, start: date(1, 25.5), end: date(1, 31)),
                      StageInterval(stage: .inBed, start: date(2, 12), end: date(2, 13)),
                      StageInterval(stage: .core, start: date(2, 23), end: date(2, 31))]
        let windows = HealthKitSource.sleepWindows(stages)
        XCTAssertEqual(windows.count, 2)
        XCTAssertEqual(windows[0].start, date(1, 22))
        XCTAssertEqual(windows[0].end, date(1, 32))
    }

    // MARK: Tags and targets

    func testDemoTagsShowEffects() {
        let plan = DemoData.make()
        var tags: [Date: Set<NightTagKind>] = [:]
        for (day, kinds) in plan.tags { tags[Calendar.current.startOfDay(for: day), default: []].formUnion(kinds) }
        let reports = Analyzer.analyze(nights: NightBuilder.build(from: plan.snapshot), tags: tags, sessions: plan.sessions.map(\.entry))
        let caffeine = TagAnalytics.summaries(reports).first { $0.tag == .caffeine }
        XCTAssertNotNil(caffeine?.sleepScore)
        XCTAssertLessThan(caffeine?.sleepScore?.high ?? 0, 0) // clearly worse sleep
        let latency = TagAnalytics.effects(reports, tag: .screens).first { $0.metric == .latency }?.difference
        XCTAssertGreaterThan(latency?.low ?? 0, 0) // clearly longer to fall asleep
    }

    func testZeroTargetHasNoStreak() {
        let now = date(28, 12)
        XCTAssertEqual(ThermalAnalytics.streak([], kind: .cold, target: 0, now: now, calendar: cal), 0)
    }

    func testHeatBucketsSplitByTemperature() {
        let now = date(28, 12)
        let sessions = [
            ThermalEntry(kind: .sauna, start: date(27, 18), end: date(27, 19), temperature: 85, minutes: 30, longestRound: 15),
            ThermalEntry(kind: .sauna, start: date(27, 20), end: date(27, 21), temperature: 95, minutes: 10, longestRound: 10),
            ThermalEntry(kind: .cold, start: date(27, 21), end: date(27, 21), temperature: 8, minutes: 2, longestRound: 2),
        ]
        // History starts this week: weekly view still shows 4 weeks, ending with this one.
        let weeks = ThermalAnalytics.buckets(sessions, kind: .sauna, range: .weeks, now: now, calendar: cal)
        XCTAssertEqual(weeks.count, 4)
        let week = weeks.last!
        XCTAssertEqual(week.sessions, 2)
        XCTAssertEqual(week.minutes, 40)
        XCTAssertEqual(week.bands.map(\.label), ["80–89 °C", "90 °C and up"])
        XCTAssertEqual(ThermalAnalytics.buckets(sessions, kind: .sauna, range: .months, now: now, calendar: cal).count, 3)
        // A long history is capped.
        let old = sessions + [ThermalEntry(kind: .sauna, start: date(1, 18).addingTimeInterval(-400 * 86400), end: date(1, 19), temperature: 80, minutes: 20, longestRound: 10)]
        XCTAssertEqual(ThermalAnalytics.buckets(old, kind: .sauna, range: .weeks, now: now, calendar: cal).count, 13)
        XCTAssertEqual(ThermalAnalytics.buckets(old, kind: .sauna, range: .months, now: now, calendar: cal).count, 12)
        XCTAssertEqual(ThermalAnalytics.HistoryRange.suggested(sessions: 3, firstSession: date(20, 12), now: now), .sessions)
        XCTAssertEqual(ThermalAnalytics.HistoryRange.suggested(sessions: 40, firstSession: date(1, 12).addingTimeInterval(-90 * 86400), now: now), .weeks)
    }
}
