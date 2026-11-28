# Requirements — check-in venue and friend-suggestion library

> Status: **draft, pending approval**. Decided: MIT license, dedicated GitHub repo
> `vuongbachdoan/social-connect-lib`, a new RPC is added, both suggestion kinds ship in the first
> version, the friend-discoverability switch defaults to off. Open questions are listed at the end.

## Overview

A check-in app splits its suggestion logic into an open-source Swift library named
`social-connect-lib` (module `SocialConnect`), independent of the app itself. The library takes
data the app has already been authorized to read, returns a ranked list of suggestions with
machine-readable reasons, and knows nothing about the app's backend, UI or brand. The app uses the
library for two things: suggesting venues to check in at, and suggesting people to befriend. The
goal is for users to check in faster and find the right friends without typing anything in by
hand.

The library does not replace the host app's existing arrival-based suggestions (its
`VenueArrivalMonitor` and `nearby_arrival_candidates` RPC, documented in the consuming app's own
`docs/VENUE_ARRIVAL_SUGGESTIONS.md`). That part still decides *when* to prompt. The library only
answers *what* to suggest once the app already has a list of candidates.

## Assumptions

These assumptions drive every requirement below. If one turns out to be wrong, the requirement it
drives must be rewritten.

1. The library is a Swift Package (SPM), written in plain Swift, with no dependency on UIKit,
   SwiftUI, CoreLocation, or networking. This lets it be tested on macOS CI.
2. The library runs on-device, computing over data the app passes in. It never calls a server,
   never writes to disk, and never sends telemetry.
3. The library lives in a new folder of the host app's own repo, as its own independent git repo
   (its own `.git`), pushed to GitHub. The host app's repo does not track this folder's contents.
   Only this folder is public.
4. The open-source license is MIT, in a `LICENSE` file at the folder root. The copyright holder
   matches the host app repo's existing `LICENSE`. The host app's own root `LICENSE` (all rights
   reserved) stays unchanged and does not apply to the library.
5. The library's GitHub repo is `vuongbachdoan/social-connect-lib`, under a personal account (not
   an organization), initially private. It later turns public once the repo owner decides to —
   that decision is outside this spec.
6. The rest of the host app stays closed: the app itself, its data-adapter layer, display strings,
   backend, website, and weight values tuned against real data.
7. The first version does not use contacts, phone numbers, or data from outside the app.
8. The first version uses weighted rule-based scoring, not a machine-learning model.

## Terminology

- A **candidate** is a venue or person the app passes in for the library to rank.
- The **context** is the position, time, time zone and language of a suggestion request.
- A **signal** is a named piece of information the library uses to score, for example a mutual
  friend count or a recent check-in count.
- A **reason** is a machine-readable code explaining why a candidate was suggested. The app is
  responsible for translating it into display text.
- A **data source** is the protocol the app implements to supply candidates and signals to the
  library.

## Requirement 1. Library/app boundary

**Developers want to use the library without pulling in the host app's code or secrets.**

1. The library must not import the host app's UIKit, SwiftUI, CoreLocation, Combine, Supabase,
   MapLibre or Sentry. Coordinates are passed in as the library's own value type.
2. The library must not contain the host app's domain names, API keys, project identifiers,
   display text, or assets.
3. The library must not open network connections, write files, write to `UserDefaults` or
   Keychain, or send telemetry.
4. The app must feed data in through a data source or function parameter. The library must not
   read the app's own singletons.
5. The library must build and run its tests via `swift test` on macOS, without the host app's
   Xcode project.

## Requirement 2. Check-in venue suggestions

**Users want to see which venues are the best fit to check in at right now.**

1. When the app requests venue suggestions with a context and a list of candidates, the library
   must return a list ranked descending by score, capped at the count the app requested (default 5).
2. Each suggestion must include a candidate id, a score between 0 and 1, and at least one reason.
3. The library must score from the following signals, when the app supplies them: distance to the
   candidate, whether the venue is already on the user's personal map, how many times the user has
   checked in there, time since the last check-in, how well the time of day and weekday/weekend
   match the user's check-in history, how many friends have checked in there, and app-wide
   popularity.
4. A missing signal must not error. The library must score with whichever signals remain.
5. When the user has no check-in history, the library must rank using only distance, personal-map
   membership, and popularity. The returned list must still carry reasons.
6. A candidate beyond the configured maximum radius must be excluded. A candidate the app marks as
   dismissed within the cooldown window must be excluded.
7. A venue just checked in at within the anti-repeat window (default 4 hours) must have its score
   reduced by a configured factor, or be excluded, depending on configuration.
8. When the caller supplies no current position, the library must drop the distance signal and the
   radius filter, and rank using the remaining signals. A venue with no signal left to explain it
   must be excluded.

## Requirement 3. Friend suggestions

**Users want to find people they know without typing a username or scanning a code.**

1. When the app requests friend suggestions with a list of candidates and signals, the library
   must return a ranked list, each entry carrying a candidate id, a score between 0 and 1, and a
   reason.
2. The library must score from the following signals, when the app supplies them: mutual friend
   count, number of plans the two people both took part in, and the most recent time the two took
   part in a shared plan together. The first version does not use shared venues, because a
   not-yet-friend's personal map and check-ins may not be read (see Requirements 4 and 9).
3. The library must never return the user themselves, an existing friend, someone with a pending
   request, or someone blocked. The app passes these groups in via an exclusion parameter, and the
   library must apply them even when such a candidate is still present in the input list.
4. When a user dismisses a suggestion, the app must pass that id back in via the exclusion
   parameter on later calls. The library must not persist dismissal state itself.
5. A friend suggestion's reason may only state the kind of signal and an aggregate count, for
   example "3 mutual friends." A reason must never carry a third party's identity.
6. The library must reject contact-list or phone-number signals in the first version. The signal
   type must have no field for them at all.

## Requirement 4. Privacy and safety

**Users want suggestions that never leak information they or someone else kept private.**

1. The library must not accept or process a signal derived from another person's check-in marked
   with a private audience. The app's data source is responsible for filtering this out, and the
   library must document this constraint clearly in its API.
2. Every signal must carry a scope label (`self`, `friends`, `aggregate`). A suggestion made to
   someone else may only use an `aggregate` signal, or a `friends` signal when the two people are
   already friends.
3. App-wide popularity must arrive as an aggregate number. The library must never receive the list
   of users behind that number.
4. The output must never let a viewer infer that a specific person was at a specific venue, if
   that person did not share that with the viewer.
5. A user only appears in someone else's friend suggestions after opting in through a switch that
   defaults to off. That switch is enforced by the app/server side; the library only needs to
   respect whichever candidate list the app passes in.
6. The library must have a configuration switch to turn off each suggestion kind. When off, the
   suggestion function must return an empty list without reading any candidates.
7. The library must not store or retain candidate data after a suggestion call returns.

## Requirement 5. Explainable and controllable

**Developers and users want to know why an item was suggested.**

1. The library must return reasons as a stable enum with fixed raw values, for example `nearby`,
   `onYourMap`, `visitedOften`, `usualTimeOfDay`, `friendsVisited`, `popular`, `mutualFriends`,
   `sharedPlans`.
2. The library must order reasons by descending contribution to the score, capped at 3 per
   suggestion.
3. The library must let the app configure each signal's weight and the relevant thresholds
   (radius, cooldown, counts). Default values must live in code and in documentation.
4. Given the same input and configuration, the result must be identical. When two candidates tie on
   score, the library must order them by ascending candidate id.
5. The current time must arrive through a replaceable clock source, never read directly as
   `Date()` inside the scoring logic.

## Requirement 6. Performance and robustness

**A suggestion must be fast enough to run when the check-in screen opens, and must never crash
the app on bad data.**

1. With 500 candidates and 5,000 history records, one suggestion call must complete in under 50 ms
   on the host app's lowest-supported iPhone, measured by a benchmark in the repo.
2. The library must skip and count candidates with invalid coordinates (NaN, infinite, or out of
   range), negative counts, or a missing id. It must never crash on such data.
3. The suggestion functions must be safe to call concurrently from multiple threads. Public types
   must be marked `Sendable` where appropriate.
4. The library must support Swift language mode 5 and iOS 16.0 and above.

## Requirement 7. Integration into a consuming app

Out of scope for this library — see the consuming app's own spec. The library only commits to the
boundary in Requirement 1, so that integrating it never pulls in the app's code or secrets.

## Requirement 8. Open-source project

**Outside contributors want to understand, build, and contribute without needing access to any
consuming app's repo.**

1. The library folder must have its own MIT `LICENSE` at its root, and a `README` describing its
   goal, SPM installation, usage examples, and its privacy commitments.
2. The library must have `CONTRIBUTING`, `SECURITY` and `CHANGELOG` files, and follow semantic
   versioning.
3. The library's tests must use self-generated synthetic data. The library's repo must never
   contain real user data, production screenshots, or real names.
4. The library must have CI that runs `swift build` and `swift test` on macOS.
5. Before pushing to GitHub, the git history and folder contents must be scanned to confirm there
   are no keys, configuration plists, internal domain names, or paths into any consuming app's
   code. The folder has its own git repo, so the consuming app's history must not follow it.
6. The consuming app's repo must exclude the library folder from version control (for example via
   `.gitignore`), so the library's code does not live in two repos at once.
7. The consuming app must reference the library as a local package during development. Once the
   library has a first release on GitHub, the app must switch to an exact-version reference.

## Requirement 9. Server-side friend signals

Out of scope for this library — belongs to a consuming app's own backend. The library only
receives already-aggregated numbers via `PersonCandidate` and knows nothing about where they came
from.

## Out of scope

- Machine-learning models, server-side training, and embedding-based personalized suggestions.
- Syncing contacts, phone numbers, or importing friends from another social network.
- Friend suggestions based on shared venues, since that data cannot be read between people who
  aren't yet friends.
- Avatars in friend suggestions.
- Background arrival-based suggestions (belongs to a consuming app, not this library).

## Open questions

1. **Performance target.** The 50 ms / 500-candidate goal is measured by the benchmark in the repo
   and adjusted if needed.
2. **How sparse friend suggestions will be.** Because the visibility switch defaults to off, very
   few accounts are initially eligible to appear, so the friend-suggestion list may often be empty.
   This is an accepted, deliberate privacy trade-off.
