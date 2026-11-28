---
inclusion: always
---

# social-connect-lib repo structure

| Path | Responsibility |
| --- | --- |
| `Package.swift` | The single SPM configuration source: swift-tools-version 5.9, platforms iOS 16 / macOS 13, `swiftLanguageVersions: [.v5]`, one library target (`SocialConnect`) and one test target. |
| `Sources/SocialConnect/Public/` | The entire public API surface: `SuggestionEngine`, `SuggestionConfiguration`, `Identifiers` (`SuggestionID`, `Coordinate`), `VenueTypes`, `PersonTypes`, `Reason`, `Clock`. This is the stable contract across major versions — check `CONTRIBUTING.md` before renaming or retyping anything here. |
| `Sources/SocialConnect/Internal/` | Non-public algorithm code: `Geo` (haversine, coordinate validation), `Normalization` (the `exp`/`log` normalization functions), `TimeAffinity` (time-of-day/day-kind match), `VenueScorer`, `PersonScorer`, `Scoring` (scoring, ranking, and reason selection shared by both scorers). |
| `Tests/SocialConnectTests/` | `FoundationTests` (Geo/Normalization), `VenueSuggestionTests`, `PersonSuggestionTests` (behavior per requirement), `PropertyTests` (10 invariant properties over seeded random input), `GoldenTests` (fixed scenarios that catch unintended score drift), `PerformanceTests` (benchmark over 500 candidates / 5,000 history records), `TestSupport` (fake-data generation). |
| `.kiro/specs/suggestion-engine-library/` | The spec that drove the current code: `requirements.md` (EARS-style requirements), `design.md` (API, algorithm, the reasoning behind each decision), `tasks.md` (implementation plan, checked off as complete). |
| `.kiro/steering/` | These three files: product context, repo structure, tech/commands — loaded into every Kiro session working in this repo. |
| `.github/workflows/ci.yml` | `swift build` + `swift test` on `macos-latest`, run on `push`/`pull_request` to `main`. |
| `README.md` | SPM installation, a usage example for each suggestion kind, the signal/weight table, privacy commitments, measured performance. |
| `CONTRIBUTING.md` | In/out of scope, ground rules (only `Foundation`, no I/O, deterministic, protect the input-type allow-list), pull request process. |
| `SECURITY.md` | How to report a vulnerability. |
| `CHANGELOG.md` | Follows [Keep a Changelog](https://keepachangelog.com) and semver — every scoring-formula change must be recorded here with a reason. |
| `CheckInDemo/`, `StudyBuddyFinder/` | Two standalone example apps, each its own Swift package depending on this one by relative path, showing the engine reused unmodified across two unrelated domains (see each folder's own `README`/source). |

## Where to look, by task

- **Adding or changing a scoring signal** (venue or person): change the input type in
  `Public/VenueTypes.swift`/`PersonTypes.swift` if a new field is needed (through the allow-list,
  see `CONTRIBUTING.md`), add a weight/constant to `Public/Configuration.swift`, normalize the
  signal in `Internal/VenueScorer.swift`/`PersonScorer.swift`, then update the signal table in
  `README.md` and `.kiro/specs/suggestion-engine-library/design.md`. Any formula change needs an
  updated `GoldenTests` entry and a `CHANGELOG.md` note (see ground rule 7 in `CONTRIBUTING.md`).
- **Adding a new suggestion reason**: add a case to `SuggestionReason` (`Public/Reason.swift`) — its
  raw value is public API, never rename a shipped case within the same major version.
- **Changing ranking/limit/exclusion behavior**: `Internal/Scoring.swift`.
- **Checking that a change doesn't break an invariant**: run `swift test --filter PropertyTests`
  first — property tests catch a wider class of bugs than unit tests.
