import XCTest
@testable import SocialConnect

final class GeoTests: XCTestCase {
    func testZeroDistance() {
        XCTAssertEqual(Geo.distanceMeters(Fixture.origin, Fixture.origin), 0, accuracy: 1e-9)
    }

    func testOneDegreeOfLatitudeIsAbout111Km() {
        let a = Coordinate(latitude: 10, longitude: 106)
        let b = Coordinate(latitude: 11, longitude: 106)
        XCTAssertEqual(Geo.distanceMeters(a, b), 111_195, accuracy: 100)
    }

    func testDistanceIsSymmetric() {
        let a = Coordinate(latitude: 10.5, longitude: 106.2)
        let b = Coordinate(latitude: 10.7, longitude: 106.9)
        XCTAssertEqual(Geo.distanceMeters(a, b), Geo.distanceMeters(b, a), accuracy: 1e-6)
    }

    func testFixtureNorthHelperMatchesHaversine() {
        XCTAssertEqual(Geo.distanceMeters(Fixture.origin, Fixture.north(1_000)), 1_000, accuracy: 1)
    }

    func testAntipodalDistanceIsHalfTheCircumference() {
        let a = Coordinate(latitude: 0, longitude: 0)
        let b = Coordinate(latitude: 0, longitude: 180)
        XCTAssertEqual(Geo.distanceMeters(a, b), Double.pi * Geo.earthRadiusMeters, accuracy: 1)
    }

    func testCoordinateValidity() {
        XCTAssertTrue(Coordinate(latitude: 90, longitude: -180).isValid)
        XCTAssertFalse(Coordinate(latitude: .nan, longitude: 0).isValid)
        XCTAssertFalse(Coordinate(latitude: 0, longitude: .infinity).isValid)
        XCTAssertFalse(Coordinate(latitude: 90.0001, longitude: 0).isValid)
        XCTAssertFalse(Coordinate(latitude: 0, longitude: -180.5).isValid)
    }
}

final class NormalizationTests: XCTestCase {
    func testClamp() {
        XCTAssertEqual(Normalization.clamp01(-1), 0)
        XCTAssertEqual(Normalization.clamp01(2), 1)
        XCTAssertEqual(Normalization.clamp01(.nan), 0)
        XCTAssertEqual(Normalization.clamp01(.infinity), 0)
        XCTAssertEqual(Normalization.clamp01(0.4), 0.4)
    }

    func testLogSaturation() {
        XCTAssertEqual(Normalization.logSaturation(0, saturation: 10), 0)
        XCTAssertEqual(Normalization.logSaturation(-3, saturation: 10), 0)
        XCTAssertEqual(Normalization.logSaturation(10, saturation: 10), 1, accuracy: 1e-12)
        XCTAssertEqual(Normalization.logSaturation(1_000, saturation: 10), 1)
        var previous = 0.0
        for n in 1...10 {
            let value = Normalization.logSaturation(n, saturation: 10)
            XCTAssertGreaterThan(value, previous)
            previous = value
        }
    }

    func testExponentialDecay() {
        XCTAssertEqual(Normalization.exponentialDecay(0, scale: 400), 1)
        XCTAssertEqual(Normalization.exponentialDecay(400, scale: 400), exp(-1.0), accuracy: 1e-12)
        XCTAssertEqual(Normalization.exponentialDecay(-5, scale: 400), 1)
    }

    func testHalfLifeDecay() {
        XCTAssertEqual(Normalization.halfLifeDecay(60, halfLife: 60), 0.5, accuracy: 1e-12)
        XCTAssertEqual(Normalization.halfLifeDecay(120, halfLife: 60), 0.25, accuracy: 1e-12)
        XCTAssertEqual(Normalization.halfLifeDecay(-10, halfLife: 60), 1)
    }
}

final class ConfigurationTests: XCTestCase {
    func testDefaultIsValid() throws {
        XCTAssertNoThrow(try SuggestionConfiguration.default.validate())
        let venue = SuggestionConfiguration.default.venueWeights.all.reduce(0) { $0 + $1.1 }
        let person = SuggestionConfiguration.default.personWeights.all.reduce(0) { $0 + $1.1 }
        XCTAssertEqual(venue, 1, accuracy: 1e-12)
        XCTAssertEqual(person, 1, accuracy: 1e-12)
    }

    func testRejectsBadWeights() {
        var negative = SuggestionConfiguration()
        negative.venueWeights.distance = -0.1
        XCTAssertThrowsError(try negative.validate()) {
            XCTAssertEqual($0 as? SuggestionConfigurationError, .invalidWeight("venueWeights.distance"))
        }
        var nan = SuggestionConfiguration()
        nan.personWeights.mutualFriends = .nan
        XCTAssertThrowsError(try nan.validate())
    }

    func testRejectsZeroTotalWeight() {
        var config = SuggestionConfiguration()
        config.personWeights.mutualFriends = 0
        config.personWeights.sharedPlans = 0
        config.personWeights.sharedPlanRecency = 0
        XCTAssertThrowsError(try config.validate()) {
            XCTAssertEqual($0 as? SuggestionConfigurationError, .zeroTotalWeight("personWeights"))
        }
    }

    func testRejectsBadParameters() {
        func throwsInvalid(_ edit: (inout SuggestionConfiguration) -> Void, _ name: String, line: UInt = #line) {
            var config = SuggestionConfiguration()
            edit(&config)
            XCTAssertThrowsError(try config.validate(), line: line) {
                XCTAssertEqual($0 as? SuggestionConfigurationError, .invalidParameter(name), line: line)
            }
        }
        throwsInvalid({ $0.distanceScaleMeters = 0 }, "distanceScaleMeters")
        throwsInvalid({ $0.maxRadiusMeters = .infinity }, "maxRadiusMeters")
        throwsInvalid({ $0.repeatPenalty = 1.5 }, "repeatPenalty")
        throwsInvalid({ $0.reasonThreshold = -0.1 }, "reasonThreshold")
        throwsInvalid({ $0.maxReasons = 0 }, "maxReasons")
        throwsInvalid({ $0.maxReasons = 4 }, "maxReasons")
        throwsInvalid({ $0.repeatWindow = -1 }, "repeatWindow")
    }

    func testEngineInitThrowsOnInvalidConfiguration() {
        var config = SuggestionConfiguration()
        config.timeSigmaHours = 0
        XCTAssertThrowsError(try SuggestionEngine(configuration: config))
    }
}

final class LocalTimeTests: XCTestCase {
    /// The arithmetic implementation must agree with `Calendar` for many instants and zones.
    func testMatchesCalendar() {
        var rng = SplitMix64(seed: 42)
        let zones = ["UTC", "Asia/Ho_Chi_Minh", "America/Los_Angeles", "Pacific/Auckland", "Asia/Kolkata"]
            .compactMap { TimeZone(identifier: $0) }
        for _ in 0..<2_000 {
            let date = Date(timeIntervalSince1970: Double.random(in: -1_000_000_000...4_000_000_000, using: &rng))
            for zone in zones {
                var calendar = Calendar(identifier: .gregorian)
                calendar.timeZone = zone
                let parts = calendar.dateComponents([.hour, .minute, .second, .weekday], from: date)
                let expectedHour = Double(parts.hour!) + Double(parts.minute!) / 60 + Double(parts.second!) / 3_600
                let expectedWeekend = parts.weekday == 1 || parts.weekday == 7
                let local = LocalTime(date, timeZone: zone)
                XCTAssertEqual(local.hour, expectedHour, accuracy: 1.0 / 3_600 + 1e-6, "\(date) \(zone.identifier)")
                XCTAssertEqual(local.isWeekend, expectedWeekend, "\(date) \(zone.identifier)")
            }
        }
    }

    func testTimeAffinityPrefersSameHourAndSameKindOfDay() {
        let now = LocalTime(Fixture.now, timeZone: Fixture.utc)
        func affinity(_ visits: [Date]) -> Double? {
            TimeAffinity.value(visits: visits, now: now, timeZone: Fixture.utc, sigmaHours: 1.5, offDayFactor: 0.5)
        }
        XCTAssertNil(affinity([]))
        let sameHour = affinity([Fixture.now.addingTimeInterval(-7 * 86_400)])!
        let twelveHoursOff = affinity([Fixture.now.addingTimeInterval(-7 * 86_400 - 12 * 3_600)])!
        // Fixture.now is a Friday. One day earlier is Thursday (same kind), six days earlier is Saturday (other kind).
        let sameKindOfDay = affinity([Fixture.now.addingTimeInterval(-86_400)])!
        let otherKindOfDay = affinity([Fixture.now.addingTimeInterval(-86_400 * 6)])!
        XCTAssertEqual(sameHour, 1, accuracy: 1e-9)
        XCTAssertLessThan(twelveHoursOff, 0.001)
        XCTAssertEqual(sameKindOfDay, 1, accuracy: 1e-9)
        XCTAssertEqual(otherKindOfDay, 0.5, accuracy: 1e-9)
    }

    func testTimeAffinityWrapsAroundMidnight() {
        // 23:30 and 00:30 are one hour apart, not 23.
        let late = Date(timeIntervalSince1970: 1_800_000_000 - 8 * 3_600 + 23.5 * 3_600 - 86_400) // 23:30 UTC the day before
        let now = LocalTime(Date(timeIntervalSince1970: 1_800_000_000 - 8 * 3_600 + 0.5 * 3_600), timeZone: Fixture.utc) // 00:30 UTC
        let value = TimeAffinity.value(visits: [late], now: now, timeZone: Fixture.utc, sigmaHours: 1.5, offDayFactor: 1)!
        XCTAssertEqual(value, exp(-1.0 / (2 * 1.5 * 1.5)), accuracy: 1e-9)
    }
}
