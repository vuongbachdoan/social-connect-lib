import Foundation

/// Hour of day and weekday/weekend of an instant in a time zone.
/// Computed arithmetically (no `Calendar`) because it runs once per past visit.
struct LocalTime {
    let hour: Double
    let isWeekend: Bool

    init(_ date: Date, timeZone: TimeZone) {
        let utc = date.timeIntervalSince1970
        let local = utc + Double(timeZone.secondsFromGMT(for: date))
        let days = (local / 86_400).rounded(.down)
        let secondsOfDay = local - days * 86_400
        hour = secondsOfDay / 3_600
        // 1970-01-01 was a Thursday. With Sunday = 0, Thursday = 4.
        let weekday = ((Int(days) + 4) % 7 + 7) % 7
        isWeekend = weekday == 0 || weekday == 6
    }
}

enum TimeAffinity {
    /// Mean closeness of the user's past visits to "now", in `0...1`, or `nil` when there are no visits.
    ///
    /// Each visit contributes a Gaussian of the circular hour-of-day difference, scaled by
    /// `offDayFactor` when it fell on the other kind of day (weekday vs weekend).
    static func value(visits: [Date], now: LocalTime, timeZone: TimeZone, sigmaHours: Double, offDayFactor: Double) -> Double? {
        guard !visits.isEmpty else { return nil }
        let twoSigmaSquared = 2 * sigmaHours * sigmaHours
        var sum = 0.0
        for visit in visits {
            let local = LocalTime(visit, timeZone: timeZone)
            let raw = abs(local.hour - now.hour)
            let delta = min(raw, 24 - raw)
            let kernel = exp(-(delta * delta) / twoSigmaSquared)
            sum += local.isWeekend == now.isWeekend ? kernel : kernel * offDayFactor
        }
        return Normalization.clamp01(sum / Double(visits.count))
    }
}
