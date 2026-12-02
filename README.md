# social-connect-lib

A small, dependency-free Swift package that ranks two things for a social check-in app:

- **Venues** a user is likely to check in at right now.
- **People** a user may want to connect with.

It is a pure scoring engine. It takes data your app already holds, returns a ranked list with
machine-readable reasons, and does nothing else: no network, no disk, no analytics, no location
access, and no UI.

- Swift 5 language mode, `Foundation` only
- iOS 16+ and macOS 13+
- Deterministic: same input, configuration and clock give the same output
- Rule-based and explainable. No machine learning, no model files

## Installation

Swift Package Manager:

```swift
.package(url: "https://github.com/vuongbachdoan/social-connect-lib.git", exact: "0.1.0")
```

```swift
.target(name: "YourApp", dependencies: [
    .product(name: "SocialConnect", package: "social-connect-lib"),
])
```

For local development, point at the folder instead: `.package(path: "../social-connect-lib")`.

## Usage

### Venues

```swift
import SocialConnect

let engine = SuggestionEngine()

let context = VenueContext(
    coordinate: Coordinate(latitude: 10.0, longitude: 106.0),
    timeZone: .current)

let candidates = [
    VenueCandidate(id: "venue-1", coordinate: Coordinate(latitude: 10.001, longitude: 106.0),
                   isOnUserMap: true, friendVisitCount: 2, communityCheckinCount: 40),
    VenueCandidate(id: "venue-2", coordinate: Coordinate(latitude: 10.006, longitude: 106.0)),
]

// The current user's own past check-ins. Pass [] for a new user.
let history = [VisitRecord(venueID: "venue-1", date: Date().addingTimeInterval(-86_400))]

let result = engine.suggestVenues(context: context, candidates: candidates, history: history, limit: 5)
for suggestion in result.suggestions {
    print(suggestion.id, suggestion.score, suggestion.reasons.map(\.reason))
}
```

Pass `coordinate: nil` in `VenueContext` when the position is unknown (for example the user has not
granted location access). The distance signal and the radius filter are then left out, and venues are
ranked by the remaining signals such as visit history and time of day. A venue with no usable signal at
all is not returned.

### People

```swift
let people = [
    PersonCandidate(id: "user-a", mutualFriendCount: 3, sharedPlanCount: 1, lastSharedPlanAt: Date()),
    PersonCandidate(id: "user-b", mutualFriendCount: 1),
]

let exclusions = PersonExclusions(
    selfID: "me", friendIDs: ["user-z"], pendingIDs: [], blockedIDs: [], dismissedIDs: [])

let result = engine.suggestPeople(candidates: people, excluding: exclusions, limit: 10)
// A reason like .mutualFriends carries a count (3) that you can render as "3 mutual friends".
```

### Configuration

```swift
var config = SuggestionConfiguration()
config.venueWeights.distance = 0.4
config.repeatPolicy = .exclude        // hide venues visited in the last 4 hours
config.isPeopleSuggestionEnabled = false
let engine = try SuggestionEngine(configuration: config)   // throws on invalid values
```

Use `FixedClock` (or your own `SuggestionClock`) for reproducible results in tests.

### Arrival reminders

Pass a region entry or a foreground location sample to `VenueArrivalPolicy.action`, along with
the venue's map membership and the date of its last notification. The policy returns
`.suggestCheckIn` for a place on the user's map or `.discoverVenue` for a nearby candidate
outside it. Foreground samples use a 250 m distance limit and 150 m accuracy limit.
Both entry sources use an eight-hour cooldown per venue.

The host registers the region, provides candidates and timestamps, and delivers notifications.

### Opt-in signals (0.3.0)
Three additions are off by default so existing scores do not change:
```swift
var config = SuggestionConfiguration()
config.venueWeights.categoryAffinity = 0.10   // needs VenueCandidate.categoryID and VisitRecord.categoryID
config.personWeights.sharedVenues = 0.15      // needs PersonCandidate.sharedVenueCount
config.diversityPenalty = 0.3                 // 2nd venue of a category keeps 70% of its score
```
`ReasonDetail.distanceMeters` is set for `nearby`, so the host can show "120 m away".
`VenueArrivalPolicy.Configuration` makes the arrival limits tunable, and `scalingCooldown(by:)`
lets a host back off after the user dismisses a venue.
## How scoring works

Each signal is normalised to `0...1`. The score is the weighted mean of the signals that are
**present**, shrunk by how much of the total weight is present:

```
base       = Σ(w·s) / Σ(w of present signals)
confidence = 0.5 + 0.5 · Σ(w of present signals) / Σ(w of all signals)
score      = base · confidence
```

A missing signal (`nil`) is left out. It is not treated as zero. A brand-new user with no history
is still ranked by distance, map membership and popularity.

| Venue signal | Default weight | Normalisation | Reason |
| --- | --- | --- | --- |
| Distance | 0.30 | `exp(-d / 400 m)` | `nearby` |
| On the user's map | 0.15 | 1 or 0 | `onYourMap` |
| Own visit frequency | 0.15 | `ln(1+n') / ln(1+10)`, capped at 1, where `n'` is a half-life-30-day-decayed sum of qualifying visits | `visitedOften` |
| Time of day and weekday/weekend | 0.15 | Gaussian over hour difference, σ = 1.5 h | `usualTimeOfDay` |
| Friends who visited | 0.10 | `ln(1+n) / ln(1+5)`, capped at 1 | `friendsVisited` |
| App-wide popularity | 0.15 | `ln(1+n) / ln(1+50)`, capped at 1 | `popular` |
| Favourite category (opt-in) | 0 | recency-decayed share of own visits in the venue's category, scaled by `min(1, total / categoryEvidenceVisits)` | `favoriteCategory` |

A `VisitRecord` with a `dwellDuration` below `goldenDwellThreshold` (default 5 minutes) is a
pass-by, not a visit: it is excluded from both the visit frequency and time-of-day signals. A
record with no `dwellDuration` (for example an explicit check-in) always qualifies.

| Person signal | Default weight | Normalisation | Reason |
| --- | --- | --- | --- |
| Mutual friends | 0.60 | `ln(1+n) / ln(1+10)`, capped at 1 | `mutualFriends` |
| Shared plans | 0.25 | `ln(1+n) / ln(1+5)`, capped at 1 | `sharedPlans` |
| Recency of the last shared plan | 0.15 | half-life 60 days | `sharedPlans` |
| Shared venues (opt-in) | 0 | `ln(1+n) / ln(1+5)`, capped at 1 | `sharedVenues` |

A venue visited within the last 4 hours is down-weighted (×0.3) or excluded, depending on
`repeatPolicy`. Venues beyond 2 km are dropped. Each suggestion carries 1 to 3 reasons, ordered by
their contribution to the score. Ties are broken by id.

## Privacy contract

The library cannot check where your data came from, so the contract is on the caller:

- Pass only data the current user is already allowed to see.
- Never derive a signal from another person's private check-ins.
- Send popularity as a bare aggregate number, not as a list of people.
- Persist dismissals yourself. The library keeps no state and passes them back via `excluding`.

The input types are an explicit allow-list. There is no field for contacts, phone numbers, the
identities of mutual friends, or another person's venues, and a test guards that list. Reasons for
people expose only the kind of connection and a count, for example "3 mutual friends".

## Performance

Measured on a Mac with 500 candidates and 5,000 history records: about 5 ms per call. Measure on
your oldest supported device before relying on it there.

## Example apps

Two small, independent SwiftUI apps in this repo show the same engine reused for two unrelated
products, with zero changes to `SocialConnect` itself:

- **[CheckInDemo](CheckInDemo)** — the original domain: rank nearby venues to check in at, and
  people you may want to connect with.
- **[StudyBuddyFinder](StudyBuddyFinder)** — a campus app with nothing to do with check-ins.
  "Venues" become study spots, "visits" become study sessions, "mutual friends" become mutual
  classes — the exact same `SuggestionEngine` API, reframed.

Each is its own Swift package that depends on this one by relative path. Run either with:

```
cd CheckInDemo && swift run        # or: cd StudyBuddyFinder && swift run
```

## Development

```
swift build
swift test
```

See [CONTRIBUTING.md](CONTRIBUTING.md). Report vulnerabilities as described in
[SECURITY.md](SECURITY.md).

## License

[MIT](LICENSE)
