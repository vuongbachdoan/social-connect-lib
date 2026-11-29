# Changelog

All notable changes are documented here. The format follows [Keep a Changelog](https://keepachangelog.com)
and the project follows [Semantic Versioning](https://semver.org).

## [Unreleased]

### Added
- `VenueArrivalPolicy` evaluates region entries and foreground location samples for nearby check-in reminders.
- `SuggestionEngine` with `suggestVenues` and `suggestPeople`.
- Venue signals: distance, map membership, own visit count, time of day and day kind, friends who
  visited, app-wide popularity, plus a repeat-visit penalty or exclusion.
- Person signals: mutual friends, shared plans and their recency, plus exclusion lists.
- Machine-readable reasons with optional counts.
- `SuggestionConfiguration` with validation, and per-kind switches.
- `VenueContext.coordinate` is optional. Without a position the distance signal and radius filter are skipped.
- Replaceable `SuggestionClock`, with `SystemClock` and `FixedClock`.
- `VisitRecord.dwellDuration`: a passively-detected presence shorter than
  `SuggestionConfiguration.goldenDwellThreshold` (default 5 minutes) is a pass-by, not a visit, after
  the stay-point detection literature (Li et al., 2008) and retail dwell-to-intent research. It is
  excluded from both the `visitedOften` and `usualTimeOfDay` signals. A record with no
  `dwellDuration` (e.g. an explicit check-in) always qualifies, so existing callers are unaffected.

### Changed
- The `visitedOften` signal is now a half-life-decayed sum of qualifying visits
  (`SuggestionConfiguration.visitRecencyHalfLifeDays`, default 30 days) rather than a flat count, so
  recent visits count for more than old ones, matching the existing shared-plan-recency decay. This
  changes venue scores whenever own-visit history is present — see `GoldenTests.testFullSignalVenueScore`.

### Added (repo content, no library behavior change)
- `.kiro/specs/suggestion-engine-library/` and `.kiro/steering/`: the spec-driven requirements,
  design and task plan that produced this library, and project steering docs.
- Two example apps, `CheckInDemo` and `StudyBuddyFinder`, each a standalone Swift package
  depending on this one by relative path, showing the unmodified engine reused across two
  unrelated domains.
