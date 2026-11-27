import Foundation

struct VenueScorer {
    let configuration: SuggestionConfiguration

    func suggest(
        context: VenueContext,
        candidates: [VenueCandidate],
        history: [VisitRecord],
        excluding: Set<SuggestionID>,
        now: Date,
        limit: Int
    ) -> SuggestionResult {
        if let origin = context.coordinate, !origin.isValid {
            return SuggestionResult(suggestions: [], skippedInvalidCount: candidates.count)
        }

        let weights = configuration.venueWeights
        let totalWeight = weights.all.reduce(0.0) { $0 + $1.1 }
        let radius = Self.effectiveRadius(context.maxRadiusMeters, fallback: configuration.maxRadiusMeters)
        let visits = Self.index(history)
        let hasHistory = !visits.isEmpty
        let nowLocal = LocalTime(now, timeZone: context.timeZone)

        var skipped = 0
        var scored: [Suggestion] = []
        scored.reserveCapacity(min(candidates.count, 256))

        for candidate in candidates {
            guard Self.isValid(candidate) else { skipped += 1; continue }
            if excluding.contains(candidate.id) { continue }

            let distance = context.coordinate.map { Geo.distanceMeters($0, candidate.coordinate) }
            if let distance, distance > radius { continue }

            let own = visits[candidate.id] ?? []
            if let last = own.last,
               now.timeIntervalSince(last) <= configuration.repeatWindow,
               configuration.repeatPolicy == .exclude {
                continue
            }

            var signals: [Signal] = []
            if let distance {
                signals.append(Signal(reason: .nearby, weight: weights.distance,
                                      value: Normalization.exponentialDecay(distance, scale: configuration.distanceScaleMeters), count: nil))
            }
            if let onMap = candidate.isOnUserMap {
                signals.append(Signal(reason: .onYourMap, weight: weights.onUserMap, value: onMap ? 1 : 0, count: nil))
            }
            if hasHistory {
                signals.append(Signal(
                    reason: .visitedOften, weight: weights.visitFrequency,
                    value: Normalization.logSaturation(own.count, saturation: configuration.visitSaturation),
                    count: own.isEmpty ? nil : own.count))
            }
            if let affinity = TimeAffinity.value(
                visits: own, now: nowLocal, timeZone: context.timeZone,
                sigmaHours: configuration.timeSigmaHours, offDayFactor: configuration.offDayFactor) {
                signals.append(Signal(reason: .usualTimeOfDay, weight: weights.timeAffinity, value: affinity, count: nil))
            }
            if let friends = candidate.friendVisitCount {
                signals.append(Signal(
                    reason: .friendsVisited, weight: weights.friendsVisited,
                    value: Normalization.logSaturation(friends, saturation: configuration.friendVisitSaturation), count: friends))
            }
            if let community = candidate.communityCheckinCount {
                signals.append(Signal(
                    reason: .popular, weight: weights.popularity,
                    value: Normalization.logSaturation(community, saturation: configuration.popularitySaturation), count: community))
            }

            guard var score = Scoring.score(of: signals, totalWeight: totalWeight) else { continue }
            let reasons = Scoring.reasons(of: signals, threshold: configuration.reasonThreshold, maxReasons: configuration.maxReasons)
            guard !reasons.isEmpty else { continue }

            if let last = own.last, now.timeIntervalSince(last) <= configuration.repeatWindow {
                score *= configuration.repeatPenalty
            }
            scored.append(Suggestion(id: candidate.id, score: Normalization.clamp01(score), reasons: reasons))
        }

        let ranked = Ranking.finalize(scored, limit: limit)
        return SuggestionResult(suggestions: ranked.suggestions, skippedInvalidCount: skipped + ranked.duplicates)
    }

    private static func isValid(_ candidate: VenueCandidate) -> Bool {
        !candidate.id.rawValue.isEmpty
            && candidate.coordinate.isValid
            && (candidate.friendVisitCount ?? 0) >= 0
            && (candidate.communityCheckinCount ?? 0) >= 0
    }

    private static func effectiveRadius(_ override: Double?, fallback: Double) -> Double {
        if let override, override.isFinite, override > 0 { return override }
        return fallback
    }

    /// Own visits grouped by venue, oldest first. Records with an empty id or a non-finite date are ignored.
    private static func index(_ history: [VisitRecord]) -> [SuggestionID: [Date]] {
        var grouped: [SuggestionID: [Date]] = [:]
        for record in history where !record.venueID.rawValue.isEmpty && record.date.timeIntervalSince1970.isFinite {
            grouped[record.venueID, default: []].append(record.date)
        }
        for key in grouped.keys { grouped[key]?.sort() }
        return grouped
    }
}
