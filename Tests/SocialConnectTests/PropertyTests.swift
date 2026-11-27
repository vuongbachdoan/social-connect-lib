import XCTest
@testable import SocialConnect

/// Randomised checks. Every case is generated from a seed, so a failure message names the seed to replay.
final class PropertyTests: XCTestCase {
    private typealias F = Fixture
    private let seeds: Range<UInt64> = 0..<200

    private struct Scenario {
        var candidates: [VenueCandidate]
        var history: [VisitRecord]
        var limit: Int
    }

    private func scenario(_ rng: inout SplitMix64) -> Scenario {
        let count = Int.random(in: 0...60, using: &rng)
        let candidates = (0..<count).map { F.randomVenue(&rng, index: $0) }
        let history = F.randomHistory(&rng, venueCount: count, count: Int.random(in: 0...200, using: &rng))
        return Scenario(candidates: candidates, history: history, limit: Int.random(in: 0...12, using: &rng))
    }

    // Property 1: score range and finiteness
    func testScoresAreFiniteAndWithinUnitRange() {
        for seed in seeds {
            var rng = SplitMix64(seed: seed)
            let s = scenario(&rng)
            let venues = F.engine.suggestVenues(context: F.context, candidates: s.candidates, history: s.history, limit: 1_000)
            let people = F.engine.suggestPeople(candidates: (0..<40).map { F.randomPerson(&rng, index: $0) }, limit: 1_000)
            for item in venues.suggestions + people.suggestions {
                XCTAssertTrue(item.score.isFinite && (0...1).contains(item.score), "seed \(seed)")
            }
        }
    }

    // Property 2: determinism, including under reordering of the inputs
    func testResultsAreDeterministicAndIndependentOfInputOrder() {
        for seed in seeds {
            var rng = SplitMix64(seed: seed)
            let s = scenario(&rng)
            let first = F.engine.suggestVenues(context: F.context, candidates: s.candidates, history: s.history, limit: s.limit)
            XCTAssertEqual(first, F.engine.suggestVenues(context: F.context, candidates: s.candidates, history: s.history, limit: s.limit), "seed \(seed)")
            let shuffled = F.engine.suggestVenues(
                context: F.context,
                candidates: s.candidates.shuffled(using: &rng),
                history: s.history.shuffled(using: &rng), limit: s.limit)
            XCTAssertEqual(first, shuffled, "seed \(seed)")

            let people = (0..<30).map { F.randomPerson(&rng, index: $0) }
            XCTAssertEqual(
                F.engine.suggestPeople(candidates: people),
                F.engine.suggestPeople(candidates: people.shuffled(using: &rng)), "seed \(seed)")
        }
    }

    // Properties 3 and 4: order and limit
    func testResultsAreOrderedAndRespectTheLimit() {
        for seed in seeds {
            var rng = SplitMix64(seed: seed)
            let s = scenario(&rng)
            let result = F.engine.suggestVenues(context: F.context, candidates: s.candidates, history: s.history, limit: s.limit)
            XCTAssertLessThanOrEqual(result.suggestions.count, max(0, s.limit), "seed \(seed)")
            for (a, b) in zip(result.suggestions, result.suggestions.dropFirst()) {
                XCTAssertTrue(a.score > b.score || (a.score == b.score && a.id < b.id), "seed \(seed)")
            }
        }
    }

    // Property 5: exclusions
    func testExcludedIDsNeverAppear() {
        for seed in seeds {
            var rng = SplitMix64(seed: seed)
            let s = scenario(&rng)
            let excluded = Set(s.candidates.filter { _ in Bool.random(using: &rng) }.map(\.id))
            let venues = F.engine.suggestVenues(context: F.context, candidates: s.candidates, history: s.history, excluding: excluded, limit: 1_000)
            XCTAssertTrue(venues.suggestions.allSatisfy { !excluded.contains($0.id) }, "seed \(seed)")

            let people = (0..<40).map { F.randomPerson(&rng, index: $0) }
            func pick() -> Set<SuggestionID> { Set(people.filter { _ in Int.random(in: 0..<5, using: &rng) == 0 }.map(\.id)) }
            let exclusions = PersonExclusions(selfID: people.first?.id, friendIDs: pick(), pendingIDs: pick(), blockedIDs: pick(), dismissedIDs: pick())
            let result = F.engine.suggestPeople(candidates: people, excluding: exclusions, limit: 1_000)
            XCTAssertTrue(result.suggestions.allSatisfy { !exclusions.contains($0.id) }, "seed \(seed)")
        }
    }

    // Property 6: closer never scores lower when everything else is equal
    func testNearerVenueNeverScoresLower() {
        for seed in seeds {
            var rng = SplitMix64(seed: seed)
            let onMap: Bool? = Bool.random(using: &rng) ? Bool.random(using: &rng) : nil
            let friends: Int? = Bool.random(using: &rng) ? Int.random(in: 0...20, using: &rng) : nil
            let community: Int? = Bool.random(using: &rng) ? Int.random(in: 0...200, using: &rng) : nil
            let d1 = Double.random(in: 0...1_900, using: &rng)
            let d2 = Double.random(in: d1...1_900, using: &rng)
            let result = F.engine.suggestVenues(
                context: F.context,
                candidates: [F.venue("near", meters: d1, onMap: onMap, friends: friends, community: community),
                             F.venue("far", meters: d2, onMap: onMap, friends: friends, community: community)])
            let near = result.suggestions.first { $0.id == "near" }?.score ?? 0
            let far = result.suggestions.first { $0.id == "far" }?.score ?? 0
            XCTAssertGreaterThanOrEqual(near, far, "seed \(seed) d1=\(d1) d2=\(d2)")
        }
    }

    // Properties 7 and 8: missing signals and reasons
    func testRemovingSignalsKeepsSuggestionsExplained() {
        for seed in seeds {
            var rng = SplitMix64(seed: seed)
            let base = F.randomVenue(&rng, index: 0)
            let nearby = VenueCandidate(id: base.id, coordinate: F.north(Double.random(in: 0...1_800, using: &rng)),
                                        isOnUserMap: true, friendVisitCount: 3, communityCheckinCount: 30)
            let variants = [
                nearby,
                VenueCandidate(id: nearby.id, coordinate: nearby.coordinate, friendVisitCount: 3, communityCheckinCount: 30),
                VenueCandidate(id: nearby.id, coordinate: nearby.coordinate, isOnUserMap: true, communityCheckinCount: 30),
                VenueCandidate(id: nearby.id, coordinate: nearby.coordinate, isOnUserMap: true, friendVisitCount: 3),
                VenueCandidate(id: nearby.id, coordinate: nearby.coordinate),
            ]
            let history = F.randomHistory(&rng, venueCount: 1, count: Int.random(in: 0...20, using: &rng))
                .map { VisitRecord(venueID: nearby.id, date: $0.date) }
            for variant in variants {
                let result = F.engine.suggestVenues(context: F.context, candidates: [variant], history: history)
                XCTAssertEqual(result.suggestions.count, 1, "seed \(seed)")
                for suggestion in result.suggestions {
                    XCTAssertTrue((1...3).contains(suggestion.reasons.count), "seed \(seed)")
                    XCTAssertEqual(Set(suggestion.reasons.map(\.reason)).count, suggestion.reasons.count, "seed \(seed)")
                }
            }
        }
    }

    func testPeopleReasonsAreBoundedAndDistinct() {
        for seed in seeds {
            var rng = SplitMix64(seed: seed)
            let people = (0..<30).map { F.randomPerson(&rng, index: $0) }
            for suggestion in F.engine.suggestPeople(candidates: people, limit: 100).suggestions {
                XCTAssertTrue((1...3).contains(suggestion.reasons.count), "seed \(seed)")
                XCTAssertEqual(Set(suggestion.reasons.map(\.reason)).count, suggestion.reasons.count, "seed \(seed)")
            }
        }
    }

    // Property 9: malformed data is counted, never fatal, and never changes the valid results
    func testMalformedCandidatesAreCountedAndDoNotAffectValidOnes() {
        let bad: [VenueCandidate] = [
            VenueCandidate(id: "bad-nan", coordinate: Coordinate(latitude: .nan, longitude: 1)),
            VenueCandidate(id: "bad-inf", coordinate: Coordinate(latitude: 1, longitude: .infinity)),
            VenueCandidate(id: "bad-range", coordinate: Coordinate(latitude: -91, longitude: 0)),
            VenueCandidate(id: "", coordinate: F.origin),
            VenueCandidate(id: "bad-count", coordinate: F.origin, communityCheckinCount: -5),
        ]
        for seed in seeds {
            var rng = SplitMix64(seed: seed)
            let s = scenario(&rng)
            let clean = F.engine.suggestVenues(context: F.context, candidates: s.candidates, history: s.history, limit: 1_000)
            let count = Int.random(in: 0...bad.count, using: &rng)
            var mixed = s.candidates
            for item in bad.shuffled(using: &rng).prefix(count) {
                mixed.insert(item, at: Int.random(in: 0...mixed.count, using: &rng))
            }
            let dirty = F.engine.suggestVenues(context: F.context, candidates: mixed, history: s.history, limit: 1_000)
            XCTAssertEqual(dirty.suggestions, clean.suggestions, "seed \(seed)")
            XCTAssertEqual(dirty.skippedInvalidCount, clean.skippedInvalidCount + count, "seed \(seed)")
        }
    }

    // Property 10: switches
    func testDisabledEngineReturnsNothing() throws {
        var config = SuggestionConfiguration()
        config.isVenueSuggestionEnabled = false
        config.isPeopleSuggestionEnabled = false
        let engine = try SuggestionEngine(configuration: config, clock: F.clock)
        for seed in seeds {
            var rng = SplitMix64(seed: seed)
            let s = scenario(&rng)
            XCTAssertEqual(engine.suggestVenues(context: F.context, candidates: s.candidates, history: s.history), .empty)
            XCTAssertEqual(engine.suggestPeople(candidates: (0..<10).map { F.randomPerson(&rng, index: $0) }), .empty)
        }
    }
}
