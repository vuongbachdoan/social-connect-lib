import XCTest
@testable import SocialConnect

final class PersonSuggestionTests: XCTestCase {
    private typealias F = Fixture

    func testMutualFriendsAreExplainedWithACount() {
        let result = F.engine.suggestPeople(candidates: [F.person("a", mutual: 3)])
        XCTAssertEqual(result.suggestions.count, 1)
        XCTAssertEqual(result.suggestions[0].reasons, [ReasonDetail(reason: .mutualFriends, count: 3)])
    }

    func testSingleMutualFriendStillGetsAReason() {
        let result = F.engine.suggestPeople(candidates: [F.person("a", mutual: 1)])
        XCTAssertEqual(result.suggestions[0].reasons, [ReasonDetail(reason: .mutualFriends, count: 1)])
    }

    func testMoreMutualFriendsRankHigher() {
        let result = F.engine.suggestPeople(candidates: [F.person("few", mutual: 1), F.person("many", mutual: 8)])
        XCTAssertEqual(result.suggestions.map(\.id), ["many", "few"])
    }

    func testSharedPlansDecayWithTime() {
        let result = F.engine.suggestPeople(candidates: [
            F.person("old", plans: 2, daysAgo: 300), F.person("new", plans: 2, daysAgo: 3),
        ])
        XCTAssertEqual(result.suggestions.map(\.id), ["new", "old"])
        XCTAssertEqual(result.suggestions[0].reasons.map(\.reason), [.sharedPlans])
        XCTAssertEqual(result.suggestions[0].reasons[0].count, 2)
    }

    func testSharedPlanSignalsAreMergedIntoOneReason() {
        let result = F.engine.suggestPeople(candidates: [F.person("a", mutual: 5, plans: 3, daysAgo: 1)])
        let reasons = result.suggestions[0].reasons.map(\.reason)
        XCTAssertEqual(Set(reasons), [.mutualFriends, .sharedPlans])
        XCTAssertEqual(reasons.count, 2)
    }

    func testCandidatesWithoutAnyEvidenceAreDroppedQuietly() {
        let result = F.engine.suggestPeople(candidates: [
            F.person("none"), F.person("zeros", mutual: 0, plans: 0), F.person("real", mutual: 2),
        ])
        XCTAssertEqual(result.suggestions.map(\.id), ["real"])
        XCTAssertEqual(result.skippedInvalidCount, 0)
    }

    func testEachExclusionGroupIsApplied() {
        let candidates = ["me", "friend", "pending", "blocked", "dismissed", "ok"].map { F.person($0, mutual: 4) }
        let exclusions = PersonExclusions(
            selfID: "me", friendIDs: ["friend"], pendingIDs: ["pending"], blockedIDs: ["blocked"], dismissedIDs: ["dismissed"])
        let result = F.engine.suggestPeople(candidates: candidates, excluding: exclusions)
        XCTAssertEqual(result.suggestions.map(\.id), ["ok"])
        XCTAssertEqual(result.skippedInvalidCount, 0)
    }

    func testMalformedCandidatesAreCounted() {
        let result = F.engine.suggestPeople(candidates: [
            PersonCandidate(id: "", mutualFriendCount: 3),
            PersonCandidate(id: "neg", mutualFriendCount: -1),
            PersonCandidate(id: "negPlans", sharedPlanCount: -1),
            PersonCandidate(id: "date", sharedPlanCount: 1, lastSharedPlanAt: Date(timeIntervalSince1970: .infinity)),
            F.person("ok", mutual: 1),
        ])
        XCTAssertEqual(result.suggestions.map(\.id), ["ok"])
        XCTAssertEqual(result.skippedInvalidCount, 4)
    }

    func testFutureSharedPlanDoesNotExceedTheScoreRange() {
        let result = F.engine.suggestPeople(candidates: [F.person("a", plans: 1, daysAgo: -30)])
        let score = result.suggestions[0].score
        XCTAssertTrue((0...1).contains(score))
    }

    func testLimitAndDisabledSwitch() throws {
        let candidates = (0..<5).map { F.person("p\($0)", mutual: $0 + 1) }
        XCTAssertEqual(F.engine.suggestPeople(candidates: candidates, limit: 2).suggestions.count, 2)
        var config = SuggestionConfiguration()
        config.isPeopleSuggestionEnabled = false
        let engine = try SuggestionEngine(configuration: config, clock: F.clock)
        XCTAssertEqual(engine.suggestPeople(candidates: candidates), .empty)
    }

    func testPersonCandidateHasNoFieldForSensitiveData() {
        // Guard the privacy contract: the stored properties are an explicit allow-list.
        let labels = Set(Mirror(reflecting: F.person("a")).children.compactMap(\.label))
        // sharedVenueCount is an aggregate number: it never says which venues.
        XCTAssertEqual(labels, ["id", "mutualFriendCount", "sharedPlanCount", "lastSharedPlanAt", "sharedVenueCount"])
        let exclusionLabels = Set(Mirror(reflecting: PersonExclusions()).children.compactMap(\.label))
        XCTAssertEqual(exclusionLabels, ["selfID", "friendIDs", "pendingIDs", "blockedIDs", "dismissedIDs"])
        let venueLabels = Set(Mirror(reflecting: F.venue("a")).children.compactMap(\.label))
        // categoryID is an opaque host label for the venue itself, not data about a person.
        XCTAssertEqual(venueLabels, ["id", "coordinate", "isOnUserMap", "friendVisitCount", "communityCheckinCount", "categoryID"])
    }
}
