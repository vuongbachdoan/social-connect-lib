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

    /// Tunable limits. `Configuration.default` equals the static constants above.
    public struct Configuration: Sendable, Equatable {
        public var regionRadiusMeters: Double
        public var foregroundDistanceMeters: Double
        public var maximumHorizontalAccuracyMeters: Double
        public var notificationCooldown: TimeInterval
        public init(
            regionRadiusMeters: Double = VenueArrivalPolicy.regionRadiusMeters,
            foregroundDistanceMeters: Double = VenueArrivalPolicy.foregroundDistanceMeters,
            maximumHorizontalAccuracyMeters: Double = VenueArrivalPolicy.maximumHorizontalAccuracyMeters,
            notificationCooldown: TimeInterval = VenueArrivalPolicy.notificationCooldown
        ) {
            self.regionRadiusMeters = regionRadiusMeters
            self.foregroundDistanceMeters = foregroundDistanceMeters
            self.maximumHorizontalAccuracyMeters = maximumHorizontalAccuracyMeters
            self.notificationCooldown = notificationCooldown
        }
        public static let `default` = Configuration()
        /// A copy whose cooldown is multiplied by `factor`, for hosts that back off after the user
        /// dismisses or ignores a venue. Non-finite or factors below 1 leave the cooldown unchanged.
        public func scalingCooldown(by factor: Double) -> Configuration {
            guard factor.isFinite, factor > 1 else { return self }
            var copy = self
            copy.notificationCooldown = notificationCooldown * factor
            return copy
        }
    }
    public static func accepts(_ event: Event) -> Bool {
        accepts(event, configuration: .default)
    }
    public static func accepts(_ event: Event, configuration: Configuration) -> Bool {
        switch event {
        case .regionEntry:
            return true
        case let .location(distance, accuracy):
            return (0...configuration.foregroundDistanceMeters).contains(distance)
                && (0...configuration.maximumHorizontalAccuracyMeters).contains(accuracy)
        }
    }
    public static func isOutsideCooldown(lastNotificationAt: Date?, now: Date) -> Bool {
        isOutsideCooldown(lastNotificationAt: lastNotificationAt, now: now, configuration: .default)
    }
    public static func isOutsideCooldown(lastNotificationAt: Date?, now: Date, configuration: Configuration) -> Bool {
        guard let lastNotificationAt else { return true }
        return now.timeIntervalSince(lastNotificationAt) >= configuration.notificationCooldown
    }
    public static func action(for event: Event, isOnUserMap: Bool,
                              lastNotificationAt: Date?, now: Date) -> Action? {
        action(for: event, isOnUserMap: isOnUserMap, lastNotificationAt: lastNotificationAt, now: now, configuration: .default)
    }
    public static func action(for event: Event, isOnUserMap: Bool, lastNotificationAt: Date?, now: Date,
                              configuration: Configuration) -> Action? {
        guard accepts(event, configuration: configuration),
              isOutsideCooldown(lastNotificationAt: lastNotificationAt, now: now, configuration: configuration)
        else { return nil }
        return isOnUserMap ? .suggestCheckIn : .discoverVenue
    }
}
