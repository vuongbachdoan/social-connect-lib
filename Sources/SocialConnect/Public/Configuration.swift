import Foundation

/// Why a `SuggestionConfiguration` was rejected.
public enum SuggestionConfigurationError: Error, Equatable, Sendable {
    /// A weight is negative, NaN or infinite.
    case invalidWeight(String)
    /// All weights of one suggestion kind add up to zero, so nothing could be scored.
    case zeroTotalWeight(String)
    /// A tuning parameter is outside its allowed range.
    case invalidParameter(String)
}

/// Tunable weights, thresholds and switches. `SuggestionConfiguration.default` is a sensible starting point.
public struct SuggestionConfiguration: Sendable, Equatable {

    /// Relative importance of each venue signal. Only the ratios matter.
    public struct VenueWeights: Sendable, Equatable {
        public var distance: Double = 0.30
        public var onUserMap: Double = 0.15
        public var visitFrequency: Double = 0.15
        public var timeAffinity: Double = 0.15
        public var friendsVisited: Double = 0.10
        public var popularity: Double = 0.15
        /// Weight of the `favoriteCategory` signal. Off (0) by default so existing scores do not
        /// change. Set it, for example to 0.10, once candidates and visits carry `categoryID`.
        public var categoryAffinity: Double = 0
        public init() {}

        var all: [(String, Double)] {
            [("distance", distance), ("onUserMap", onUserMap), ("visitFrequency", visitFrequency),
             ("timeAffinity", timeAffinity), ("friendsVisited", friendsVisited), ("popularity", popularity),
             ("categoryAffinity", categoryAffinity)]
        }
    }

    /// Relative importance of each person signal. Only the ratios matter.
    public struct PersonWeights: Sendable, Equatable {
        public var mutualFriends: Double = 0.60
        public var sharedPlans: Double = 0.25
        public var sharedPlanRecency: Double = 0.15
        /// Weight of the `sharedVenues` signal. Off (0) by default so existing scores do not change.
        public var sharedVenues: Double = 0
        public init() {}

        var all: [(String, Double)] {
            [("mutualFriends", mutualFriends), ("sharedPlans", sharedPlans), ("sharedPlanRecency", sharedPlanRecency),
             ("sharedVenues", sharedVenues)]
        }
    }

    /// What to do with a venue the user visited within `repeatWindow`.
    public enum RepeatPolicy: Sendable, Equatable {
        /// Multiply the score by `repeatPenalty`.
        case penalize
        /// Drop the venue.
        case exclude
    }

    public var venueWeights = VenueWeights()
    public var personWeights = PersonWeights()

    // Venue tuning
    /// Scale of the exponential distance decay, in meters. A venue this far away scores `1/e` on distance.
    public var distanceScaleMeters: Double = 400
    /// Venues farther than this are dropped. Default 2 km.
    public var maxRadiusMeters: Double = 2_000
    /// Width (standard deviation, in hours) of the time-of-day match.
    public var timeSigmaHours: Double = 1.5
    /// Weight of a past visit made on the other kind of day (weekday vs weekend) in the time match, `0...1`.
    public var offDayFactor: Double = 0.5
    /// Number of own visits at which the frequency signal saturates.
    public var visitSaturation: Double = 10
    /// Minimum dwell time for a passively-detected presence to count as a real visit rather
    /// than a pass-by, after the stay-point detection literature's time-threshold stay point
    /// classifiers (Li et al., 2008; surveyed in Zheng, 2015, "Trajectory Data Mining: An
    /// Overview"), which commonly use dwell thresholds on the order of tens of minutes for
    /// city-scale GPS trajectories. Venue-level visits are shorter-lived than the neighborhoods
    /// that literature models, so the default here sits at the lower, venue-appropriate end
    /// also reported for retail dwell-to-intent research (a canonical "purchase intent"
    /// threshold around 5 minutes). A record with no `dwellDuration` (for example an explicit
    /// check-in) is unaffected by this and always counts. Default 5 minutes.
    public var goldenDwellThreshold: TimeInterval = 5 * 60
    /// Half-life, in days, of a qualifying own visit's contribution to the frequency signal:
    /// a visit this many days old counts half as much as a fresh one. After Koren's time-decay
    /// factor model (Koren, 2009, "Collaborative Filtering with Temporal Dynamics") and the
    /// related half-life decay formulation for recommender systems (Ding & Li, 2005, "Time
    /// Weight Collaborative Filtering"), so a long visit history still favours recent interest
    /// over a flat lifetime count. Default 30 days.
    public var visitRecencyHalfLifeDays: Double = 30
    public var friendVisitSaturation: Double = 5
    public var popularitySaturation: Double = 50
    /// Number of category-tagged own visits (recency-decayed) at which the category signal is
    /// fully trusted. With fewer, the signal is scaled down, so one visit does not define a taste.
    public var categoryEvidenceVisits: Double = 3
    /// Score multiplier applied for each higher-ranked suggestion of the same category already
    /// picked, `0...1`. 0 turns diversification off (default). 0.3 means the second cafe in the
    /// list keeps 70% of its score and the third keeps 49%.
    public var diversityPenalty: Double = 0
    /// A venue visited within this many seconds is considered "just visited". Default 4 hours.
    public var repeatWindow: TimeInterval = 4 * 3_600
    /// Score multiplier for a just-visited venue when `repeatPolicy == .penalize`, `0...1`.
    public var repeatPenalty: Double = 0.3
    public var repeatPolicy: RepeatPolicy = .penalize

    // Person tuning
    public var mutualFriendSaturation: Double = 10
    public var sharedPlanSaturation: Double = 5
    /// Days after which a shared plan counts half as much.
    public var sharedPlanHalfLifeDays: Double = 60
    /// Number of shared venues at which the shared-venue signal saturates.
    public var sharedVenueSaturation: Double = 5

    // Explanations
    /// A signal becomes a reason when its normalised value is at least this, `0...1`.
    public var reasonThreshold: Double = 0.5
    /// Maximum number of reasons per suggestion, `1...3`.
    public var maxReasons: Int = 3

    // Switches
    public var isVenueSuggestionEnabled: Bool = true
    public var isPeopleSuggestionEnabled: Bool = true

    public init() {}

    public static let `default` = SuggestionConfiguration()

    /// Throws when any value is unusable. `SuggestionEngine.init(configuration:clock:)` calls this.
    public func validate() throws {
        for (name, w) in venueWeights.all where !(w.isFinite && w >= 0) {
            throw SuggestionConfigurationError.invalidWeight("venueWeights.\(name)")
        }
        for (name, w) in personWeights.all where !(w.isFinite && w >= 0) {
            throw SuggestionConfigurationError.invalidWeight("personWeights.\(name)")
        }
        if venueWeights.all.reduce(0, { $0 + $1.1 }) <= 0 { throw SuggestionConfigurationError.zeroTotalWeight("venueWeights") }
        if personWeights.all.reduce(0, { $0 + $1.1 }) <= 0 { throw SuggestionConfigurationError.zeroTotalWeight("personWeights") }

        func positive(_ value: Double, _ name: String) throws {
            guard value.isFinite, value > 0 else { throw SuggestionConfigurationError.invalidParameter(name) }
        }
        func unit(_ value: Double, _ name: String) throws {
            guard value.isFinite, (0.0...1.0).contains(value) else { throw SuggestionConfigurationError.invalidParameter(name) }
        }
        try positive(distanceScaleMeters, "distanceScaleMeters")
        try positive(maxRadiusMeters, "maxRadiusMeters")
        try positive(timeSigmaHours, "timeSigmaHours")
        try positive(visitSaturation, "visitSaturation")
        try positive(goldenDwellThreshold, "goldenDwellThreshold")
        try positive(visitRecencyHalfLifeDays, "visitRecencyHalfLifeDays")
        try positive(friendVisitSaturation, "friendVisitSaturation")
        try positive(popularitySaturation, "popularitySaturation")
        try positive(mutualFriendSaturation, "mutualFriendSaturation")
        try positive(sharedPlanSaturation, "sharedPlanSaturation")
        try positive(sharedPlanHalfLifeDays, "sharedPlanHalfLifeDays")
        try positive(sharedVenueSaturation, "sharedVenueSaturation")
        try positive(categoryEvidenceVisits, "categoryEvidenceVisits")
        try unit(diversityPenalty, "diversityPenalty")
        try unit(offDayFactor, "offDayFactor")
        try unit(repeatPenalty, "repeatPenalty")
        try unit(reasonThreshold, "reasonThreshold")
        guard repeatWindow.isFinite, repeatWindow >= 0 else { throw SuggestionConfigurationError.invalidParameter("repeatWindow") }
        guard (1...3).contains(maxReasons) else { throw SuggestionConfigurationError.invalidParameter("maxReasons") }
    }
}
