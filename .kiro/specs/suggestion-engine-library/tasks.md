# Implementation plan — social-connect-lib

Backend work and integration into a specific app (its data-adapter layer, UI, migrations) belong
to that app's own spec and are not repeated here. A `*` marks a test or verification task — still
in scope, but can be done right after its adjacent code task.

## Tasks

- [x] 1. Set up the library's folder and git repo
  - [x] 1.1 Own `git init`, `.gitignore`, `Package.swift` (swift-tools-version 5.9, iOS 16, macOS
    13, `swiftLanguageVersions: [.v5]`, library product `SocialConnect`). See Requirements 1, 8.
  - [x] 1.2 Add an MIT `LICENSE`. See Requirement 8.1.
  - [x] 1.3 Exclude this folder from the consuming app's repo (e.g. `.gitignore`). See
    Requirement 8.6.
- [x] 2. Public types and pure utilities
  - [x] 2.1 Implement `SuggestionID`, `Coordinate`, `SuggestionClock` and `SystemClock`. See
    Requirements 5.5, 6.3.
  - [x] 2.2 Implement `SuggestionReason`, `ReasonDetail`, `Suggestion` and `SuggestionResult`. See
    Requirement 5.1.
  - [x] 2.3 Implement `SuggestionConfiguration` with defaults, validating non-negative weights and
    a non-zero total. Initialization returns an error, never `fatalError`. See Requirement 5.3.
  - [x] 2.4 Implement `Geo` (haversine, coordinate validity) and `Normalization` (`exp` decay,
    `log` normalization, clamped to `[0, 1]`).
  - [x]* 2.5 Write unit tests for `Geo` and `Normalization`, covering NaN, infinity, out-of-range
    and boundary values.
- [x] 3. Venue suggestions
  - [x] 3.1 Implement `VenueContext`, `VenueCandidate`, `VisitRecord` and `TimeAffinity`
    (hour-of-day distance on a 24-hour wheel, weekday/weekend kind by time zone). See
    Requirement 2.3.
  - [x] 3.2 Implement `VenueScorer`: normalize signals, weighted score over present signals,
    confidence factor, anti-repeat, reasons. See Requirements 2.1–2.7, 5.2.
  - [x]* 3.3 Write property test — score in `[0, 1]`, never NaN (Property 1)
  - [x]* 3.4 Write property test — monotonic in distance (Property 6)
  - [x]* 3.5 Write property test — dropping one signal never errors, and every suggestion has 1 to
    3 reasons ordered by descending contribution (Properties 7 & 8)
  - [x]* 3.6 Write unit tests: a user with no history (Requirement 2.5), anti-repeat inside and
    outside the window (2.7), beyond the radius, and a dismissed venue (2.6).
- [x] 4. Friend suggestions
  - [x] 4.1 Implement `PersonCandidate`, `PersonExclusions` and `PersonScorer`. See
    Requirements 3.1–3.6.
  - [x]* 4.2 Write property test — no id in `PersonExclusions` ever appears in the result
    (Property 5)
  - [x]* 4.3 Write unit tests: each exclusion group on its own, the `mutualFriends` reason with its
    count, `sharedPlans` decaying over time.
- [x] 5. Engine, ranking and switches
  - [x] 5.1 Implement ranking (score descending, ties by `rawValue`, cut to `limit`, capped at 3
    reasons) and `SuggestionEngine` with its two functions, `suggestVenues` and `suggestPeople`.
    See Requirements 5.2, 5.4.
  - [x] 5.2 Count `skippedInvalidCount` for invalid coordinates, empty ids, and negative values.
    See Requirement 6.2.
  - [x] 5.3 Both configuration switches return an empty result at the top of the function. See
    Requirement 4.6.
  - [x]* 5.4 Write property test — deterministic, even under a candidate permutation (Property 2)
  - [x]* 5.5 Write property test — score ordering and the `limit` cutoff (Properties 3 & 4)
  - [x]* 5.6 Write property test — bad data never crashes (Property 9) and a switch off (Property 10)
  - [x]* 5.7 Write golden tests against a handful of fixed scenarios to catch unintended score
    drift.
  - [x]* 5.8 Write a benchmark: 500 candidates, 5,000 history records, against the 50 ms target.
    See Requirement 6.1.
- [x] 6. Checkpoint — `swift build` and `swift test` pass on macOS.
- [x] 7. Open-source documentation and CI
  - [x] 7.1 Write `README.md` (goal, SPM installation, a usage example for each suggestion kind,
    privacy commitments), `CONTRIBUTING.md`, `SECURITY.md`, `CHANGELOG.md`. See
    Requirements 8.1, 8.2.
  - [x] 7.2 Add `.github/workflows/ci.yml` running `swift build` and `swift test` on
    `macos-latest`, only on `pull_request` and `push` to `main`. See Requirement 8.4.
  - [x] 7.3 Scan the file tree and `git log -p` for keys, plists, internal domain names, and paths
    into a consuming app's code. See Requirements 8.3, 8.5.
- [x] 8. Release
  - [x] 8.1 Create the `vuongbachdoan/social-connect-lib` GitHub repo, public, with an MIT license
    detectable in the About section. `swift build`/`swift test` pass before pushing, `.build`
    cleaned up. CI ran automatically on the first push.
  - [x] 8.2 Tag release `0.1.0` (via a GitHub Release, not a local `git tag`, since the build
    machine has no GPG secret key to sign a tag with). See Requirement 8.7.
- [x] 9. Time-decayed visit-frequency signal
  - [x] 9.1 Add `VisitRecord.dwellDuration` and `SuggestionConfiguration.goldenDwellThreshold`
    (default 5 minutes): a passively-detected presence shorter than this threshold is a pass-by,
    not a real visit, and is excluded from the visit-frequency and time-of-day signals.
  - [x] 9.2 Change the visit-frequency signal from a flat count to a half-life-decayed sum
    (`visitRecencyHalfLifeDays`, default 30 days), matching the existing shared-plan-recency decay
    already used for friend suggestions.
  - [x]* 9.3 Update the golden test for the venue score change caused by the new formula, and add a
    dedicated test for the dwell threshold.
- [x] 10. Checkpoint — `swift test` passes after the frequency-formula change; `CHANGELOG.md`
  records the change and why.
