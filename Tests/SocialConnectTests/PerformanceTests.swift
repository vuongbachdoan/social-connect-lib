import XCTest
@testable import SocialConnect

final class PerformanceTests: XCTestCase {
    private typealias F = Fixture

    private func workload() -> (candidates: [VenueCandidate], history: [VisitRecord]) {
        var rng = SplitMix64(seed: 7)
        let candidates = (0..<500).map { F.randomVenue(&rng, index: $0) }
        return (candidates, F.randomHistory(&rng, venueCount: 500, count: 5_000))
    }

    /// Requirement 6.1: 500 candidates and 5,000 history records in under 50 ms.
    /// Asserted on the host running the tests. Measure on the oldest supported iPhone before relying on it there.
    func testVenueSuggestionWithinBudget() {
        let (candidates, history) = workload()
        _ = F.engine.suggestVenues(context: F.context, candidates: candidates, history: history)
        let runs = 20
        var worst = 0.0
        var total = 0.0
        for _ in 0..<runs {
            let start = DispatchTime.now().uptimeNanoseconds
            _ = F.engine.suggestVenues(context: F.context, candidates: candidates, history: history)
            let seconds = Double(DispatchTime.now().uptimeNanoseconds - start) / 1e9
            worst = max(worst, seconds)
            total += seconds
        }
        print("venue suggestions, 500 candidates / 5000 visits: mean \(total / Double(runs) * 1_000) ms, worst \(worst * 1_000) ms")
        XCTAssertLessThan(worst, 0.050)
    }

    func testMeasureVenueSuggestion() {
        let (candidates, history) = workload()
        measure { _ = F.engine.suggestVenues(context: F.context, candidates: candidates, history: history) }
    }

    func testMeasurePeopleSuggestion() {
        var rng = SplitMix64(seed: 9)
        let people = (0..<500).map { F.randomPerson(&rng, index: $0) }
        measure { _ = F.engine.suggestPeople(candidates: people) }
    }
}
