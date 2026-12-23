# Erlen

A voice-first bench companion for researchers. You talk, it runs the timer, does the
math, and writes down what you did.

Status: early, and not yet tried on a real iPhone. The rest of this page describes where it
is headed. So far:

- Works: say or type a calculation, hear or see it read back, and get the result with its
  inputs, formula and warnings. Dilutions, molarity, percent solutions, agarose gels,
  antibiotics, OD600 and more.
- Partly built: timers. The logic is there, the screens and alerts are not.
- Under way: saved protocols. The library, adding from text, the editor, following one step by
  step, repeating a past run and planning several into one day are built. Voice for them, and
  sharing them, are not.
- Not started: the session record and export.

Check every number before you use it. Some defaults are estimates.

## Why

At the bench your hands are busy and often gloved. Dilution math, protocol timers, and
notes all happen on a phone you should not be touching, or they do not happen at all and
get reconstructed from memory hours later.

Erlen listens, confirms what it heard out loud, and keeps a timestamped record of the
session that exports to markdown, CSV, or PDF.

## Privacy

Speech recognition runs on the device. The app makes no network calls.
An account is optional and stays on the phone: no sign-in, no email and no password.
Your session data stays on your phone until you export it.

## Scope

Erlen is a research and teaching tool. It does not give clinical, diagnostic, or
dosing guidance.

It captures at the bench and exports into whatever electronic lab notebook your lab
already uses. It does not try to replace one.

## Building it

Needs Xcode with Swift 6. The app targets iOS 17. It has one outside dependency, ONNX Runtime (MIT, by
Microsoft), for its natural voices. The voices
(Kokoro-82M, Apache-2.0, about 89 MB) are too large for git. Get both once, before opening the project:

```bash
sh Benchside/Core/SpeechRuntime/fetch-runtime.sh
sh Tools/fetch-voices.sh
```

Then open
`Benchside.xcodeproj` and run the `Benchside` scheme (Benchside was the first name). Cmd-U runs the app tests. The lexicon
has its own:

```bash
cd Benchside/Core/Lexicon && swift test
```

## License

MIT.
