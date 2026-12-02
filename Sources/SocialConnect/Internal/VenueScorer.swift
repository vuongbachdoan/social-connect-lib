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
        let categoryProfile = Self.categoryProfile(
            history, now: now, goldenDwellThreshold: configuration.goldenDwellThreshold,
            halfLifeDays: configuration.visitRecencyHalfLifeDays)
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
            // All dates, regardless of dwell qualification: even a pass-by means the user is
            // right there, which is reason enough not to suggest checking in again right away.
            let allDates = own.map(\.date)
            // Qualifying dates only: a pass-by says nothing about *when* the user likes this
            // venue, for the same reason it says nothing about *whether* they do (see `qualifies`).
            let qualifyingDates = own.filter { Self.qualifies($0, goldenDwellThreshold: configuration.goldenDwellThreshold) }.map(\.date)
            if let last = allDates.last,
               now.timeIntervalSince(last) <= configuration.repeatWindow,
               configuration.repeatPolicy == .exclude {
                continue
            }

            var signals: [Signal] = []
            if let distance {
                signals.append(Signal(reason: .nearby, weight: weights.distance,
                                      value: Normalization.exponentialDecay(distance, scale: configuration.distanceScaleMeters), count: nil,
                                      distanceMeters: distance))
            }
            if let onMap = candidate.isOnUserMap {
                signals.append(Signal(reason: .onYourMap, weight: weights.onUserMap, value: onMap ? 1 : 0, count: nil))
            }
            if hasHistory {
                let frequency = Self.visitFrequency(
                    own, now: now, goldenDwellThreshold: configuration.goldenDwellThreshold,
                    halfLifeDays: configuration.visitRecencyHalfLifeDays)
                signals.append(Signal(
                    reason: .visitedOften, weight: weights.visitFrequency,
                    value: Normalization.logSaturation(frequency.effective, saturation: configuration.visitSaturation),
                    count: frequency.qualifyingCount == 0 ? nil : frequency.qualifyingCount))
            }
            if let affinity = TimeAffinity.value(
                visits: qualifyingDates, now: nowLocal, timeZone: context.timeZone,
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

            if let category = candidate.categoryID, categoryProfile.total > 0 {
                let share = (categoryProfile.byCategory[category] ?? 0) / categoryProfile.total
                let evidence = min(1, categoryProfile.total / configuration.categoryEvidenceVisits)
                signals.append(Signal(reason: .favoriteCategory, weight: weights.categoryAffinity,
                                      value: Normalization.clamp01(share * evidence), count: nil))
            }
            guard var score = Scoring.score(of: signals, totalWeight: totalWeight) else { continue }
            let reasons = Scoring.reasons(of: signals, threshold: configuration.reasonThreshold, maxReasons: configuration.maxReasons)
            guard !reasons.isEmpty else { continue }

            if let last = allDates.last, now.timeIntervalSince(last) <= configuration.repeatWindow {
                score *= configuration.repeatPenalty
            }
            scored.append(Suggestion(id: candidate.id, score: Normalization.clamp01(score), reasons: reasons))
        }

        let diversify = configuration.diversityPenalty > 0
        let ranked = Ranking.finalize(scored, limit: diversify ? scored.count : limit)
        guard diversify, limit > 0 else {
            return SuggestionResult(suggestions: ranked.suggestions, skippedInvalidCount: skipped + ranked.duplicates)
        }
        var categories: [SuggestionID: SuggestionID] = [:]
        for candidate in candidates { if let category = candidate.categoryID, categories[candidate.id] == nil { categories[candidate.id] = category } }
        let diversified = Ranking.diversify(ranked.suggestions, category: { categories[$0] },
                                            penalty: configuration.diversityPenalty, limit: limit)
        return SuggestionResult(suggestions: diversified, skippedInvalidCount: skipped + ranked.duplicates)
    }

    /// Recency-decayed share of qualifying own visits per category. Records without a category
    /// are ignored, so hosts that never set `categoryID` get an empty profile.
    private static func categoryProfile(
        _ history: [VisitRecord], now: Date, goldenDwellThreshold: TimeInterval, halfLifeDays: Double
    ) -> (byCategory: [SuggestionID: Double], total: Double) {
        var byCategory: [SuggestionID: Double] = [:]
        var total = 0.0
        for record in history {
            guard let category = record.categoryID, !category.rawValue.isEmpty,
                  record.date.timeIntervalSince1970.isFinite,
                  qualifies(record, goldenDwellThreshold: goldenDwellThreshold) else { continue }
            let weight = Normalization.halfLifeDecay(now.timeIntervalSince(record.date) / 86_400, halfLife: halfLifeDays)
            byCategory[category, default: 0] += weight
            total += weight
        }
        return (byCategory, total)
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
    private static func index(_ history: [VisitRecord]) -> [SuggestionID: [VisitRecord]] {
        var grouped: [SuggestionID: [VisitRecord]] = [:]
        for record in history where !record.venueID.rawValue.isEmpty && record.date.timeIntervalSince1970.isFinite {
            grouped[record.venueID, default: []].append(record)
        }
        for key in grouped.keys { grouped[key]?.sort { $0.date < $1.date } }
        return grouped
    }

    /// A pass-by that never dwelled past the golden threshold does not count as interest in
    /// the venue — see `VisitRecord.dwellDuration`. A record with no dwell data always qualifies.
    private static func qualifies(_ record: VisitRecord, goldenDwellThreshold: TimeInterval) -> Bool {
        guard let dwell = record.dwellDuration else { return true }
        return dwell.isFinite && dwell >= goldenDwellThreshold
    }

    /// Recency-decayed count of qualifying visits (Koren/half-life style; see
    /// `SuggestionConfiguration.visitRecencyHalfLifeDays`), and how many of them there were —
    /// the latter only for the human-readable reason count, never the score itself.
    private static func visitFrequency(
        _ records: [VisitRecord], now: Date, goldenDwellThreshold: TimeInterval, halfLifeDays: Double
    ) -> (effective: Double, qualifyingCount: Int) {
        var effective = 0.0
        var qualifyingCount = 0
        for record in records where qualifies(record, goldenDwellThreshold: goldenDwellThreshold) {
            qualifyingCount += 1
            let days = now.timeIntervalSince(record.date) / 86_400
            effective += Normalization.halfLifeDecay(days, halfLife: halfLifeDays)
        }
        return (effective, qualifyingCount)
    }
}
