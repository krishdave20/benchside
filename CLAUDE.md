# benchside

Voice-first bench companion for researchers. iOS first, Mac second. MIT licensed.

## Who is building this

A solo developer who writes Python and ML well and is new to Swift. Explain Swift-specific
choices briefly when they are not obvious. Do not assume familiarity with SwiftUI
lifecycle, Combine, or Swift concurrency idioms.

## Non-negotiables

- Phase 1 makes zero network calls. No analytics, no crash reporting, no remote config.
  If a dependency needs the network, do not add it.
- Speech recognition is on device only: `requiresOnDeviceRecognition = true`. Never fall
  back to server recognition, even if accuracy is worse.
- No accounts, no sync, no backend in phase 1.
- Nothing in this app gives clinical, diagnostic, or dosing guidance. No patient data.
- The app is a research and teaching tool. Say so in the About screen.

## Architecture

- `Benchside/Core/Lexicon` is a standalone Swift package. It holds the lab vocabulary as
  versioned data files plus lookup code. No UIKit, no SwiftUI, no app imports. It must
  compile and test on its own so it can be released separately.
- `Benchside/Core/Parsing` turns a transcript string into a typed `Intent`. Pure functions,
  no I/O, no framework dependencies. This is the most heavily tested code in the repo.
- `Benchside/Core/Models` holds domain types: `Session`, `LogEntry`, `TimerProgram`,
  `Calculation`, `Reagent`.
- `Benchside/Core/Storage` is SwiftData persistence. Models above stay persistence-agnostic.
- `Benchside/Features/*` holds SwiftUI views and view models, one folder per feature.
- `Benchside/App` holds the app entry point and navigation.

Dependencies flow one way: Features depend on Core, Core never depends on Features.

## Testing

- Every parser rule gets a test. Fixtures live in `BenchsideTests/Fixtures/phrases.json`
  as pairs of spoken phrase and expected intent.
- Every calculator gets tests including unit edge cases and at least one worked example
  checked by hand against a textbook or protocol.
- Write the test before the implementation for anything in Core.
- Run tests before saying a task is done.

## Style

- Swift API Design Guidelines naming.
- No force unwraps outside tests.
- Units are types, not Doubles with a comment. A volume is a `Volume`, not a `Double` the
  caller hopes is microliters. Unit confusion is the bug class most likely to make this
  app give a wrong answer at the bench.
- Prefer small files. If a file passes about 300 lines, split it.

## Writing (README, docs, UI copy, commit messages)

Plain, direct prose. Short varied sentences, active voice. No em dashes. No hype words.
No "powerful", "seamless", "revolutionary", "robust", "crucial", "key", "leverage",
"showcase", "underscore". Sentence case headings. Straight quotes. Do not pad commit
messages; say what changed.

UI copy is terse because it is read with gloves on and sometimes heard rather than read.

## Workflow

- Work in stages. Finish and test one stage before starting the next.
- Stop and ask before adding a dependency, changing the architecture above, or doing
  anything that touches the network.
- Commit at the end of each stage with a message saying what changed.
