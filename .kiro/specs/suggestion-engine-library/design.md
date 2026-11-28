# Design — check-in venue and friend-suggestion library

> Status: based on [requirements.md](requirements.md). Describes the part that belongs to the
> `social-connect-lib` library. Integrating it into a specific app (its data-adapter layer,
> backend, UI) belongs to that app's own spec and is not repeated here.

## Overview

The library stands alone, with a clear ownership boundary from any app that uses it.

| Part | Location | Public | Responsibility |
| --- | --- | --- | --- |
| `social-connect-lib` library (module `SocialConnect`) | this repo | Yes, MIT license | Scoring, ranking, explanation. No I/O. |
| Integration layer in the consuming app | the app's own repo | No | Filters data by permission, converts types, stores settings and dismissal lists, renders UI. |

```mermaid
flowchart LR
  subgraph App[Consuming app - closed, not part of this repo]
    Adapter[Adapter layer<br/>permission filtering + type conversion]
    UI[UI]
  end
  subgraph Lib[social-connect-lib - MIT, this repo]
    Engine[SuggestionEngine]
    VS[VenueScorer]
    PS[PersonScorer]
  end
  Adapter --> Engine
  Engine --> VS
  Engine --> PS
  Engine --> UI
```

Data only flows one way into the library. The library keeps no reference back to the app, and the
app never reads the library's internal state.

## Folder structure

```
social-connect-lib/
  Package.swift                 swift-tools-version 5.9, iOS 16, macOS 13, language mode 5
  LICENSE  README.md  CONTRIBUTING.md  SECURITY.md  CHANGELOG.md  .gitignore
  .github/workflows/ci.yml      swift build + swift test on macOS
  Sources/SocialConnect/
    Public/    SuggestionEngine.swift  Configuration.swift  Identifiers.swift
               VenueTypes.swift  PersonTypes.swift  Reason.swift  Clock.swift
    Internal/  Geo.swift  Normalization.swift  TimeAffinity.swift
               VenueScorer.swift  PersonScorer.swift  Scoring.swift
  Tests/SocialConnectTests/      Unit, property, golden, benchmark
```

The library imports only `Foundation`. No third-party dependencies.

## Public API

```swift
public struct SuggestionID: Hashable, Sendable, Comparable { public let rawValue: String }

public struct Coordinate: Sendable { public let latitude: Double; public let longitude: Double }

public struct SuggestionEngine: Sendable {
    public init(clock: any SuggestionClock = SystemClock())                       // default configuration, does not throw
    public init(configuration: SuggestionConfiguration,
                clock: any SuggestionClock = SystemClock()) throws                // throws SuggestionConfigurationError

    public func suggestVenues(context: VenueContext,
                              candidates: [VenueCandidate],
                              history: [VisitRecord] = [],
                              excluding: Set<SuggestionID> = [],
                              limit: Int = 5) -> SuggestionResult

    public func suggestPeople(candidates: [PersonCandidate],
                              excluding: PersonExclusions = PersonExclusions(),
                              limit: Int = 10) -> SuggestionResult
}

public struct SuggestionResult: Sendable {
    public let suggestions: [Suggestion]
    public let skippedInvalidCount: Int
}
public struct Suggestion: Sendable { public let id: SuggestionID; public let score: Double; public let reasons: [ReasonDetail] }
public struct ReasonDetail: Sendable { public let reason: SuggestionReason; public let count: Int? }
public enum SuggestionReason: String, Sendable, CaseIterable {
    case nearby, onYourMap, visitedOften, usualTimeOfDay, friendsVisited, popular   // venues
    case mutualFriends, sharedPlans                                                  // people
}
public protocol SuggestionClock: Sendable { var now: Date { get } }
```

Input types:

- `VenueContext`: `coordinate` (optional — `nil` when position is unknown), `timeZone`,
  `maxRadiusMeters` (optional, overrides configuration).
- `VenueCandidate`: `id`, `coordinate`, `isOnUserMap: Bool?`, `friendVisitCount: Int?`,
  `communityCheckinCount: Int?`.
- `VisitRecord`: `venueID`, `date`, `dwellDuration: TimeInterval?`. The current user's own
  check-in history (or a passively-detected presence).
- `PersonCandidate`: `id`, `mutualFriendCount: Int?`, `sharedPlanCount: Int?`,
  `lastSharedPlanAt: Date?`.
- `PersonExclusions`: `selfID`, `friendIDs`, `pendingIDs`, `blockedIDs`, `dismissedIDs`.

Privacy is enforced at the type level. The input types have no field for contacts, phone numbers,
a mutual friend's identity, another person's venues, or another person's private check-ins.
`VisitRecord` only describes the current user's own history. This satisfies Requirements 3.6 and
4.1 through 4.3.

## Scoring algorithm

Each signal is normalized to `[0, 1]`. The final score is a weighted average over the signals that
are **present**, then multiplied by a confidence factor.

```
base       = Σ(w_i · s_i) / Σ(w_i)            over the signals i that are present
confidence = 0.5 + 0.5 · Σ(w_i present) / Σ(w_i all)
score      = base · confidence                ∈ [0, 1]
```

A missing signal does not error and does not pull the score down, but it does lower confidence
(Requirement 2.4). A user with no history still has distance, personal-map membership, and
popularity, so a list is still returned (Requirement 2.5).

**Venue** signals (default weights sum to 1.0):

| Signal | Weight | Normalization `s` | Reason (when `s ≥ 0.5`) |
| --- | --- | --- | --- |
| Distance `d` (haversine) | 0.30 | `exp(-d / 400m)` | `nearby` |
| On the user's personal map | 0.15 | 1 if present, 0 otherwise | `onYourMap` |
| Own visit frequency (half-life decayed) | 0.15 | `min(1, ln(1+n') / ln(1+10))` | `visitedOften` |
| Time of day and day kind match | 0.15 | see below | `usualTimeOfDay` |
| Friends who visited `f` | 0.10 | `min(1, ln(1+f) / ln(1+5))` | `friendsVisited` |
| App-wide popularity `p` | 0.15 | `min(1, ln(1+p) / ln(1+50))` | `popular` |

Time-of-day match: for the user's own check-ins at that exact venue, each one contributes
`exp(-Δh² / (2·1.5²))`, where `Δh` is the hour-of-day difference on a 24-hour wheel, in the
context's time zone. A visit on the same day kind (weekday or weekend) counts a factor of 1, a
different day kind counts 0.5. `s` is the average of these contributions. With no past visit at
all, the signal is absent.

A `VisitRecord` whose `dwellDuration` is below `goldenDwellThreshold` (default 5 minutes) is
treated as a pass-by rather than a real visit, and is excluded from both the visit-frequency and
time-of-day signals. A record with no `dwellDuration` (for example an explicit check-in) always
counts.

Anti-repeat: if a venue's most recent check-in falls within `repeatWindow` (default 4 hours), its
`score` is multiplied by `repeatPenalty` (default 0.3), or it is excluded outright when
`repeatPolicy = .exclude` (Requirement 2.7).

Candidates excluded before scoring: invalid coordinate, empty `id`, beyond `maxRadiusMeters`
(default 2,000 m), or present in `excluding`. Invalid candidates are added to
`skippedInvalidCount` (Requirement 6.2).

**Person** signals (weights sum to 1.0):

| Signal | Weight | Normalization `s` | Reason |
| --- | --- | --- | --- |
| Mutual friends `m` | 0.60 | `min(1, ln(1+m) / ln(1+10))` | `mutualFriends` with `count = m` |
| Shared plans `k` | 0.25 | `min(1, ln(1+k) / ln(1+5))` | `sharedPlans` with `count = k` |
| Recency of the last shared plan | 0.15 | `exp(-days · ln2 / 60)` | folded into `sharedPlans` |

A candidate who is the user themselves, an existing friend, pending, blocked, or already dismissed
is excluded even if still present in the input (Requirements 3.3 and 3.4).

**Reasons.** A signal's contribution is `w_i · s_i / Σ(w present)`. Only a signal with `s ≥ 0.5`
becomes a reason. Reasons are ordered by descending contribution, ties broken by `rawValue`, capped
at 3. If no signal reaches the threshold, the single largest-contributing signal is used instead,
so every suggestion always carries at least one reason (Requirement 2.2).

**Ordering.** Score descending, ties broken by ascending `SuggestionID.rawValue`. The function is a
pure function of its input, configuration, and `clock.now`, so results are reproducible
(Requirements 5.4 and 5.5).

**Complexity.** The library indexes history by `venueID` once, `O(H)`, then scores each candidate,
for a total of `O(H + C·v)` where `v` is the number of past visits at that venue. With 5,000
records and 500 candidates this is a very small amount of work. The 50 ms target (Requirement 6.1)
is checked by the benchmark in the repo.

## Configuration

`SuggestionConfiguration` is a `Sendable` struct holding the per-kind weight sets, the constants
above, and two switches, `isVenueSuggestionEnabled` and `isPeopleSuggestionEnabled`. When a switch
is off, the corresponding function returns an empty result right at the top, before iterating any
candidates (Requirement 4.6). Weights must be non-negative. When a weight group's total is zero,
initialization returns an error rather than calling `fatalError`.

## Open-source packaging

- `Package.swift`: one library target and one test target, `swiftLanguageVersions: [.v5]`,
  platforms iOS 16 and macOS 13.
- MIT `LICENSE`.
- GitHub Actions CI on `macos-latest`: `swift build` then `swift test`.
- Test data is code-generated (seeded RNG), never real. Place and person names in tests are
  fabricated strings.
- The SPM package name is `social-connect-lib`; the library product and module are both
  `SocialConnect`.
- Before pushing: scan `git log -p` and the file tree for keys, plists, internal domain names, or
  paths into any consuming app's code (Requirement 8.5).

## Correctness

The following properties are checked with property-based tests (seeded random input):

1. **Range:** every `score` is in `[0, 1]` and never NaN.
2. **Determinism:** the same input, configuration and clock produce an identical result, even
   under a permutation of candidate order.
3. **Ordering:** `score` never increases down the list, ties broken by ascending `id`.
4. **Limit:** `suggestions.count <= limit`.
5. **Exclusion:** no id in `excluding` or `PersonExclusions` ever appears in the result.
6. **Monotonic in distance:** with every other signal equal, a closer candidate never scores lower.
7. **Missing signal:** dropping a signal never errors, and the result still carries a reason.
8. **Reasons:** every suggestion has 1 to 3 reasons, ordered by descending contribution.
9. **Bad data:** a NaN, infinite, or out-of-range coordinate, or an empty id, never crashes, and is
   counted in `skippedInvalidCount`.
10. **Switch off:** returns an empty list without iterating any candidate.

There are also golden tests against a handful of fixed scenarios to catch unintended score drift, a
benchmark over 500 candidates and 5,000 history records, and a test asserting the input types carry
no sensitive field (checked by API review, documented in `CONTRIBUTING`).

## Decisions considered

| Decision | Chosen | Alternative | Reason |
| --- | --- | --- | --- |
| Where to score | On-device | On the server | History and time-of-day data never leave the device; the library needs no network, so testing and open-sourcing it are easy. The trade-off is the server only returns raw aggregate numbers. |
| Method | Weighted rules | Machine learning | Not enough data yet. Rules are explainable and deterministic. |
| ID | `SuggestionID` wrapping a `String` | A generic ID type | A simpler API, with no dependency on the app's own `UUID` usage. The trade-off is the app must convert both ways. |
| Optional position | `VenueContext.coordinate: Coordinate?` | A required position | Users who haven't granted location access still get suggestions driven by habit, just missing the distance signal. |
| Visit frequency | Half-life decayed, not a raw count | A flat lifetime count | A visit from 2 years ago shouldn't carry the same weight as one from this week. |
| Library folder | A separate git repo, excluded from the consuming app's repo | A submodule or subtree | Simplest for an early stage. Can move to a submodule later once a release exists. |

## Requirement traceability

| Requirement | Implemented in |
| --- | --- |
| 1 Boundary | Folder structure, `Foundation`-only API, `SuggestionID`, `Coordinate` |
| 2 Venue suggestions | `VenueScorer`, the venue signal table, anti-repeat |
| 3 Friend suggestions | `PersonScorer`, the person signal table, `PersonExclusions` |
| 4 Privacy | Input types, configuration switches |
| 5 Explanation | `SuggestionReason`, `ReasonDetail`, `SuggestionConfiguration`, `SuggestionClock` |
| 6 Performance, robustness | Indexing by `venueID`, `skippedInvalidCount`, `Sendable` types |
| 8 Open source | "Open-source packaging" section |
