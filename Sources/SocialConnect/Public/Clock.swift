import Foundation

/// The only source of "now" the scoring logic may use. Replace it in tests for reproducible results.
public protocol SuggestionClock: Sendable {
    var now: Date { get }
}

/// Reads the system time.
public struct SystemClock: SuggestionClock {
    public init() {}
    public var now: Date { Date() }
}

/// Always returns the same instant. Useful for tests and golden scenarios.
public struct FixedClock: SuggestionClock {
    public let now: Date
    public init(_ now: Date) { self.now = now }
}
