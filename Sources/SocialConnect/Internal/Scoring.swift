import Foundation

/// One normalised signal that contributes to a score.
struct Signal {
    let reason: SuggestionReason
    let weight: Double
    /// Normalised value in `0...1`.
    let value: Double
    let count: Int?
    var distanceMeters: Double? = nil
}

enum Scoring {
    /// Weighted mean of the present signals, shrunk by how much of the total weight is present.
    ///
    ///     base       = Σ(w·s) / Σ(w present)
    ///     confidence = 0.5 + 0.5 · Σ(w present) / Σ(w all)
    ///     score      = base · confidence
    ///
    /// Returns `nil` when no present signal carries any weight, meaning there is no basis for a score.
    static func score(of signals: [Signal], totalWeight: Double) -> Double? {
        var present = 0.0
        var weighted = 0.0
        for signal in signals where signal.weight > 0 {
            present += signal.weight
            weighted += signal.weight * signal.value
        }
        guard present > 0, totalWeight > 0 else { return nil }
        let base = weighted / present
        let confidence = 0.5 + 0.5 * min(1, present / totalWeight)
        return Normalization.clamp01(base * confidence)
    }

    /// Picks up to `maxReasons` reasons, largest contribution first, ties by raw value.
    ///
    /// Signals sharing a reason are merged. A reason qualifies when its best signal value reaches
    /// `threshold`. When nothing qualifies, the largest non-zero contribution is used so that every
    /// suggestion carries at least one reason. Returns an empty array when every signal is zero.
    static func reasons(of signals: [Signal], threshold: Double, maxReasons: Int) -> [ReasonDetail] {
        let active = signals.filter { $0.weight > 0 }
        let present = active.reduce(0.0) { $0 + $1.weight }
        guard present > 0 else { return [] }

        struct Group { var contribution = 0.0; var value = 0.0; var count: Int?; var distanceMeters: Double? }
        var groups: [SuggestionReason: Group] = [:]
        for signal in active {
            var group = groups[signal.reason] ?? Group()
            group.contribution += signal.weight * signal.value / present
            group.value = max(group.value, signal.value)
            if group.count == nil { group.count = signal.count }
            if group.distanceMeters == nil { group.distanceMeters = signal.distanceMeters }
            groups[signal.reason] = group
        }

        func ordered(_ items: [(SuggestionReason, Group)]) -> [(SuggestionReason, Group)] {
            items.sorted { l, r in
                if l.1.contribution != r.1.contribution { return l.1.contribution > r.1.contribution }
                return l.0.rawValue < r.0.rawValue
            }
        }

        let all = groups.map { ($0.key, $0.value) }.filter { $0.1.contribution > 0 }
        var chosen = ordered(all.filter { $0.1.value >= threshold })
        if chosen.isEmpty, let best = ordered(all).first { chosen = [best] }
        return chosen.prefix(maxReasons).map { ReasonDetail(reason: $0.0, count: $0.1.count, distanceMeters: $0.1.distanceMeters) }
    }
}

enum Ranking {
    /// Sorts by score descending then id ascending, removes repeated ids (keeping the best),
    /// and cuts to `limit`. Returns how many repeated ids were removed.
    static func finalize(_ suggestions: [Suggestion], limit: Int) -> (suggestions: [Suggestion], duplicates: Int) {
        guard limit > 0 else { return ([], 0) }
        let sorted = suggestions.sorted { l, r in
            if l.score != r.score { return l.score > r.score }
            return l.id < r.id
        }
        var seen = Set<SuggestionID>()
        var unique: [Suggestion] = []
        unique.reserveCapacity(min(sorted.count, limit))
        var duplicates = 0
        for suggestion in sorted {
            if seen.insert(suggestion.id).inserted {
                if unique.count < limit { unique.append(suggestion) }
            } else {
                duplicates += 1
            }
        }
        return (unique, duplicates)
    }
    /// Greedy re-ranking: each pick lowers the score of later suggestions in the same category by
    /// `penalty` per earlier pick. `sorted` must already be ranked and free of repeated ids.
    /// Returned scores are the adjusted ones, so the result stays sorted by score descending.
    static func diversify(
        _ sorted: [Suggestion], category: (SuggestionID) -> SuggestionID?, penalty: Double, limit: Int
    ) -> [Suggestion] {
        var remaining = sorted
        var picked: [Suggestion] = []
        var counts: [SuggestionID: Int] = [:]
        while picked.count < limit, !remaining.isEmpty {
            var bestIndex = 0
            var bestScore = -1.0
            for (index, suggestion) in remaining.enumerated() {
                let earlier = category(suggestion.id).map { counts[$0] ?? 0 } ?? 0
                let adjusted = suggestion.score * pow(1 - penalty, Double(earlier))
                if adjusted > bestScore { bestScore = adjusted; bestIndex = index }
            }
            let chosen = remaining.remove(at: bestIndex)
            picked.append(Suggestion(id: chosen.id, score: bestScore, reasons: chosen.reasons))
            if let key = category(chosen.id) { counts[key, default: 0] += 1 }
        }
        return picked
    }
}
