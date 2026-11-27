import Foundation
@testable import SocialConnect

/// Deterministic generator so property tests are reproducible from a seed.
struct SplitMix64: RandomNumberGenerator {
    var state: UInt64
    init(seed: UInt64) { state = seed }
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

enum Fixture {
    /// 2027-01-15 08:00:00 UTC.
    static let now = Date(timeIntervalSince1970: 1_800_000_000)
    static let utc = TimeZone(secondsFromGMT: 0)!
    /// A synthetic point. Not tied to any real venue.
    static let origin = Coordinate(latitude: 10.0, longitude: 106.0)
    static let metersPerDegreeLatitude = 111_194.93

    static let clock = FixedClock(now)
    static var engine: SuggestionEngine { SuggestionEngine(clock: clock) }
    static var context: VenueContext { VenueContext(coordinate: origin, timeZone: utc) }

    /// A coordinate `meters` north of `origin`.
    static func north(_ meters: Double) -> Coordinate {
        Coordinate(latitude: origin.latitude + meters / metersPerDegreeLatitude, longitude: origin.longitude)
    }

    static func venue(
        _ id: String, meters: Double = 100, onMap: Bool? = nil, friends: Int? = nil, community: Int? = nil
    ) -> VenueCandidate {
        VenueCandidate(id: SuggestionID(id), coordinate: north(meters), isOnUserMap: onMap,
                       friendVisitCount: friends, communityCheckinCount: community)
    }

    static func visit(_ id: String, hoursAgo: Double, dwellDuration: TimeInterval? = nil) -> VisitRecord {
        VisitRecord(venueID: SuggestionID(id), date: now.addingTimeInterval(-hoursAgo * 3_600), dwellDuration: dwellDuration)
    }

    static func person(_ id: String, mutual: Int? = nil, plans: Int? = nil, daysAgo: Double? = nil) -> PersonCandidate {
        PersonCandidate(id: SuggestionID(id), mutualFriendCount: mutual, sharedPlanCount: plans,
                        lastSharedPlanAt: daysAgo.map { now.addingTimeInterval(-$0 * 86_400) })
    }

    static func randomVenue(_ rng: inout SplitMix64, index: Int) -> VenueCandidate {
        let north = Double.random(in: -2_500...2_500, using: &rng)
        let east = Double.random(in: -2_500...2_500, using: &rng)
        let coordinate = Coordinate(
            latitude: origin.latitude + north / metersPerDegreeLatitude,
            longitude: origin.longitude + east / metersPerDegreeLatitude)
        return VenueCandidate(
            id: SuggestionID("v\(index)"), coordinate: coordinate,
            isOnUserMap: Bool.random(using: &rng) ? Bool.random(using: &rng) : nil,
            friendVisitCount: Bool.random(using: &rng) ? Int.random(in: 0...20, using: &rng) : nil,
            communityCheckinCount: Bool.random(using: &rng) ? Int.random(in: 0...200, using: &rng) : nil)
    }

    static func randomHistory(_ rng: inout SplitMix64, venueCount: Int, count: Int) -> [VisitRecord] {
        guard venueCount > 0 else { return [] }
        return (0..<count).map { _ in
            VisitRecord(
                venueID: SuggestionID("v\(Int.random(in: 0..<venueCount, using: &rng))"),
                date: now.addingTimeInterval(-Double.random(in: 0...(60 * 86_400), using: &rng)))
        }
    }

    static func randomPerson(_ rng: inout SplitMix64, index: Int) -> PersonCandidate {
        PersonCandidate(
            id: SuggestionID("p\(index)"),
            mutualFriendCount: Bool.random(using: &rng) ? Int.random(in: 0...15, using: &rng) : nil,
            sharedPlanCount: Bool.random(using: &rng) ? Int.random(in: 0...8, using: &rng) : nil,
            lastSharedPlanAt: Bool.random(using: &rng) ? now.addingTimeInterval(-Double.random(in: 0...(400 * 86_400), using: &rng)) : nil)
    }
}
