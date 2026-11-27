# Contributing

Thanks for helping. This is a small library with a narrow scope, so changes that keep it small are
the easiest to merge.

## Scope

In scope: scoring, ranking, explanation, configuration, and the types that feed them.

Out of scope: networking, persistence, location access, UI, analytics, machine-learning models, and
anything that reads contacts or other sensitive data on the device.

## Setup

```
swift build
swift test
```

Requires a Swift 5.9+ toolchain. The package builds in Swift 5 language mode on iOS 16+ and macOS 13+.

## Ground rules

1. **Import only `Foundation`.** No third-party dependencies.
2. **No I/O.** No files, `UserDefaults`, Keychain, network, or logging of user data.
3. **Stay deterministic.** Read time only through `SuggestionClock`. Break ties by `SuggestionID`.
   Do not depend on dictionary or set iteration order.
4. **Protect the privacy contract.** Input types are an allow-list. Do not add a field that could carry
   contacts, phone numbers, identities of third parties, or another person's private data. A test lists
   the allowed fields; changing it needs a maintainer's explicit approval and a note in the pull request
   explaining the privacy impact.
5. **Synthetic test data only.** Generate it in code with a seeded generator. Do not commit real names,
   real venues, coordinates tied to a real person, or exports from a production system.
6. **Raw values of `SuggestionReason` are public API.** Do not rename them within a major version.
7. **Changing a default weight or formula changes scores.** Update the golden tests in the same pull
   request and say why in the description.

## Pull requests

- Add or update tests with the change. Property tests take a seed, so failures can be replayed.
- Run `swift test` before opening the pull request.
- Update `CHANGELOG.md` under "Unreleased".
- Keep unrelated refactors out of the same pull request.

## Versioning

[Semantic Versioning](https://semver.org). Removing or renaming public API, changing a reason's raw
value, or changing the meaning of an input is a major change.
