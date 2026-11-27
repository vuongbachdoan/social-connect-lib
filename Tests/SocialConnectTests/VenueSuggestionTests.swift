import XCTest
@testable import SocialConnect

final class VenueSuggestionTests: XCTestCase {
    private typealias F = Fixture

    func testColdStartUsesDistanceMapAndPopularityOnly() {
        let result = F.engine.suggestVenues(
            context: F.context,
            candidates: [
                F.venue("near", meters: 100, onMap: true, community: 10),
                F.venue("far", meters: 800, onMap: false, community: 100),
            ],
            history: [])
        XCTAssertEqual(result.suggestions.map(\.id), ["near", "far"])
        XCTAssertEqual(result.skippedInvalidCount, 0)
        let reasons = result.suggestions[0].reasons.map(\.reason)
        XCTAssertEqual(reasons, [.nearby, .onYourMap, .popular])
        XCTAssertFalse(reasons.contains(.visitedOften))
        XCTAssertFalse(reasons.contains(.usualTimeOfDay))
        XCTAssertEqual(result.suggestions[0].reasons.last?.count, 10)
    }

    func testSuggestionsAreAlwaysExplained() {
        let result = F.engine.suggestVenues(context: F.context, candidates: [F.venue("a", meters: 1_500)])
        XCTAssertEqual(result.suggestions.count, 1)
        XCTAssertEqual(result.suggestions[0].reasons.map(\.reason), [.nearby])
    }

    func testVisitedOftenAndUsualTimeOutrankAnUnknownVenueAtTheSameDistance() {
        // Same distance, same signals except the user's history.
        let history = (1...6).map { F.visit("regular", hoursAgo: Double($0) * 24) } // same hour on previous days
        let result = F.engine.suggestVenues(
            context: F.context,
            candidates: [F.venue("stranger", meters: 300, onMap: true), F.venue("regular", meters: 300, onMap: true)],
            history: history)
        XCTAssertEqual(result.suggestions.first?.id, "regular")
        let reasons = result.suggestions.first?.reasons.map(\.reason) ?? []
        XCTAssertTrue(reasons.contains(.usualTimeOfDay))
    }

    func testVisitInsideTheWindowScoresLowerThanTheSameVisitJustOutsideIt() {
        let candidates = [F.venue("x", meters: 100, onMap: true)]
        let inside = F.engine.suggestVenues(context: F.context, candidates: candidates, history: [F.visit("x", hoursAgo: 3.9)])
        let outside = F.engine.suggestVenues(context: F.context, candidates: candidates, history: [F.visit("x", hoursAgo: 4.1)])
        // The two visits are 0.2h apart, so every other signal is almost identical.
        XCTAssertLessThan(inside.suggestions[0].score, outside.suggestions[0].score * 0.5)
    }

    func testPassByBelowTheGoldenDwellThresholdDoesNotCountAsAVisit() {
        // Six pass-bys, all well under the default 5-minute golden threshold: none of them
        // stopped, so even repeated presence must not read as interest in the venue.
        let passedBy = (1...6).map { F.visit("x", hoursAgo: Double($0) * 24, dwellDuration: 30) }
        let result = F.engine.suggestVenues(context: F.context, candidates: [F.venue("x", meters: 300, onMap: true)], history: passedBy)
        let reasons = result.suggestions[0].reasons.map(\.reason)
        XCTAssertFalse(reasons.contains(.visitedOften))
        XCTAssertFalse(reasons.contains(.usualTimeOfDay))
    }

    func testDwellAtOrAboveTheGoldenThresholdCountsAsAVisit() {
        let threshold = SuggestionConfiguration.default.goldenDwellThreshold
        let stayed = (1...6).map { F.visit("x", hoursAgo: Double($0) * 24, dwellDuration: threshold) }
        let result = F.engine.suggestVenues(context: F.context, candidates: [F.venue("x", meters: 300, onMap: true)], history: stayed)
        let reasons = result.suggestions[0].reasons
        XCTAssertTrue(reasons.map(\.reason).contains(.visitedOften))
        XCTAssertEqual(reasons.first { $0.reason == .visitedOften }?.count, 6)
    }

    func testCheckInWithNoDwellDataAlwaysCountsRegardlessOfTheGoldenThreshold() {
        // Explicit check-ins have no dwell tracking (dwellDuration is nil) and are inherently deliberate.
        let checkedIn = (1...6).map { F.visit("x", hoursAgo: Double($0) * 24) }
        let result = F.engine.suggestVenues(context: F.context, candidates: [F.venue("x", meters: 300, onMap: true)], history: checkedIn)
        XCTAssertTrue(result.suggestions[0].reasons.map(\.reason).contains(.visitedOften))
    }

    func testOlderQualifyingVisitContributesLessThanAFreshOneToTheFrequencySignal() {
        let candidates = [F.venue("x", meters: 300, onMap: true)]
        // 56 days = exactly 8 weeks apart, so both visits land on the same weekday at the same
        // hour: every other signal matches, isolating the difference to recency decay.
        let fresh = F.engine.suggestVenues(context: F.context, candidates: candidates, history: [F.visit("x", hoursAgo: 25)])
        let stale = F.engine.suggestVenues(context: F.context, candidates: candidates, history: [F.visit("x", hoursAgo: 25 + 56 * 24)])
        // The visit is well past its 30-day half-life, so it must score lower overall.
        XCTAssertLessThan(stale.suggestions[0].score, fresh.suggestions[0].score)
    }

    func testGoldenDwellThresholdAndVisitRecencyHalfLifeMustBePositive() {
        var zeroThreshold = SuggestionConfiguration()
        zeroThreshold.goldenDwellThreshold = 0
        XCTAssertThrowsError(try zeroThreshold.validate()) {
            XCTAssertEqual($0 as? SuggestionConfigurationError, .invalidParameter("goldenDwellThreshold"))
        }
        var zeroHalfLife = SuggestionConfiguration()
        zeroHalfLife.visitRecencyHalfLifeDays = 0
        XCTAssertThrowsError(try zeroHalfLife.validate()) {
            XCTAssertEqual($0 as? SuggestionConfigurationError, .invalidParameter("visitRecencyHalfLifeDays"))
        }
    }

    func testRepeatPenaltyIsExactlyTheConfiguredFactor() throws {
        let candidates = [F.venue("x", meters: 100, onMap: true)]
        // Same history size so the frequency signal is identical; only the visit time changes.
        let inWindow = F.engine.suggestVenues(context: F.context, candidates: candidates, history: [F.visit("x", hoursAgo: 1)])
        // A visit 5h ago has a different hour-of-day, so compare against an engine with the penalty disabled instead.
        var config = SuggestionConfiguration()
        config.repeatPenalty = 1
        let unpenalised = try SuggestionEngine(configuration: config, clock: F.clock)
            .suggestVenues(context: F.context, candidates: candidates, history: [F.visit("x", hoursAgo: 1)])
        XCTAssertEqual(inWindow.suggestions[0].score, unpenalised.suggestions[0].score * 0.3, accuracy: 1e-12)
    }

    func testRepeatPolicyExcludeDropsJustVisitedVenue() throws {
        var config = SuggestionConfiguration()
        config.repeatPolicy = .exclude
        let engine = try SuggestionEngine(configuration: config, clock: F.clock)
        let result = engine.suggestVenues(
            context: F.context,
            candidates: [F.venue("x", meters: 100), F.venue("y", meters: 200)],
            history: [F.visit("x", hoursAgo: 2)])
        XCTAssertEqual(result.suggestions.map(\.id), ["y"])
        XCTAssertEqual(result.skippedInvalidCount, 0)
    }

    func testOutsideRadiusIsDroppedWithoutCountingAsInvalid() {
        let candidates = [F.venue("in", meters: 1_900), F.venue("out", meters: 2_100)]
        let result = F.engine.suggestVenues(context: F.context, candidates: candidates)
        XCTAssertEqual(result.suggestions.map(\.id), ["in"])
        XCTAssertEqual(result.skippedInvalidCount, 0)

        let wide = VenueContext(coordinate: F.origin, timeZone: F.utc, maxRadiusMeters: 3_000)
        XCTAssertEqual(Set(F.engine.suggestVenues(context: wide, candidates: candidates).suggestions.map(\.id)), ["in", "out"])

        let badOverride = VenueContext(coordinate: F.origin, timeZone: F.utc, maxRadiusMeters: .nan)
        XCTAssertEqual(F.engine.suggestVenues(context: badOverride, candidates: candidates).suggestions.map(\.id), ["in"])
    }

    func testExcludedVenuesAreNeverReturned() {
        let result = F.engine.suggestVenues(
            context: F.context, candidates: [F.venue("a"), F.venue("b", meters: 200)], excluding: ["a"])
        XCTAssertEqual(result.suggestions.map(\.id), ["b"])
        XCTAssertEqual(result.skippedInvalidCount, 0)
    }

    func testMalformedCandidatesAreSkippedAndCounted() {
        let candidates = [
            F.venue("ok"),
            VenueCandidate(id: "nan", coordinate: Coordinate(latitude: .nan, longitude: 0)),
            VenueCandidate(id: "range", coordinate: Coordinate(latitude: 95, longitude: 0)),
            VenueCandidate(id: "", coordinate: F.origin),
            VenueCandidate(id: "neg", coordinate: F.origin, communityCheckinCount: -1),
            VenueCandidate(id: "negFriends", coordinate: F.origin, friendVisitCount: -2),
        ]
        let result = F.engine.suggestVenues(context: F.context, candidates: candidates)
        XCTAssertEqual(result.suggestions.map(\.id), ["ok"])
        XCTAssertEqual(result.skippedInvalidCount, 5)
    }

    func testDuplicateIDsKeepTheBestAndCountTheRest() {
        let result = F.engine.suggestVenues(
            context: F.context,
            candidates: [F.venue("d", meters: 900), F.venue("d", meters: 50), F.venue("other", meters: 300)])
        XCTAssertEqual(result.suggestions.filter { $0.id == "d" }.count, 1)
        XCTAssertEqual(result.skippedInvalidCount, 1)
        XCTAssertEqual(result.suggestions.first?.id, "d")
    }

    func testInvalidContextSkipsEverything() {
        let context = VenueContext(coordinate: Coordinate(latitude: .nan, longitude: 0), timeZone: F.utc)
        let result = F.engine.suggestVenues(context: context, candidates: [F.venue("a"), F.venue("b")])
        XCTAssertTrue(result.suggestions.isEmpty)
        XCTAssertEqual(result.skippedInvalidCount, 2)
    }

    func testMalformedHistoryIsIgnored() {
        let history = [
            VisitRecord(venueID: "", date: F.now),
            VisitRecord(venueID: "a", date: Date(timeIntervalSince1970: .nan)),
        ]
        let withBad = F.engine.suggestVenues(context: F.context, candidates: [F.venue("a")], history: history)
        let without = F.engine.suggestVenues(context: F.context, candidates: [F.venue("a")], history: [])
        XCTAssertEqual(withBad, without)
    }

    func testLimitAndTieBreak() {
        let candidates = ["c", "a", "b"].map { F.venue($0, meters: 100) } // identical signals
        let result = F.engine.suggestVenues(context: F.context, candidates: candidates, limit: 2)
        XCTAssertEqual(result.suggestions.map(\.id), ["a", "b"])
        XCTAssertTrue(F.engine.suggestVenues(context: F.context, candidates: candidates, limit: 0).suggestions.isEmpty)
        XCTAssertTrue(F.engine.suggestVenues(context: F.context, candidates: candidates, limit: -3).suggestions.isEmpty)
    }

    func testDisabledSwitchReturnsEmptyWithoutInspectingCandidates() throws {
        var config = SuggestionConfiguration()
        config.isVenueSuggestionEnabled = false
        let engine = try SuggestionEngine(configuration: config, clock: F.clock)
        let bad = [VenueCandidate(id: "", coordinate: Coordinate(latitude: .nan, longitude: .nan))]
        XCTAssertEqual(engine.suggestVenues(context: F.context, candidates: bad), .empty)
    }

    func testUnknownPositionRanksByHabitAndSkipsTheRadiusFilter() {
        let noPosition = VenueContext(coordinate: nil, timeZone: F.utc)
        // 50 km away would be dropped with a position, but there is none to measure from.
        let history = (1...4).map { F.visit("habit", hoursAgo: Double($0) * 24) }
        let result = F.engine.suggestVenues(
            context: noPosition,
            candidates: [F.venue("habit", meters: 50_000, onMap: true), F.venue("other", meters: 10, onMap: true)],
            history: history)
        XCTAssertEqual(result.suggestions.first?.id, "habit")
        XCTAssertEqual(result.suggestions.count, 2)
        let reasons = Set(result.suggestions.flatMap { $0.reasons.map(\.reason) })
        XCTAssertFalse(reasons.contains(.nearby))
        XCTAssertEqual(result.skippedInvalidCount, 0)
    }

    func testUnknownPositionWithNoOtherEvidenceReturnsNothingForUnexplainedVenues() {
        let noPosition = VenueContext(coordinate: nil, timeZone: F.utc)
        let result = F.engine.suggestVenues(context: noPosition, candidates: [F.venue("a"), F.venue("b")])
        XCTAssertTrue(result.suggestions.isEmpty)
        XCTAssertEqual(result.skippedInvalidCount, 0)
    }

    func testZeroWeightSignalIsIgnoredEntirely() throws {
        var config = SuggestionConfiguration()
        config.venueWeights.popularity = 0
        let engine = try SuggestionEngine(configuration: config, clock: F.clock)
        let result = engine.suggestVenues(context: F.context, candidates: [F.venue("a", meters: 50, community: 500)])
        XCTAssertFalse(result.suggestions[0].reasons.map(\.reason).contains(.popular))
    }

    func testEveryWeightedSignalAtZeroValueYieldsNoSuggestionRatherThanAnEmptyExplanation() throws {
        var config = SuggestionConfiguration()
        config.venueWeights = .init()
        config.venueWeights.distance = 0
        let engine = try SuggestionEngine(configuration: config, clock: F.clock)
        // onUserMap = false has value 0 and distance is disabled: nothing explains this venue.
        let result = engine.suggestVenues(context: F.context, candidates: [F.venue("a", onMap: false)])
        XCTAssertTrue(result.suggestions.isEmpty)
        XCTAssertEqual(result.skippedInvalidCount, 0)
    }
}
