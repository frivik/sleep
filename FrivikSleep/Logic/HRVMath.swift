import Foundation

/// RMSSD from the beat-to-beat series Apple Watch records with each HRV reading.
enum HRVMath {
    struct Beat: Hashable {
        /// Seconds since the start of the series.
        var time: TimeInterval
        /// The Watch lost the signal right before this beat, so the interval before it is unknown.
        var precededByGap: Bool
    }

    /// Plausible beat-to-beat intervals (30–200 bpm).
    static let intervalRange: ClosedRange<TimeInterval> = 0.3...2.0
    /// An interval more than 20 % off the one before it is treated as a missed or extra beat.
    static let artifactThreshold = 0.2
    /// Fewer usable pairs than this gives no value.
    static let minimumPairs = 15

    /// Root mean square of successive differences between beat-to-beat intervals, in ms.
    /// Only intervals with no gap between them are paired, and likely artifacts are skipped.
    static func rmssd(_ beats: [Beat]) -> Double? {
        let sorted = beats.sorted { $0.time < $1.time }
        guard sorted.count > 2 else { return nil }
        var sumOfSquares = 0.0
        var pairs = 0
        var previous: TimeInterval? // last clean interval, nil after a gap or artifact
        for i in 1..<sorted.count {
            let interval = sorted[i].time - sorted[i - 1].time
            guard !sorted[i].precededByGap, intervalRange.contains(interval) else { previous = nil; continue }
            if let p = previous {
                if abs(interval - p) / p > artifactThreshold { previous = nil; continue }
                let diff = (interval - p) * 1000
                sumOfSquares += diff * diff
                pairs += 1
            }
            previous = interval
        }
        guard pairs >= minimumPairs else { return nil }
        return (sumOfSquares / Double(pairs)).squareRoot()
    }
}
