import Foundation

/// Helpers that map raw signals onto `0...1`.
enum Normalization {
    static func clamp01(_ value: Double) -> Double {
        guard value.isFinite else { return 0 }
        return min(1, max(0, value))
    }

    /// `ln(1 + n) / ln(1 + saturation)`, capped at 1. Diminishing returns for large counts.
    static func logSaturation(_ count: Int, saturation: Double) -> Double {
        guard count > 0 else { return 0 }
        return clamp01(log1p(Double(count)) / log1p(saturation))
    }

    /// Same as `logSaturation(_:saturation:)` but for a continuous, already-weighted count
    /// (for example a recency-decayed sum of qualifying visits) rather than a raw integer.
    static func logSaturation(_ value: Double, saturation: Double) -> Double {
        guard value.isFinite, value > 0 else { return 0 }
        return clamp01(log1p(value) / log1p(saturation))
    }

    /// `exp(-x / scale)` for `x >= 0`. 1 at zero, falling towards 0.
    static func exponentialDecay(_ x: Double, scale: Double) -> Double {
        clamp01(exp(-max(0, x) / scale))
    }

    /// `0.5 ^ (x / halfLife)` for `x >= 0`.
    static func halfLifeDecay(_ x: Double, halfLife: Double) -> Double {
        clamp01(pow(0.5, max(0, x) / halfLife))
    }
}
