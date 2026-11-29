import Foundation

public enum VenueArrivalPolicy {
    public enum Event: Sendable {
        case regionEntry
        case location(distanceMeters: Double, horizontalAccuracyMeters: Double)
    }

    public enum Action: Equatable, Sendable {
        case suggestCheckIn
        case discoverVenue
    }

    public static let regionRadiusMeters: Double = 200
    public static let foregroundDistanceMeters: Double = 250
    public static let maximumHorizontalAccuracyMeters: Double = 150
    public static let notificationCooldown: TimeInterval = 8 * 60 * 60

    public static func accepts(_ event: Event) -> Bool {
        switch event {
        case .regionEntry:
            return true
        case let .location(distance, accuracy):
            return (0...foregroundDistanceMeters).contains(distance)
                && (0...maximumHorizontalAccuracyMeters).contains(accuracy)
        }
    }

    public static func isOutsideCooldown(lastNotificationAt: Date?, now: Date) -> Bool {
        guard let lastNotificationAt else { return true }
        return now.timeIntervalSince(lastNotificationAt) >= notificationCooldown
    }

    public static func action(for event: Event, isOnUserMap: Bool,
                              lastNotificationAt: Date?, now: Date) -> Action? {
        guard accepts(event), isOutsideCooldown(lastNotificationAt: lastNotificationAt, now: now) else { return nil }
        return isOnUserMap ? .suggestCheckIn : .discoverVenue
    }
}
