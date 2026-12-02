import Foundation

/// Where and when the suggestion is requested.
public struct VenueContext: Sendable, Hashable {
    /// The user's current position, or `nil` when it is unknown (for example location access was not granted).
    /// Without it the distance signal is left out and no radius filter is applied.
    public let coordinate: Coordinate?
    /// Used to decide the hour of day and weekday/weekend of "now" and of past visits.
    public let timeZone: TimeZone
    /// Overrides `SuggestionConfiguration.maxRadiusMeters` for this call. Ignored if not finite and positive.
    public let maxRadiusMeters: Double?

    public init(coordinate: Coordinate?, timeZone: TimeZone = .current, maxRadiusMeters: Double? = nil) {
        self.coordinate = coordinate
        self.timeZone = timeZone
        self.maxRadiusMeters = maxRadiusMeters
    }
}

/// A venue the host wants ranked.
///
/// Every optional signal may be `nil` when the host does not know it. A `nil` signal is left out of
/// scoring rather than treated as zero.
///
/// Privacy contract: only pass values the current user is already allowed to see. In particular,
/// counts must never be derived from other people's private ("only me") check-ins.
public struct VenueCandidate: Sendable, Hashable {
    public let id: SuggestionID
    public let coordinate: Coordinate
    /// Whether the venue is already on the user's own map.
    public let isOnUserMap: Bool?
    /// Number of the user's friends who checked in here, from data the user may already read.
    public let friendVisitCount: Int?
    /// App-wide aggregate of check-ins. A bare number: no identities.
    public let communityCheckinCount: Int?
    /// Host-defined category of the venue (for example "cafe"). Used by the `favoriteCategory`
    /// signal and by `SuggestionConfiguration.diversityPenalty`. The library never interprets it.
    public let categoryID: SuggestionID?
    public init(
        id: SuggestionID,
        coordinate: Coordinate,
        isOnUserMap: Bool? = nil,
        friendVisitCount: Int? = nil,
        communityCheckinCount: Int? = nil,
        categoryID: SuggestionID? = nil
    ) {
        self.categoryID = categoryID
        self.id = id
        self.coordinate = coordinate
        self.isOnUserMap = isOnUserMap
        self.friendVisitCount = friendVisitCount
        self.communityCheckinCount = communityCheckinCount
    }
}

/// One of the current user's own past check-ins, or a passively-detected presence at a venue.
/// Never pass other people's visits.
public struct VisitRecord: Sendable, Hashable {
    public let venueID: SuggestionID
    public let date: Date
    /// How long the user's presence was detected at the venue, if known.
    ///
    /// `nil` means dwell time was not tracked for this record — for example an explicit
    /// check-in, which is inherently deliberate and always counts. When present, it is
    /// compared against `SuggestionConfiguration.goldenDwellThreshold`: passively-detected
    /// presence shorter than that (a pass-by that never really stopped — walking or driving
    /// past without stopping) does not count as interest in the venue, after the stay-point
    /// detection literature (Li et al., 2008, "Mining User Similarity Based on Location
    /// History"), which classifies a location as actually visited only once dwell time
    /// clears a threshold, rather than from mere proximity.
    public let dwellDuration: TimeInterval?
    /// Category of the venue at the time of the visit, in the same vocabulary as
    /// `VenueCandidate.categoryID`. Optional: records without it do not feed the category signal.
    public let categoryID: SuggestionID?
    public init(venueID: SuggestionID, date: Date, dwellDuration: TimeInterval? = nil, categoryID: SuggestionID? = nil) {
        self.venueID = venueID
        self.date = date
        self.dwellDuration = dwellDuration
        self.categoryID = categoryID
    }
}
