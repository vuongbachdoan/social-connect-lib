import XCTest
@testable import SocialConnect

/// Fixed scenarios with scores written out from the formulas in the design document.
/// They fail when the scoring changes, which should be a deliberate and reviewed decision.
final class GoldenTests: XCTestCase {
    private typealias F = Fixture

    func testColdStartVenueScore() {
        // distance 100 m, on map, 10 community check-ins, no history.
        // present weights = 0.30 + 0.15 + 0.15 = 0.60, confidence = 0.5 + 0.5 * 0.60 = 0.80
        let d = 100.0
        let weighted = 0.30 * exp(-d / 400) + 0.15 * 1 + 0.15 * (log(11.0) / log(51.0))
        let expected = (weighted / 0.60) * 0.80
        let result = F.engine.suggestVenues(context: F.context, candidates: [F.venue("a", meters: d, onMap: true, community: 10)])
        XCTAssertEqual(result.suggestions[0].score, expected, accuracy: 1e-3)
        XCTAssertEqual(result.suggestions[0].score, 0.6334, accuracy: 1e-3)
    }

    func testFullSignalVenueScore() {
        // Three earlier visits at the same hour on weekdays (Thu, Wed, Tue), none within the repeat window.
        let history = (1...3).map { F.visit("a", hoursAgo: Double($0) * 24) }
        let d = 300.0
        // Visit frequency is a recency-decayed sum of qualifying visits (half-life 30 days),
        // not a flat count: a visit n days old contributes 0.5^(n/30) rather than 1.
        let effectiveVisits = (1...3).reduce(0.0) { $0 + pow(0.5, Double($1) / 30.0) }
        let expected =
            0.30 * exp(-d / 400)
            + 0.15 * 1
            + 0.15 * (log1p(effectiveVisits) / log(11.0))
            + 0.15 * 1
            + 0.10 * (log(3.0) / log(6.0))
            + 0.15 * (log(21.0) / log(51.0))
        let result = F.engine.suggestVenues(
            context: F.context, candidates: [F.venue("a", meters: d, onMap: true, friends: 2, community: 20)], history: history)
        // Σw = 1.0 so confidence = 1.0 and the score is the plain weighted sum.
        XCTAssertEqual(result.suggestions[0].score, expected, accuracy: 1e-3)
        XCTAssertEqual(result.suggestions[0].score, 0.7037, accuracy: 1e-3)
        // `nearby` has value exp(-0.75) = 0.47, below the 0.5 reason threshold, so it is not listed.
        // onYourMap and usualTimeOfDay tie at 0.15 and are ordered by raw value.
        XCTAssertEqual(result.suggestions[0].reasons.map(\.reason), [.onYourMap, .usualTimeOfDay, .popular])
    }

    func testPersonScore() {
        // 3 mutual friends, 2 shared plans, the last one 30 days ago. All three signals present, so confidence = 1.
        let expected = 0.60 * (log(4.0) / log(11.0)) + 0.25 * (log(3.0) / log(6.0)) + 0.15 * pow(0.5, 30.0 / 60.0)
        let result = F.engine.suggestPeople(candidates: [F.person("a", mutual: 3, plans: 2, daysAgo: 30)])
        XCTAssertEqual(result.suggestions[0].score, expected, accuracy: 1e-9)
        XCTAssertEqual(result.suggestions[0].score, 0.6062, accuracy: 1e-3)
        XCTAssertEqual(result.suggestions[0].reasons, [ReasonDetail(reason: .mutualFriends, count: 3), ReasonDetail(reason: .sharedPlans, count: 2)])
    }

    func testMutualFriendsOnlyPersonScore() {
        // Only the 0.60 mutual-friend weight is present: confidence = 0.5 + 0.5 * 0.6 = 0.8.
        let expected = (log(6.0) / log(11.0)) * 0.80
        let result = F.engine.suggestPeople(candidates: [F.person("a", mutual: 5)])
        XCTAssertEqual(result.suggestions[0].score, expected, accuracy: 1e-9)
    }
}
