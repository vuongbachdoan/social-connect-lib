# Changelog

All notable changes are documented here. The format follows [Keep a Changelog](https://keepachangelog.com)
and the project follows [Semantic Versioning](https://semver.org).

## [Unreleased]

### Added
- `SuggestionEngine` with `suggestVenues` and `suggestPeople`.
- Venue signals: distance, map membership, own visit count, time of day and day kind, friends who
  visited, app-wide popularity, plus a repeat-visit penalty or exclusion.
- Person signals: mutual friends, shared plans and their recency, plus exclusion lists.
- Machine-readable reasons with optional counts.
- `SuggestionConfiguration` with validation, and per-kind switches.
- `VenueContext.coordinate` is optional. Without a position the distance signal and radius filter are skipped.
- Replaceable `SuggestionClock`, with `SystemClock` and `FixedClock`.
