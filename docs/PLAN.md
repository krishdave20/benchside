# Erlen: build plan

Working name. A voice-first bench companion for researchers, iOS first, Mac second.
Open source under MIT. Single developer, roughly 8 hours a week.

## What it is

You are at the bench with gloves on and both hands busy. You talk to the app. It runs
the timer, does the math, and writes down what you did. At the end of the session you
export a record.

Voice is the input, a structured session log is the output. Timers and calculators are
things it does during that, not separate apps bolted together.

## What it is not

Not an electronic lab notebook replacement. Universities mandate specific ELNs for
compliance, so a tool that tries to replace theirs loses by default. Erlen captures
at the bench and exports into whatever the lab already uses.

Not a diagnostic tool. Not clinical decision support. No dosing, no patient data.

Not lab management software. No team inventory, equipment booking, roles or PI view. It
helps the person at the bench.

Not a protein viewer or a paper digest. Different moment, different posture. Those stay
out.

## Why native, and why voice is the real work

Apple's Speech framework runs recognition on device. It is free, works offline, and
sends no audio anywhere. The web equivalent is unreliable and generally cloud dependent,
which means a per-minute bill and a privacy problem in a lab. That is the reason to build
native rather than wrap a web app.

Dilution math is trivial, so a calculator is not a contribution. Lab speech recognition
is not trivial. "Fifty mikes of amp at a hundred mikes per mil" transcribes as nonsense
unless the recognizer is biased with domain vocabulary. That vocabulary layer is the
engineering, it is releasable on its own as a Swift package, and it is the part that
decides whether the app feels like magic or like a broken toy.

## Phases at a glance

- Phase 0: the version I use in the lab. Stages 0 to 7.
- Phase 1: the version other people use. App Store release.
- Phase 1.5: optional accounts, friends and protocol sharing.
- Phase 2: a Mac desk companion to the phone, for one person.

Phases 0 and 1 are local only: no network calls, no accounts. `docs/FEATURES.md` has the
details for each feature named below.

## Phase 0: iOS, my lab version

Target: a version a researcher can use for a full bench day without touching a keyboard.

Phase 0 is everything in the sections below, plus:

- Calculators: ligation, primer tools, DNA and RNA concentration, CFU, cell counting,
  transformation efficiency, doubling time, digest setup, agarose gels, recipe scaling
- Saved protocols with an editor, quick add, follow-along mode and edits during a run
- Preloaded common protocols for molecular, microbial culture and cell culture work, with
  cited values
- Lock Screen and Dynamic Island timers
- Bench buddy: plate place keeper, master mix tick-off, "where was I?", prep list, finish
  time, timer clash warning, incubator items and next-day reminders
- Tally counter by voice
- Photos and plate maps in the session log
- The field question at first run, with the core, molecular, microbial culture and cell
  culture toolkits filled in. Other fields can be picked and get the toolkits that exist.
- Fun lines for finished runs, empty screens and waits, with a setting to turn them off
- VoiceOver labels and Dynamic Type on every screen as it is built

Order: get voice, timers and the session log working before the extras in each stage.

### Voice engine

- On-device recognition via `SFSpeechRecognizer` with `requiresOnDeviceRecognition = true`
- Vocabulary biasing through `contextualStrings`, loaded from the lexicon below
- Intent parser: transcript to a typed intent (timer, calculation, note, correction)
- Number and unit normalization: "fifty microliters" to 50 uL, "mikes" to ug or uL by
  context, "mils" to mL, "molar / millimolar / micromolar", "thirty-five cycles"
- Spoken read-back before anything commits, via `AVSpeechSynthesizer`
- Correction flow: "no, make that eighty" edits the last entry

### Lexicon (the differentiator)

A versioned, open data file, not hardcoded strings. Starts with:

- Antibiotics: ampicillin, kanamycin, chloramphenicol, tetracycline, gentamicin,
  spectinomycin, carbenicillin, and their bench shorthands (amp, kan, cam, tet, gent, spec, carb)
- Inducers and substrates: IPTG, X-gal, arabinose, aTc
- Buffers and reagents: Tris, EDTA, TAE, TBE, PBS, SDS, LB, SOC, agarose, glycerol,
  DMSO, DTT, beta-mercaptoethanol
- Enzymes and kits: Taq, Q5, Phusion, DpnI, T4 ligase, Gibson, miniprep, midiprep
- Organisms and strains: E. coli, DH5-alpha, BL21, Top10, MG1655, S. aureus, P. aeruginosa
- Instruments: thermocycler, nanodrop, plate reader, centrifuge, biosafety cabinet, incubator
- Units: uL, mL, L, ug, mg, g, ng, M, mM, uM, nM, OD600, rpm, rcf, g-force
- Protocol verbs: spin, vortex, aliquot, plate, streak, induce, transform, incubate,
  resuspend, denature, anneal, extend, elute, wash

Ships as a separate Swift package so other people can use it and contribute terms.

### Timers

- PCR program timer: denature, anneal, extend, cycle count, final hold. Spoken cycle
  countdown so you can track a run by ear from across the room. Save and reuse programs.
- Generic multi-step protocol timers: miniprep, Western transfer, gel run, induction,
  ligation, restriction digest. User-definable.
- Several timers at once, each named, each announced.
- Scheduling note: iOS kills a running loop when the app is backgrounded. Timers must be
  scheduled as `UNNotificationRequest` objects at start time, with the in-app countdown as
  a display layer over the scheduled notifications. Getting this wrong is the most likely
  way the app silently fails for a real user.

### Calculations, all voice addressable

- C1V1 dilution
- Molarity: mass, moles, volume, with molecular weights for lexicon reagents
- Serial dilution series, with a plate map for where each dilution goes
- Percent solution, w/v and v/v
- rpm to rcf and back, taking rotor radius
- OD600 to approximate cells per mL, and volume to dilute to a target OD
- Working concentration from stock, for the antibiotic presets
- Master mix: per reaction volumes scaled to n reactions plus dead volume

Every calculation writes its inputs and result to the session log, so the record shows
what was actually made, not just the answer.

### Session log and export

- A session is a timestamped list of events: timers started and finished, calculations
  run, spoken notes, corrections
- Tap any entry to edit a misheard word
- Export to markdown, CSV, and PDF
- Storage is SwiftData, local to the device. Phases 0 and 1 make no network calls at all.

## Phase 1: ready for other people

- Protein, staining and imaging, and synthesis toolkits, with their preloaded protocols,
  each checked by someone who works in that field
- New to research mode: short lessons on safety, basic and sterile technique, bench math
  and how research works, plus explained protocols and practice runs
- Growth curve charts, protein standard curves, tags and search across sessions
- Quiet mode, running low list, loose ends, session summaries, personal bests, read-back
  voices
- Full accessibility audit and a tested first-run walkthrough
- Send and open a protocol as a file through the share sheet, no account needed
- App Store release
- Published word error rate on lab terms, with and without the lexicon biasing
- Siri and Apple Watch, if approved. Both are open decisions.

## Phase 1.5: optional accounts and friends

An update after the first App Store release. The app works fully without an account.

- Add friends or labmates by link or QR code
- Send a protocol to a friend, who gets their own copy to edit
- Share personal bests, off by default
- Back up saved protocols and move them to a new phone

Rules:

- Audio, transcripts, session records and photos are never uploaded. A user can still
  export a record themselves.
- Nothing is shared unless the user shares it. No feed, no public profiles, no ads.
- All network code sits in one optional module. Voice, timers, calculators and the session
  log never depend on it.
- Before release: in-app account deletion, ways to report and block, an updated privacy
  statement, and a check of Apple's current rules on accounts and shared content.
- Prefer Sign in with Apple and CloudKit, so there is no server to run. Confirm before
  building. Both need the paid developer account.

## Phase 2: Mac desk companion

The phone is for the bench. The Mac is for the desk, before and after. Still one person's
data, with no team features.

- Mac app from the same SwiftUI codebase
- Write and edit protocols with a keyboard, then send them to the phone
- Review, correct, search and export sessions on a large screen, with photos and plate maps
- Plan plates and master mixes ahead of time
- Freezer and strain positions, with QR labels the phone can scan
- Opens the same protocol files the phone shares

Open decision: how data moves between phone and Mac. Files over AirDrop need no account and
no server. iCloud sync is automatic but uses the network, so it would change the privacy
promise. Start with files.

## Risks

- Wet labs are loud. Biosafety cabinets, fume hoods, and centrifuges run while you work,
  so a wake word will miss some commands and start on others by mistake. It is an optional
  hands-free mode, tested in real lab noise. Keep the large tap-anywhere target and support
  AirPods.
- Voice output matters as much as input. If the app cannot read back what it heard,
  nobody will trust it with a record.
- The Apple Developer Program costs 99 USD a year, and the App Store release needs it.
- Mac App Store apps run sandboxed and cannot shell out to external binaries. Not a
  problem for this app, but it rules out ever folding a genomics pipeline into it.
- Swift is new to me. The plan assumes code review in a language I am learning, so the
  test suite carries more weight than usual.

## Validation

Regular lab testing comes later, so phase 0 is validated two ways at first:

1. Unit tests on the parser and the calculators, with a fixture set of spoken phrases
   and their expected intents. This is where correctness lives.
2. Recognition accuracy measured against recorded phrases read aloud, with and without
   the lexicon biasing, reported as word error rate on lab terms. That number is the
   claim worth publishing.

## Open questions

- Trademarks. The name Erlen, short for Erlenmeyer, was chosen on 22 December 2026. The US
  App Store had no app called that. Trademarks have not been checked.
- Whether the lexicon package should be its own repo under germlens from day one.
