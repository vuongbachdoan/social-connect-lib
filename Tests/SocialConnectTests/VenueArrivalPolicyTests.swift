import Foundation
import XCTest
import SocialConnect

final class VenueArrivalPolicyTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    func testArrivalSuggestsCheckInOnlyForPlacesOnTheCurrentMap() {
        XCTAssertEqual(action(.regionEntry), .suggestCheckIn)
        XCTAssertEqual(action(.regionEntry, onMap: false), .discoverVenue)
        XCTAssertEqual(action(.location(distanceMeters: 250, horizontalAccuracyMeters: 150)), .suggestCheckIn)
    }

    func testForegroundRejectsDistantOrInaccurateLocations() {
        XCTAssertNil(action(.location(distanceMeters: 251, horizontalAccuracyMeters: 100)))
        XCTAssertNil(action(.location(distanceMeters: 100, horizontalAccuracyMeters: 151)))
        XCTAssertNil(action(.location(distanceMeters: -1, horizontalAccuracyMeters: 100)))
        XCTAssertNil(action(.location(distanceMeters: 100, horizontalAccuracyMeters: -1)))
        XCTAssertNil(action(.location(distanceMeters: .nan, horizontalAccuracyMeters: 100)))
    }

    func testCooldownAppliesToBothArrivalSources() {
        let cooldown = VenueArrivalPolicy.notificationCooldown
        let recent = now.addingTimeInterval(1 - cooldown)
        XCTAssertNil(action(.regionEntry, lastNotificationAt: recent))
        XCTAssertNil(action(.location(distanceMeters: 50, horizontalAccuracyMeters: 30), lastNotificationAt: recent))
        XCTAssertNil(action(.regionEntry, lastNotificationAt: now.addingTimeInterval(1)))
        XCTAssertEqual(action(.regionEntry, lastNotificationAt: now.addingTimeInterval(-cooldown)), .suggestCheckIn)
    }

    private func action(_ event: VenueArrivalPolicy.Event, onMap: Bool = true,
                        lastNotificationAt: Date? = nil) -> VenueArrivalPolicy.Action? {
        VenueArrivalPolicy.action(for: event, isOnUserMap: onMap, lastNotificationAt: lastNotificationAt, now: now)
    }
}
