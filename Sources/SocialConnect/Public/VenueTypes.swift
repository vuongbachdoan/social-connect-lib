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

    public init(
        id: SuggestionID,
        coordinate: Coordinate,
        isOnUserMap: Bool? = nil,
        friendVisitCount: Int? = nil,
        communityCheckinCount: Int? = nil
    ) {
        self.id = id
        self.coordinate = coordinate
        self.isOnUserMap = isOnUserMap
        self.friendVisitCount = friendVisitCount
        self.communityCheckinCount = communityCheckinCount
    }
}

/// One of the current user's own past check-ins. Never pass other people's visits.
public struct VisitRecord: Sendable, Hashable {
    public let venueID: SuggestionID
    public let date: Date

    public init(venueID: SuggestionID, date: Date) {
        self.venueID = venueID
        self.date = date
    }
}
