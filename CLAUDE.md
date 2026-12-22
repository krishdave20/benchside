# benchside

Bench companion for researchers, by touch or by voice. iOS first, Mac second. MIT licensed.

## Who is building this

A solo developer who writes Python and ML well and is new to Swift. Explain Swift-specific
choices briefly when they are not obvious. Do not assume familiarity with SwiftUI
lifecycle, Combine, or Swift concurrency idioms.

## Non-negotiables

- Phases 0 and 1 make zero network calls. No analytics, no crash reporting, no remote config.
  If a dependency needs the network, do not add it.
- Speech recognition is on device only: `requiresOnDeviceRecognition = true`. Never fall
  back to server recognition, even if accuracy is worse.
- No accounts, no sync, no backend in phases 0 and 1.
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
- `BenchsideWidgets` is a widget extension target, added in stage 5. It holds the Live
  Activity views for the Lock Screen and Dynamic Island. It has no timer logic and makes no
  network calls, including push updates. The app and the extension share only the small
  activity data type they both need. Scheduled notifications remain the source of the alert.

Dependencies flow one way: Features depend on Core, Core never depends on Features.

`docs/PLAN.md` sets the phases. `docs/FEATURES.md` has the detailed feature list for stages
1 to 7.

## Design

Details and the main screens are in `docs/DESIGN.md`.

- Follow Apple's Human Interface Guidelines. Use standard SwiftUI components and navigation
  before building custom ones.
- Use system text styles with Dynamic Type, semantic system colors and SF Symbols. Support
  light and dark mode.
- Let bars and controls take the current system appearance. Anything newer than iOS 17 goes
  behind an availability check with a plain iOS 17 fallback.
- Use system haptics and standard animations. Respect Reduce Motion.
- The listen target is the one deliberate exception: much larger than a normal control,
  because it is used with gloves.
- The look is an illustrated lab notebook in light mode and a chalkboard in dark mode, with
  cartoon labware. The data still comes first. Use
  monospaced digits for timers and results. Put a space between number and unit, use µL and
  µg on screen, and set species names in italics. VoiceOver and speech use full unit names.
- Show a calculation like a lab record: inputs, formula, result, and a label on estimates.
- One restrained accent color. Color is never the only signal.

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

All text in the app follows `docs/COPY.md`.

UI copy is terse because it is read with gloves on and sometimes heard rather than read.

## Workflow

- Work in stages. Finish and test one stage before starting the next.
- Stop and ask before adding a dependency, changing the architecture above, or doing
  anything that touches the network.
- Commit at the end of each stage with a message saying what changed.
