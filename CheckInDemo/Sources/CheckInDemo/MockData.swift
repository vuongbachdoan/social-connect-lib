import Foundation
import SocialConnect

/// Synthetic data standing in for what a real host app would already have on hand:
/// places on the user's own map, their past check-ins, and candidate friends.
/// None of this is real — every id, name and count below is made up for the demo.
enum MockData {
    static let userCoordinate = Coordinate(latitude: 10.7769, longitude: 106.7009)

    struct DisplayVenue {
        let id: SuggestionID
        let name: String
        let neighborhood: String
        let category: String
        let symbol: String
    }

    static let venues: [DisplayVenue] = [
        .init(id: "cafe-mint", name: "Cà Phê Mint", neighborhood: "Quận 1", category: "Cà phê", symbol: "cup.and.saucer.fill"),
        .init(id: "noodle-house", name: "Phở Hẻm 32", neighborhood: "Quận 1", category: "Ăn uống", symbol: "fork.knife"),
        .init(id: "riverside-bar", name: "Riverside Bar", neighborhood: "Quận 4", category: "Đồ uống", symbol: "wineglass.fill"),
        .init(id: "coworking-loft", name: "Loft Coworking", neighborhood: "Quận 1", category: "Làm việc", symbol: "laptopcomputer"),
        .init(id: "night-market", name: "Chợ Đêm Bến Thành", neighborhood: "Quận 1", category: "Khám phá", symbol: "bag.fill"),
        .init(id: "quiet-park", name: "Công Viên Tao Đàn", neighborhood: "Quận 1", category: "Ngoài trời", symbol: "leaf.fill"),
    ]

    static let venueCandidates: [VenueCandidate] = [
        VenueCandidate(id: "cafe-mint", coordinate: Coordinate(latitude: 10.7772, longitude: 106.7012),
                       isOnUserMap: true, friendVisitCount: 4, communityCheckinCount: 128),
        VenueCandidate(id: "noodle-house", coordinate: Coordinate(latitude: 10.7781, longitude: 106.6995),
                       isOnUserMap: true, friendVisitCount: 1, communityCheckinCount: 64),
        VenueCandidate(id: "riverside-bar", coordinate: Coordinate(latitude: 10.7820, longitude: 106.7050),
                       isOnUserMap: false, friendVisitCount: 2, communityCheckinCount: 301),
        VenueCandidate(id: "coworking-loft", coordinate: Coordinate(latitude: 10.7755, longitude: 106.6988),
                       isOnUserMap: true, friendVisitCount: 0, communityCheckinCount: 12),
        VenueCandidate(id: "night-market", coordinate: Coordinate(latitude: 10.7725, longitude: 106.6980),
                       isOnUserMap: false, friendVisitCount: 6, communityCheckinCount: 420),
        VenueCandidate(id: "quiet-park", coordinate: Coordinate(latitude: 10.7900, longitude: 106.6920),
                       isOnUserMap: true, friendVisitCount: 0, communityCheckinCount: 30),
    ]

    /// The current user's own check-in history. A real host app would pull this from its own
    /// storage; the demo invents a few visits at a consistent time of day so `usualTimeOfDay`
    /// has something to work with.
    static func visitHistory(now: Date) -> [VisitRecord] {
        let day: TimeInterval = 86_400
        return [
            VisitRecord(venueID: "cafe-mint", date: now.addingTimeInterval(-1 * day)),
            VisitRecord(venueID: "cafe-mint", date: now.addingTimeInterval(-8 * day)),
            VisitRecord(venueID: "cafe-mint", date: now.addingTimeInterval(-15 * day)),
            VisitRecord(venueID: "noodle-house", date: now.addingTimeInterval(-2 * day)),
        ]
    }

    struct DisplayPerson {
        let id: SuggestionID
        let name: String
    }

    static let people: [DisplayPerson] = [
        .init(id: "person-an", name: "An"),
        .init(id: "person-binh", name: "Bình"),
        .init(id: "person-chi", name: "Chi"),
        .init(id: "person-duc", name: "Đức"),
    ]

    static func personCandidates(now: Date) -> [PersonCandidate] {
        [
            PersonCandidate(id: "person-an", mutualFriendCount: 5, sharedPlanCount: 2,
                             lastSharedPlanAt: now.addingTimeInterval(-4 * 86_400)),
            PersonCandidate(id: "person-binh", mutualFriendCount: 1),
            PersonCandidate(id: "person-chi", mutualFriendCount: 0, sharedPlanCount: 1,
                             lastSharedPlanAt: now.addingTimeInterval(-40 * 86_400)),
            PersonCandidate(id: "person-duc", mutualFriendCount: 3),
        ]
    }

    static let exclusions = PersonExclusions(selfID: "me", friendIDs: [], pendingIDs: [],
                                              blockedIDs: [], dismissedIDs: [])

    static func venue(for id: SuggestionID) -> DisplayVenue? {
        venues.first { $0.id == id }
    }

    static func venueName(for id: SuggestionID) -> String {
        venue(for: id)?.name ?? id.rawValue
    }

    static func personName(for id: SuggestionID) -> String {
        people.first { $0.id == id }?.name ?? id.rawValue
    }

    private static func reasonLabel(_ reason: SuggestionReason, count: Int?) -> String {
        switch reason {
        case .nearby: return "Near you"
        case .onYourMap: return "On your map"
        case .visitedOften: return count.map { "You've been \($0) times" } ?? "You visit often"
        case .usualTimeOfDay: return "Your usual time of day"
        case .friendsVisited: return count.map { "\($0) friends went" } ?? "Friends went"
        case .popular: return "Popular right now"
        case .mutualFriends: return count.map { "\($0) mutual friends" } ?? "Mutual friends"
        case .sharedPlans: return count.map { "\($0) shared plans" } ?? "Shared plans"
        }
    }

    /// Same shape as the host app's own `SuggestionReasonText.summary(_:)`: the top 2 reasons,
    /// joined into one natural-reading line — not a badge per reason.
    static func summary(_ reasons: [ReasonDetail]) -> String {
        reasons.prefix(2).map { reasonLabel($0.reason, count: $0.count) }.joined(separator: " · ")
    }
}
