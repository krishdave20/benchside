# Claude Code kickoff prompt

Paste this as the first message in Claude Code, from the repo root.

---

Read CLAUDE.md and docs/PLAN.md first. They define the architecture, the
non-negotiables, and the writing style. Follow them.

You are building phase 1 of benchside: a voice-first bench companion for lab researchers.
iOS, local only, no accounts, no network calls. I write Python and ML well and I am new
to Swift, so explain Swift-specific choices briefly when they are not obvious, and tell
me when I need to do something in Xcode that you cannot do from the command line.

Build it in the stages below. Finish and test each stage before starting the next. At the
end of each stage, commit, then stop and give me a short summary of what works, what you
could not verify without a device, and what I should check myself. Do not jump ahead.

## Stage 0: project setup

Create the Xcode project and Swift package structure described in CLAUDE.md. iOS 17 or
later so SwiftData is available. Set up the test target. Confirm the project builds and
the empty test suite runs. Tell me exactly which steps I have to click through in Xcode.

## Stage 1: the lexicon package

Build `Benchside/Core/Lexicon` as a standalone Swift package with no app dependencies.

- Model a `Term` with its canonical form, spoken variants, category, and optional
  molecular weight.
- Load terms from a versioned JSON data file, not hardcoded arrays.
- Seed it with the vocabulary listed in docs/PLAN.md under "Lexicon". Include the bench
  shorthands (amp, kan, cam, tet, gent, spec, carb) and the sloppy spoken units ("mikes",
  "mils").
- Provide lookup by spoken variant, and a flat list of strings suitable for passing to
  `SFSpeechRecognitionRequest.contextualStrings`.
- Molecular weights: include them only for reagents where you are confident, cite the
  source in a comment, and leave the field nil rather than guessing. A wrong molecular
  weight produces a wrong solution at the bench.
- Tests: lookup by every spoken variant, case and punctuation insensitivity, no duplicate
  canonical forms.

## Stage 2: units and the calculators

Before any voice work, build the math with typed units so unit confusion is impossible.

- Types for volume, mass, concentration, molar concentration, time, speed, and
  centrifugal force. Conversions between scales within each dimension.
- Calculators, each a pure function with typed inputs and outputs:
  - C1V1 dilution
  - Molarity: mass, moles, volume, concentration, any one from the others
  - Serial dilution series, returning the volumes and a plate map
  - Percent solution, w/v and v/v
  - rpm to rcf and back, given rotor radius
  - OD600 to approximate cells per mL, and volume needed to reach a target OD
  - Working concentration from a stock, for lexicon reagents
  - Master mix: per-reaction volumes scaled to n reactions plus dead volume
- For OD600 to cells per mL, make the conversion factor an explicit, labeled, adjustable
  parameter with a sensible default for E. coli, and say in the UI that it is an estimate.
  Do not present it as exact.
- Tests: a hand-checked worked example per calculator, plus unit edge cases, plus
  division-by-zero and negative-input handling.

## Stage 3: the intent parser

Turn a transcript string into a typed `Intent`. Pure functions, no frameworks, no I/O.

Intent cases to support:

- `.startTimer(TimerProgram)` including PCR programs: "ninety-five for fifteen seconds,
  sixty for thirty, seventy-two for one minute, thirty-five cycles"
- `.startNamedTimer(name:duration:)`: "start a ten minute timer for the digest"
- `.calculate(CalculationRequest)`: "how much hundred-x amp for ten mils"
- `.note(String)`: "note, colonies looked small on plate three"
- `.correct(String)`: "no, make that eighty microliters"
- `.unrecognized(String)`

Also build:

- Number word parsing, including decimals and ranges ("ninety-five point five",
  "thirty-five cycles")
- Unit normalization using the lexicon, with context deciding whether "mikes" means
  micrograms or microliters
- A confidence value, so the UI can ask rather than guess when the parse is weak

Tests: build `BenchsideTests/Fixtures/phrases.json` with at least 80 spoken phrases paired
with expected intents, covering every intent case, sloppy phrasing, and phrases that
should come back `.unrecognized`. Write these fixtures before the parser.

## Stage 4: voice capture

- `SFSpeechRecognizer` with `requiresOnDeviceRecognition = true`, biased with the
  lexicon's contextual strings. Never fall back to server recognition.
- Microphone and speech permission flow with clear copy explaining that nothing leaves
  the device.
- A large tap-anywhere listen target, usable with gloves. No wake word: labs are loud.
- Spoken read-back of the parsed intent through `AVSpeechSynthesizer` before anything
  commits, with a short window to say "no" or tap to cancel.
- Graceful handling of no speech, permission denied, and on-device model unavailable.

## Stage 5: timers

- PCR program timer with cycle countdown, spoken cycle announcements, and saved reusable
  programs.
- Generic multi-step protocol timers, user-definable.
- Several concurrent named timers.
- Important: schedule every timer as `UNNotificationRequest` objects at start time and
  treat the in-app countdown as a display layer over those scheduled notifications. Do not
  rely on a running loop or a `Timer`, because iOS suspends the app when backgrounded and
  the timer will silently not fire. Configure the audio session so spoken announcements
  work with the screen locked. Tell me how to test this on a real device, since the
  simulator does not reproduce background suspension faithfully.

## Stage 6: session log and export

- A `Session` is a timestamped list of `LogEntry` values: timers started and finished,
  calculations with their inputs and results, notes, corrections.
- Persist with SwiftData. Models stay persistence-agnostic.
- Tap any entry to edit a misheard word.
- Export to markdown, CSV, and PDF via the share sheet.
- Calculations log their inputs, not just their answers, so the record shows what was
  actually made.

## Stage 7: polish before I show anyone

- About screen stating this is a research and teaching tool, not clinical or diagnostic.
- Accessibility: VoiceOver labels, Dynamic Type, and a check that the listen target meets
  the minimum touch size.
- A first-run walkthrough of three things: how to start listening, how to correct a
  mistake, how to export.
- Empty states that tell a new user what to say.

## When you are blocked

Stop and ask rather than guessing, for:

- Any molecular weight, buffer recipe, or biological constant you are not confident about.
  Leave it nil and ask.
- Any new dependency.
- Anything that touches the network.
- Any change to the architecture in CLAUDE.md.

Start with stage 0.
