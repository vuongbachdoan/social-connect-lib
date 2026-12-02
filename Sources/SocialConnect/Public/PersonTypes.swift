import Foundation

/// A person the host wants ranked as a possible new friend.
///
/// The type deliberately has no field for contacts, phone numbers, the identities of mutual
/// friends, or another person's venues. Signals are aggregate counts only.
public struct PersonCandidate: Sendable, Hashable {
    public let id: SuggestionID
    public let mutualFriendCount: Int?
    /// Number of plans (invitations) both people took part in.
    public let sharedPlanCount: Int?
    /// The most recent of those shared plans.
    public let lastSharedPlanAt: Date?
    /// Number of venues both people have been to. An aggregate count only, never the venues.
    public let sharedVenueCount: Int?
    public init(
        id: SuggestionID,
        mutualFriendCount: Int? = nil,
        sharedPlanCount: Int? = nil,
        lastSharedPlanAt: Date? = nil,
        sharedVenueCount: Int? = nil
    ) {
        self.sharedVenueCount = sharedVenueCount
        self.id = id
        self.mutualFriendCount = mutualFriendCount
        self.sharedPlanCount = sharedPlanCount
        self.lastSharedPlanAt = lastSharedPlanAt
    }
}

/// People who must never be suggested, even if the host passes them as candidates.
public struct PersonExclusions: Sendable, Hashable {
    public var selfID: SuggestionID?
    public var friendIDs: Set<SuggestionID>
    public var pendingIDs: Set<SuggestionID>
    public var blockedIDs: Set<SuggestionID>
    /// People the user chose to dismiss. The library keeps no state, so the host must persist these.
    public var dismissedIDs: Set<SuggestionID>

    public init(
        selfID: SuggestionID? = nil,
        friendIDs: Set<SuggestionID> = [],
        pendingIDs: Set<SuggestionID> = [],
        blockedIDs: Set<SuggestionID> = [],
        dismissedIDs: Set<SuggestionID> = []
    ) {
        self.selfID = selfID
        self.friendIDs = friendIDs
        self.pendingIDs = pendingIDs
        self.blockedIDs = blockedIDs
        self.dismissedIDs = dismissedIDs
    }

    func contains(_ id: SuggestionID) -> Bool {
        id == selfID || friendIDs.contains(id) || pendingIDs.contains(id)
            || blockedIDs.contains(id) || dismissedIDs.contains(id)
    }
}
