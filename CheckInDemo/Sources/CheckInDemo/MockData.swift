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
    }

    static let venues: [DisplayVenue] = [
        .init(id: "cafe-mint", name: "Cà Phê Mint"),
        .init(id: "noodle-house", name: "Phở Hẻm 32"),
        .init(id: "riverside-bar", name: "Riverside Bar"),
        .init(id: "coworking-loft", name: "Loft Coworking"),
        .init(id: "night-market", name: "Chợ Đêm Bến Thành"),
        .init(id: "quiet-park", name: "Công Viên Tao Đàn"),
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

    static func venueName(for id: SuggestionID) -> String {
        venues.first { $0.id == id }?.name ?? id.rawValue
    }

    static func personName(for id: SuggestionID) -> String {
        people.first { $0.id == id }?.name ?? id.rawValue
    }

    static func reasonLabel(_ reason: SuggestionReason, count: Int?) -> String {
        switch reason {
        case .nearby: return "Nearby"
        case .onYourMap: return "On your map"
        case .visitedOften: return "You visit often"
        case .usualTimeOfDay: return "Usual time of day"
        case .friendsVisited: return "\(count ?? 0) friends went"
        case .popular: return "Popular"
        case .mutualFriends: return "\(count ?? 0) mutual friends"
        case .sharedPlans: return "\(count ?? 0) shared plans"
        }
    }
}
