import Foundation

/// A stable, machine-readable explanation for a suggestion.
///
/// Raw values are part of the public contract: they will not change within a major version.
/// Hosts are responsible for translating them into user-facing text.
public enum SuggestionReason: String, Sendable, CaseIterable, Hashable {
    // Venues
    case nearby
    case onYourMap
    case visitedOften
    case usualTimeOfDay
    case friendsVisited
    case popular
    /// The venue's category matches categories the user visits most. Needs `categoryID` data.
    case favoriteCategory
    // People
    case mutualFriends
    case sharedPlans
    /// Both people have been to the same venues. Needs `sharedVenueCount` data.
    case sharedVenues
}

/// A reason plus the aggregate number it is based on, when there is one
/// (for example `mutualFriends` with `count == 3`).
public struct ReasonDetail: Sendable, Hashable {
    public let reason: SuggestionReason
    public let count: Int?
    /// Distance in meters from the user, set only for `nearby`. Lets the host say "120 m away".
    public let distanceMeters: Double?
    public init(reason: SuggestionReason, count: Int? = nil, distanceMeters: Double? = nil) {
        self.reason = reason
        self.count = count
        self.distanceMeters = distanceMeters
    }
}

/// One ranked suggestion.
public struct Suggestion: Sendable, Hashable {
    public let id: SuggestionID
    /// Normalised score in `0...1`. Higher is better.
    public let score: Double
    /// Between 1 and 3 reasons, ordered by contribution to the score, largest first.
    public let reasons: [ReasonDetail]

    public init(id: SuggestionID, score: Double, reasons: [ReasonDetail]) {
        self.id = id
        self.score = score
        self.reasons = reasons
    }
}

/// The output of a suggestion call.
public struct SuggestionResult: Sendable, Hashable {
    /// Ranked by `score` descending; ties are broken by `id` ascending.
    public let suggestions: [Suggestion]
    /// Candidates that were discarded because their data was malformed or duplicated
    /// (invalid coordinate, empty id, negative count, non-finite date, repeated id).
    /// Candidates removed by exclusion lists or the radius filter are not counted.
    public let skippedInvalidCount: Int

    public init(suggestions: [Suggestion], skippedInvalidCount: Int) {
        self.suggestions = suggestions
        self.skippedInvalidCount = skippedInvalidCount
    }

    public static let empty = SuggestionResult(suggestions: [], skippedInvalidCount: 0)
}
