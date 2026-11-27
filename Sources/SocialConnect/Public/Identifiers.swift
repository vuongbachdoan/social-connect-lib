import Foundation

/// An opaque, host-defined identifier for a venue or a person.
///
/// The library never interprets the value. Hosts typically wrap a UUID string.
/// Ordering is the lexicographic order of `rawValue` and is used to break score ties
/// deterministically.
public struct SuggestionID: Hashable, Sendable, Comparable, ExpressibleByStringLiteral, CustomStringConvertible {
    public let rawValue: String

    public init(_ rawValue: String) { self.rawValue = rawValue }
    public init(stringLiteral value: String) { self.rawValue = value }

    public var description: String { rawValue }

    public static func < (lhs: SuggestionID, rhs: SuggestionID) -> Bool { lhs.rawValue < rhs.rawValue }
}

/// A WGS84 coordinate in degrees. Independent of CoreLocation so the library stays portable.
public struct Coordinate: Hashable, Sendable {
    public let latitude: Double
    public let longitude: Double

    public init(latitude: Double, longitude: Double) {
        self.latitude = latitude
        self.longitude = longitude
    }

    /// `true` when both components are finite and inside the valid WGS84 range.
    public var isValid: Bool {
        latitude.isFinite && longitude.isFinite
            && (-90.0...90.0).contains(latitude)
            && (-180.0...180.0).contains(longitude)
    }
}
