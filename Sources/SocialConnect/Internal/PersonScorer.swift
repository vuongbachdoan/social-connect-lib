import Foundation

struct PersonScorer {
    let configuration: SuggestionConfiguration

    func suggest(
        candidates: [PersonCandidate],
        excluding: PersonExclusions,
        now: Date,
        limit: Int
    ) -> SuggestionResult {
        let weights = configuration.personWeights
        let totalWeight = weights.all.reduce(0.0) { $0 + $1.1 }

        var skipped = 0
        var scored: [Suggestion] = []
        scored.reserveCapacity(min(candidates.count, 64))

        for candidate in candidates {
            guard Self.isValid(candidate) else { skipped += 1; continue }
            if excluding.contains(candidate.id) { continue }

            var signals: [Signal] = []
            if let mutual = candidate.mutualFriendCount {
                signals.append(Signal(
                    reason: .mutualFriends, weight: weights.mutualFriends,
                    value: Normalization.logSaturation(mutual, saturation: configuration.mutualFriendSaturation), count: mutual))
            }
            if let plans = candidate.sharedPlanCount {
                signals.append(Signal(
                    reason: .sharedPlans, weight: weights.sharedPlans,
                    value: Normalization.logSaturation(plans, saturation: configuration.sharedPlanSaturation), count: plans))
            }
            if let last = candidate.lastSharedPlanAt {
                let days = now.timeIntervalSince(last) / 86_400
                signals.append(Signal(
                    reason: .sharedPlans, weight: weights.sharedPlanRecency,
                    value: Normalization.halfLifeDecay(days, halfLife: configuration.sharedPlanHalfLifeDays),
                    count: candidate.sharedPlanCount))
            }

            if let venues = candidate.sharedVenueCount {
                signals.append(Signal(
                    reason: .sharedVenues, weight: weights.sharedVenues,
                    value: Normalization.logSaturation(venues, saturation: configuration.sharedVenueSaturation), count: venues))
            }
            guard let score = Scoring.score(of: signals, totalWeight: totalWeight) else { continue }
            let reasons = Scoring.reasons(of: signals, threshold: configuration.reasonThreshold, maxReasons: configuration.maxReasons)
            guard !reasons.isEmpty else { continue }
            scored.append(Suggestion(id: candidate.id, score: score, reasons: reasons))
        }

        let ranked = Ranking.finalize(scored, limit: limit)
        return SuggestionResult(suggestions: ranked.suggestions, skippedInvalidCount: skipped + ranked.duplicates)
    }

    private static func isValid(_ candidate: PersonCandidate) -> Bool {
        !candidate.id.rawValue.isEmpty
            && (candidate.mutualFriendCount ?? 0) >= 0
            && (candidate.sharedPlanCount ?? 0) >= 0
            && (candidate.sharedVenueCount ?? 0) >= 0
            && (candidate.lastSharedPlanAt?.timeIntervalSince1970.isFinite ?? true)
    }
}
