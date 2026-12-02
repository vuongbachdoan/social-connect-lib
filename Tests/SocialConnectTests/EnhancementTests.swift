import Foundation
import XCTest
@testable import SocialConnect

private typealias F = Fixture

final class EnhancementTests: XCTestCase {
    private func engine(_ edit: (inout SuggestionConfiguration) -> Void) throws -> SuggestionEngine {
        var configuration = SuggestionConfiguration()
        edit(&configuration)
        return try SuggestionEngine(configuration: configuration, clock: F.clock)
    }

    private func venue(_ id: String, meters: Double = 100, category: String? = nil) -> VenueCandidate {
        VenueCandidate(id: SuggestionID(id), coordinate: F.north(meters), isOnUserMap: true,
                       categoryID: category.map { SuggestionID($0) })
    }

    private func visit(_ id: String, category: String?, hoursAgo: Double = 48, dwell: TimeInterval? = nil) -> VisitRecord {
        VisitRecord(venueID: SuggestionID(id), date: F.now.addingTimeInterval(-hoursAgo * 3_600),
                    dwellDuration: dwell, categoryID: category.map { SuggestionID($0) })
    }

    // MARK: distance in the reason

    func testNearbyReasonCarriesTheDistance() {
        let result = F.engine.suggestVenues(context: F.context, candidates: [venue("a", meters: 120)])
        let nearby = result.suggestions[0].reasons.first { $0.reason == .nearby }
        XCTAssertNotNil(nearby)
        XCTAssertEqual(nearby?.distanceMeters ?? -1, 120, accuracy: 1)
        XCTAssertTrue(result.suggestions[0].reasons.filter { $0.reason != .nearby }.allSatisfy { $0.distanceMeters == nil })
    }

    func testReasonWithoutDistanceKeepsItsOldShape() {
        XCTAssertEqual(ReasonDetail(reason: .popular, count: 4), ReasonDetail(reason: .popular, count: 4, distanceMeters: nil))
    }

    // MARK: favourite category

    func testCategoryIsIgnoredByDefault() {
        let history = [visit("old", category: "cafe"), visit("old2", category: "cafe")]
        let plain = F.engine.suggestVenues(context: F.context, candidates: [venue("a")], history: history)
        let tagged = F.engine.suggestVenues(context: F.context, candidates: [venue("a", category: "cafe")], history: history)
        XCTAssertEqual(plain.suggestions[0].score, tagged.suggestions[0].score, accuracy: 1e-12)
        XCTAssertFalse(tagged.suggestions[0].reasons.contains { $0.reason == .favoriteCategory })
    }

    func testFavouriteCategoryLiftsMatchingVenues() throws {
        let engine = try engine { $0.venueWeights.categoryAffinity = 0.2 }
        let history = (0..<4).map { visit("h\($0)", category: "cafe", hoursAgo: Double(24 * ($0 + 1))) }
        let result = engine.suggestVenues(
            context: F.context,
            candidates: [venue("bar", category: "bar"), venue("cafe", category: "cafe")],
            history: history)
        XCTAssertEqual(result.suggestions.map(\.id), ["cafe", "bar"])
        XCTAssertTrue(result.suggestions[0].reasons.contains { $0.reason == .favoriteCategory })
    }

    func testOneVisitIsWeakerEvidenceThanSeveral() throws {
        let engine = try engine { $0.venueWeights.categoryAffinity = 0.2 }
        let one = engine.suggestVenues(context: F.context, candidates: [venue("c", category: "cafe")],
                                       history: [visit("h", category: "cafe")]).suggestions[0].score
        let many = engine.suggestVenues(context: F.context, candidates: [venue("c", category: "cafe")],
                                        history: (0..<5).map { visit("h\($0)", category: "cafe") }).suggestions[0].score
        XCTAssertLessThan(one, many)
    }

    func testPassByVisitsDoNotBuildACategoryProfile() throws {
        let engine = try engine { $0.venueWeights.categoryAffinity = 0.2 }
        let passBys = (0..<5).map { visit("p\($0)", category: "cafe", dwell: 30) }
        let result = engine.suggestVenues(context: F.context, candidates: [venue("c", category: "cafe")], history: passBys)
        XCTAssertFalse(result.suggestions[0].reasons.contains { $0.reason == .favoriteCategory })
    }

    // MARK: diversity

    func testDiversityPenaltyBreaksUpRunsOfOneCategory() throws {
        let candidates = [venue("c1", meters: 50, category: "cafe"), venue("c2", meters: 60, category: "cafe"),
                          venue("c3", meters: 70, category: "cafe"), venue("b1", meters: 300, category: "bar")]
        let plain = F.engine.suggestVenues(context: F.context, candidates: candidates, limit: 4)
        XCTAssertEqual(plain.suggestions.map(\.id), ["c1", "c2", "c3", "b1"])
        let mixed = try engine { $0.diversityPenalty = 0.6 }
            .suggestVenues(context: F.context, candidates: candidates, limit: 4)
        XCTAssertEqual(mixed.suggestions.map(\.id), ["c1", "b1", "c2", "c3"])
        let scores = mixed.suggestions.map(\.score)
        XCTAssertEqual(scores, scores.sorted(by: >))
    }

    func testDiversityRespectsLimitAndUncategorisedVenues() throws {
        let candidates = [venue("a", meters: 50), venue("b", meters: 60), venue("c", meters: 70, category: "cafe")]
        let result = try engine { $0.diversityPenalty = 0.5 }
            .suggestVenues(context: F.context, candidates: candidates, limit: 2)
        XCTAssertEqual(result.suggestions.map(\.id), ["a", "b"])
    }

    // MARK: shared venues

    func testSharedVenuesSignalIsOffByDefault() {
        let withVenues = PersonCandidate(id: "p", mutualFriendCount: 3, sharedVenueCount: 4)
        let without = PersonCandidate(id: "p", mutualFriendCount: 3)
        XCTAssertEqual(F.engine.suggestPeople(candidates: [withVenues]).suggestions[0].score,
                       F.engine.suggestPeople(candidates: [without]).suggestions[0].score, accuracy: 1e-12)
    }

    func testSharedVenuesLiftPeopleWhenEnabled() throws {
        let engine = try engine { $0.personWeights.sharedVenues = 0.3 }
        let result = engine.suggestPeople(candidates: [
            PersonCandidate(id: "a", mutualFriendCount: 3, sharedVenueCount: 0),
            PersonCandidate(id: "b", mutualFriendCount: 3, sharedVenueCount: 5),
        ])
        XCTAssertEqual(result.suggestions.map(\.id), ["b", "a"])
        XCTAssertTrue(result.suggestions[0].reasons.contains(ReasonDetail(reason: .sharedVenues, count: 5)))
    }

    func testNegativeSharedVenueCountIsSkipped() {
        let result = F.engine.suggestPeople(candidates: [PersonCandidate(id: "a", mutualFriendCount: 2, sharedVenueCount: -1)])
        XCTAssertTrue(result.suggestions.isEmpty)
        XCTAssertEqual(result.skippedInvalidCount, 1)
    }

    // MARK: configuration

    func testNewParametersAreValidated() {
        func rejected(_ edit: (inout SuggestionConfiguration) -> Void) -> Bool {
            var configuration = SuggestionConfiguration()
            edit(&configuration)
            return (try? configuration.validate()) == nil
        }
        XCTAssertTrue(rejected { $0.diversityPenalty = 1.5 })
        XCTAssertTrue(rejected { $0.diversityPenalty = -0.1 })
        XCTAssertTrue(rejected { $0.categoryEvidenceVisits = 0 })
        XCTAssertTrue(rejected { $0.sharedVenueSaturation = 0 })
        XCTAssertTrue(rejected { $0.venueWeights.categoryAffinity = -1 })
        XCTAssertTrue(rejected { $0.personWeights.sharedVenues = .nan })
        XCTAssertFalse(rejected { _ in })
    }

    // MARK: arrival policy configuration

    func testDefaultArrivalConfigurationMatchesTheStaticConstants() {
        let configuration = VenueArrivalPolicy.Configuration.default
        XCTAssertEqual(configuration.regionRadiusMeters, VenueArrivalPolicy.regionRadiusMeters)
        XCTAssertEqual(configuration.foregroundDistanceMeters, VenueArrivalPolicy.foregroundDistanceMeters)
        XCTAssertEqual(configuration.maximumHorizontalAccuracyMeters, VenueArrivalPolicy.maximumHorizontalAccuracyMeters)
        XCTAssertEqual(configuration.notificationCooldown, VenueArrivalPolicy.notificationCooldown)
    }

    func testCustomConfigurationChangesWhatArrivalsAreAccepted() {
        let strict = VenueArrivalPolicy.Configuration(foregroundDistanceMeters: 80, maximumHorizontalAccuracyMeters: 40)
        let event = VenueArrivalPolicy.Event.location(distanceMeters: 100, horizontalAccuracyMeters: 30)
        XCTAssertTrue(VenueArrivalPolicy.accepts(event))
        XCTAssertFalse(VenueArrivalPolicy.accepts(event, configuration: strict))
    }

    func testScalingTheCooldownBacksOffNotifications() {
        let base = VenueArrivalPolicy.Configuration.default
        let longer = base.scalingCooldown(by: 3)
        XCTAssertEqual(longer.notificationCooldown, base.notificationCooldown * 3)
        XCTAssertEqual(base.scalingCooldown(by: 0.5), base)
        XCTAssertEqual(base.scalingCooldown(by: .nan), base)
        let last = F.now.addingTimeInterval(-base.notificationCooldown - 1)
        XCTAssertNotNil(VenueArrivalPolicy.action(for: .regionEntry, isOnUserMap: true, lastNotificationAt: last, now: F.now))
        XCTAssertNil(VenueArrivalPolicy.action(for: .regionEntry, isOnUserMap: true, lastNotificationAt: last,
                                               now: F.now, configuration: longer))
    }
}
