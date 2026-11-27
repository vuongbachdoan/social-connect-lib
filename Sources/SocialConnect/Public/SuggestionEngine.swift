import Foundation

/// Ranks venues to check in at and people to befriend.
///
/// The engine is a pure function of its inputs, its configuration and `clock.now`. It performs no
/// I/O, keeps no state between calls, and is safe to call from any thread.
///
/// Privacy contract for callers: pass only data the current user is already authorised to see.
/// The library cannot verify this. Never derive signals from other people's private check-ins.
public struct SuggestionEngine: Sendable {
    public let configuration: SuggestionConfiguration
    private let clock: any SuggestionClock

    /// Creates an engine with the default configuration.
    public init(clock: any SuggestionClock = SystemClock()) {
        self.configuration = .default
        self.clock = clock
    }

    /// Creates an engine with a custom configuration.
    /// - Throws: `SuggestionConfigurationError` when the configuration is unusable.
    public init(configuration: SuggestionConfiguration, clock: any SuggestionClock = SystemClock()) throws {
        try configuration.validate()
        self.configuration = configuration
        self.clock = clock
    }

    /// Ranks venues for a check-in at `context`.
    ///
    /// - Parameters:
    ///   - history: The current user's own past check-ins. Pass an empty array for a new user.
    ///   - excluding: Venues that must not be suggested, for example ones the user dismissed.
    ///   - limit: Maximum number of suggestions. A value of zero or less returns none.
    public func suggestVenues(
        context: VenueContext,
        candidates: [VenueCandidate],
        history: [VisitRecord] = [],
        excluding: Set<SuggestionID> = [],
        limit: Int = 5
    ) -> SuggestionResult {
        guard configuration.isVenueSuggestionEnabled else { return .empty }
        return VenueScorer(configuration: configuration).suggest(
            context: context, candidates: candidates, history: history,
            excluding: excluding, now: clock.now, limit: limit)
    }

    /// Ranks people the user may want to connect with.
    ///
    /// Anyone in `excluding` is never returned, even when present in `candidates`.
    public func suggestPeople(
        candidates: [PersonCandidate],
        excluding: PersonExclusions = PersonExclusions(),
        limit: Int = 10
    ) -> SuggestionResult {
        guard configuration.isPeopleSuggestionEnabled else { return .empty }
        return PersonScorer(configuration: configuration).suggest(
            candidates: candidates, excluding: excluding, now: clock.now, limit: limit)
    }
}
