---
inclusion: always
---

# Product: social-connect-lib

`social-connect-lib` (Swift module `SocialConnect`) is a small scoring/ranking library with no
dependency beyond `Foundation`, built for social check-in apps. It ranks two things:

- **Venues** a user is likely to want to check in at right now.
- **People** a user may want to connect with as a friend.

The library is a pure scoring function: it takes data the host app already holds and is allowed to
read, returns a ranked list with machine-readable reasons, and does nothing else — no network, no
disk, no location access, no UI, no machine learning.

## Why the library exists

The "what to suggest" ranking logic was split out of its original host app (a closed-source,
Vietnamese-language check-in app) so that it could:

1. Be tested independently on macOS CI, without that app's Xcode project.
2. Be open-sourced without leaking the host app's branding, backend, or display strings.
3. Force the privacy boundary down to the type level (see
   `.kiro/specs/suggestion-engine-library/requirements.md`, Requirement 4): input types only accept
   already-aggregated numbers (a mutual friend count, a visit count), never a third party's
   identity, contacts, or someone else's private data.

## Design principles that must not be broken

- **Pure and deterministic.** Same input + configuration + clock → same result. Never read
  `Date()` directly; always go through `SuggestionClock`.
- **No I/O.** No network, no files, no `UserDefaults`/Keychain, no logging of user data. The
  calling app owns state (on/off switches, dismissal lists).
- **Rule-based and explainable.** No machine-learning model, no model file. Every suggestion
  carries 1–3 reasons as a stable enum (`nearby`, `mutualFriends`, ...), not an opaque score.
- **A missing signal is not an error.** An absent signal (for example, no known position yet) only
  lowers the score's confidence — it never excludes a candidate and never makes the function
  error.
- **An allow-list, not a block-list, for sensitive data.** Input types (`VenueCandidate`,
  `PersonCandidate`, ...) only have exactly the fields listed in the spec. A new field could carry
  sensitive data and must go through explicit review — never added silently.

## Related documentation

- [requirements.md](specs/suggestion-engine-library/requirements.md),
  [design.md](specs/suggestion-engine-library/design.md),
  [tasks.md](specs/suggestion-engine-library/tasks.md) — the full spec that drove the current code.
- [README.md](../README.md) (installation, usage examples), [CONTRIBUTING.md](../CONTRIBUTING.md)
  (contribution rules, the input-type allow-list), [CHANGELOG.md](../CHANGELOG.md) (history,
  following semver).
