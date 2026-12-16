import Foundation

enum Stats {
    static func mean(_ x: [Double]) -> Double? {
        x.isEmpty ? nil : x.reduce(0, +) / Double(x.count)
    }

    static func median(_ x: [Double]) -> Double? {
        guard !x.isEmpty else { return nil }
        let s = x.sorted()
        let m = s.count / 2
        return s.count % 2 == 0 ? (s[m - 1] + s[m]) / 2 : s[m]
    }

    static func standardDeviation(_ x: [Double]) -> Double? {
        guard x.count > 1, let m = mean(x) else { return nil }
        return (x.map { ($0 - m) * ($0 - m) }.reduce(0, +) / Double(x.count - 1)).squareRoot()
    }

    /// Robust spread: median absolute deviation scaled to match the SD of a normal distribution.
    static func robustSD(_ x: [Double]) -> Double? {
        guard x.count > 2, let med = median(x), let mad = median(x.map { abs($0 - med) }) else { return nil }
        return mad * 1.4826
    }

    struct Difference {
        var meanA: Double
        var meanB: Double
        var countA: Int
        var countB: Int
        /// meanA − meanB
        var difference: Double
        /// Half-width of the ~95 % confidence interval.
        var margin: Double

        var low: Double { difference - margin }
        var high: Double { difference + margin }
        /// The interval excludes zero.
        var isClear: Bool { low > 0 || high < 0 }
    }

    /// Welch comparison of two groups, with a t-based 95 % interval.
    static func difference(_ a: [Double], _ b: [Double]) -> Difference? {
        guard a.count >= 2, b.count >= 2, let ma = mean(a), let mb = mean(b),
              let sa = standardDeviation(a), let sb = standardDeviation(b) else { return nil }
        let va = sa * sa / Double(a.count)
        let vb = sb * sb / Double(b.count)
        let se = (va + vb).squareRoot()
        let df = (va + vb) * (va + vb) / ((va * va) / Double(a.count - 1) + (vb * vb) / Double(b.count - 1))
        return Difference(meanA: ma, meanB: mb, countA: a.count, countB: b.count,
                          difference: ma - mb, margin: tCritical(df: df.isFinite ? df : 1) * se)
    }

    /// Two-sided 97.5 % quantile of Student's t.
    static func tCritical(df: Double) -> Double {
        let table: [(Double, Double)] = [(1, 12.71), (2, 4.30), (3, 3.18), (4, 2.78), (5, 2.57), (6, 2.45), (7, 2.36),
                                         (8, 2.31), (9, 2.26), (10, 2.23), (12, 2.18), (15, 2.13), (20, 2.09),
                                         (25, 2.06), (30, 2.04), (40, 2.02), (60, 2.00), (120, 1.98)]
        for (d, t) in table where df <= d { return t }
        return 1.96
    }

    /// Pearson correlation.
    static func correlation(_ x: [Double], _ y: [Double]) -> Double? {
        guard x.count == y.count, x.count > 2, let mx = mean(x), let my = mean(y) else { return nil }
        var sxy = 0.0, sxx = 0.0, syy = 0.0
        for i in x.indices {
            sxy += (x[i] - mx) * (y[i] - my)
            sxx += (x[i] - mx) * (x[i] - mx)
            syy += (y[i] - my) * (y[i] - my)
        }
        guard sxx > 0, syy > 0 else { return nil }
        return sxy / (sxx * syy).squareRoot()
    }

    static func clamp(_ x: Double, _ lo: Double = 0, _ hi: Double = 1) -> Double { min(hi, max(lo, x)) }

    /// Linear interpolation through (x, y) points sorted by x, flat outside.
    static func interpolate(_ x: Double, _ points: [(Double, Double)]) -> Double {
        guard let first = points.first, let last = points.last else { return 0 }
        if x <= first.0 { return first.1 }
        if x >= last.0 { return last.1 }
        for i in 1..<points.count where x <= points[i].0 {
            let (x0, y0) = points[i - 1], (x1, y1) = points[i]
            return y0 + (y1 - y0) * (x - x0) / (x1 - x0)
        }
        return last.1
    }
}
