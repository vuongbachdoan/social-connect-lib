---
inclusion: always
---

# Tech and testing

## Stack

- Swift 5 language mode, importing only `Foundation`. No third-party dependency, no UIKit/
  SwiftUI/CoreLocation/Combine — the library must build and test on plain macOS, with no
  consuming app's Xcode project required.
- Platforms: iOS 16+ and macOS 13+ (declared in `Package.swift`).
- Swift Package Manager is the only build/test/distribution tool. There is no `.xcodeproj` in
  this repo.

## Commands

| Task | Command |
| --- | --- |
| Build | `swift build` |
| Run all tests | `swift test` |
| Property tests only | `swift test --filter PropertyTests` |
| Benchmark only | `swift test --filter PerformanceTests` |

CI (`.github/workflows/ci.yml`) runs `swift build` then `swift test` on `macos-latest`, only when
a `push`/`pull_request` targets `main`, since every run spends macOS CI minutes.

## Testing principles

- **Synthetic, seeded data only.** Never commit real user data, production screenshots, or real
  names. `TestSupport.swift` generates fake candidates/history with a seeded generator, so a
  failing property test can be replayed.
- **Four test layers, each catching a different class of bug:**
  1. *Unit* — behavior per requirement clause (for example, "a user with no history still gets a
     list").
  2. *Property* — 10 invariants (range, determinism, ordering, limit, exclusion, monotonic in
     distance, missing signal never errors, reason count, bad data never crashes, switch off)
     checked over randomly generated input.
  3. *Golden* — a handful of fixed scenarios that catch unintended score drift when a formula
     changes.
  4. *Performance* — a benchmark over 500 candidates / 5,000 history records, targeting under
     50 ms.
- **Measure before trusting.** The performance numbers in the README were measured on a Mac;
  re-measure on the lowest-end iOS device a consuming app supports before relying on them there.

## Release

- Semantic versioning, history in `CHANGELOG.md` in Keep a Changelog format.
- A release tag is created via a GitHub Release (not a local `git tag`, if the build machine has
  no GPG secret key to sign a tag with).
- Before pushing to a public remote: scan `git log -p` and the file tree for keys, configuration
  details, internal domain names, or paths into any consuming app's source (see
  `.kiro/specs/suggestion-engine-library/requirements.md`, Requirement 8.5).

## Example apps

`CheckInDemo/` and `StudyBuddyFinder/` are each their own Swift package (own `Package.swift`,
depending on this one by relative path `../`). They are not part of the `SocialConnect` library
target or its test suite — build/run them from inside their own folder:

```
cd CheckInDemo && swift run
cd StudyBuddyFinder && swift run
```
