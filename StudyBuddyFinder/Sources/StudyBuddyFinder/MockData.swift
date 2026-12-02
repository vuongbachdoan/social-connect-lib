import Foundation
import SocialConnect

/// This app has nothing to do with check-ins — it's a campus study-spot and study-buddy finder.
/// It reuses `SocialConnect` unmodified by reframing the same two generic ranking problems
/// (rank places, rank people) onto a different domain:
///   - a "venue" becomes a study spot (library branch, café, co-working room)
///   - a "visit" becomes a past study session there
///   - a "person" becomes a classmate, and "mutual friends" becomes "mutual classes"
/// None of this data is real.
enum MockData {
    static let campusCoordinate = Coordinate(latitude: 21.0045, longitude: 105.8440)

    struct DisplaySpot {
        let id: SuggestionID
        let name: String
    }

    static let spots: [DisplaySpot] = [
        .init(id: "central-library", name: "Central Library, 4th floor"),
        .init(id: "quiet-cafe", name: "The Quiet Cup"),
        .init(id: "group-room-3b", name: "Group Study Room 3B"),
        .init(id: "engineering-hall", name: "Engineering Hall Lounge"),
        .init(id: "rooftop-garden", name: "Rooftop Garden Desks"),
    ]

    static let spotCandidates: [VenueCandidate] = [
        VenueCandidate(id: "central-library", coordinate: Coordinate(latitude: 21.0049, longitude: 105.8443),
                       isOnUserMap: true, friendVisitCount: 7, communityCheckinCount: 540),
        VenueCandidate(id: "quiet-cafe", coordinate: Coordinate(latitude: 21.0036, longitude: 105.8430),
                       isOnUserMap: true, friendVisitCount: 2, communityCheckinCount: 90),
        VenueCandidate(id: "group-room-3b", coordinate: Coordinate(latitude: 21.0051, longitude: 105.8448),
                       isOnUserMap: true, friendVisitCount: 3, communityCheckinCount: 48),
        VenueCandidate(id: "engineering-hall", coordinate: Coordinate(latitude: 21.0070, longitude: 105.8475),
                       isOnUserMap: false, friendVisitCount: 1, communityCheckinCount: 210),
        VenueCandidate(id: "rooftop-garden", coordinate: Coordinate(latitude: 21.0040, longitude: 105.8460),
                       isOnUserMap: false, friendVisitCount: 0, communityCheckinCount: 15),
    ]

    /// The student's own past study sessions. A `dwellDuration` under the library's default
    /// 5-minute "golden dwell" threshold would be a pass-by rather than a real session — these
    /// are all long sessions, so every one of them qualifies.
    static func studyHistory(now: Date) -> [VisitRecord] {
        let day: TimeInterval = 86_400
        return [
            VisitRecord(venueID: "central-library", date: now.addingTimeInterval(-1 * day), dwellDuration: 3 * 3_600),
            VisitRecord(venueID: "central-library", date: now.addingTimeInterval(-3 * day), dwellDuration: 2 * 3_600),
            VisitRecord(venueID: "quiet-cafe", date: now.addingTimeInterval(-6 * day), dwellDuration: 1_800),
        ]
    }

    struct DisplayClassmate {
        let id: SuggestionID
        let name: String
    }

    static let classmates: [DisplayClassmate] = [
        .init(id: "mate-linh", name: "Linh"),
        .init(id: "mate-hoang", name: "Hoàng"),
        .init(id: "mate-mai", name: "Mai"),
        .init(id: "mate-phuc", name: "Phúc"),
    ]

    /// `mutualFriendCount` here means "mutual classes this term"; `sharedPlanCount` means
    /// "study sessions attended together"; `lastSharedPlanAt` is the last one.
    static func classmateCandidates(now: Date) -> [PersonCandidate] {
        [
            PersonCandidate(id: "mate-linh", mutualFriendCount: 4, sharedPlanCount: 3,
                             lastSharedPlanAt: now.addingTimeInterval(-2 * 86_400)),
            PersonCandidate(id: "mate-hoang", mutualFriendCount: 2),
            PersonCandidate(id: "mate-mai", mutualFriendCount: 0, sharedPlanCount: 1,
                             lastSharedPlanAt: now.addingTimeInterval(-70 * 86_400)),
            PersonCandidate(id: "mate-phuc", mutualFriendCount: 1, sharedPlanCount: 2,
                             lastSharedPlanAt: now.addingTimeInterval(-10 * 86_400)),
        ]
    }

    static let exclusions = PersonExclusions(selfID: "me", friendIDs: [], pendingIDs: [],
                                              blockedIDs: [], dismissedIDs: [])

    static func spotName(for id: SuggestionID) -> String {
        spots.first { $0.id == id }?.name ?? id.rawValue
    }

    static func classmateName(for id: SuggestionID) -> String {
        classmates.first { $0.id == id }?.name ?? id.rawValue
    }

    static func reasonLabel(_ reason: SuggestionReason, count: Int?) -> String {
        switch reason {
        case .nearby: return "Close to campus"
        case .onYourMap: return "A spot you've saved"
        case .visitedOften: return "You study here often"
        case .usualTimeOfDay: return "Your usual study time"
        case .friendsVisited: return "\(count ?? 0) classmates study here"
        case .popular: return "Popular on campus"
        case .favoriteCategory: return "Your kind of spot"
        case .mutualFriends: return "\(count ?? 0) mutual classes"
        case .sharedPlans: return "\(count ?? 0) sessions together"
        case .sharedVenues: return "\(count ?? 0) study spots in common"
        }
    }
}
