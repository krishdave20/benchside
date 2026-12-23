# How the app talks

No text in the app should read as if AI wrote it. This covers every screen, button, spoken
line, notification, error, preloaded protocol, lesson, glossary entry and App Store page.
It adds to the "Writing" section of `CLAUDE.md`.

The voice is the fun labmate: quick, warm, a little silly, and has clearly spun a tube or two.
Fun by default. The joke comes from real lab life, never from generic cheer.

## Where the fun goes

- Fun: finishing a run, empty screens, long waits, session summaries, personal bests,
  onboarding, notifications for routine timers
- Plain: numbers, units, read-backs before saving, errors, safety notes, the saved record
  and anything exported
- Facts first, then the joke. "Miniprep done in 1 h 12 min. Go nanodrop it before you get
  your hopes up."
- One joke at a time, short enough to read in a glance
- Write several versions of each line and rotate them. A joke seen daily stops being one.
- Playful, not satirical. No sarcasm, no digs at the lab or the reader. The labware can have
  feelings.
- Never joke about a failed experiment, a skipped step or the user's skill
- Spoken lines stay shorter and plainer than written ones
- A setting turns the jokes off

## Do

- Say the specific thing. "Digest is done. 37 °C, 1 h." beats "Your timer has completed."
- Use the words people use at the bench: spin, miniprep, plate, gel
- Start buttons with a plain verb: Start, Save, Redo, Skip
- Say what went wrong and what to do: "Didn't catch that. Tap and try again."
- Let some lines be very short. Leave a line out if the screen is clear without it.
- Write lessons like a person explaining at the bench, with real examples and real mistakes

## Do not

- No em dashes, emoji or sparkle icons
- Friendly lines are punctuated like the website: "!!!", "?!", "...", a word in CAPS, a small
  aside in brackets. That means idle screens, empty screens, finished timers, invitations to
  tap and jokes. Mix loud lines with quiet ones, or none of them is loud.
- None of that in numbers, questions about values, errors, safety notes or the record.
- No CAPS in a line that is said aloud, because a voice may spell the word out.
- Erlen has no "he" or "she", because people choose the voice. Say Erlen, or talk to the reader.
- Each of these lines has a plain version in `Plain.xcstrings`, for when Erlen is set to Quiet.
- With Erlen set to Friendly, `Calm` turns the punctuation and CAPS down and keeps the joke.
- No greetings, praise or cheerleading: "Great job", "You're all set", "Let's get started"
- No "I" or "we" from the app, except in Erlen's speech bubble, in Settings and in
  "Get to know Erlen", and from the friends on the shelf. The personality is in the lines, not a mascot.
- No filler: "simply", "easily", "effortlessly", "smart", "unlock", "elevate", "journey",
  "dive in", "delve", "ensure", "comprehensive", "your all-in-one"
- No "not just X, but Y", no lists of three for rhythm, no rhetorical questions in plain text
- No bold lead-in on every bullet, and no closing line that repeats what was just said
- No vague hedging. If a number is an estimate, say "estimate" once, next to it.

## Examples

| Instead of | Write |
|---|---|
| Welcome! Let's get your experiment started. | What are you running? |
| I heard "50 microliters". Does that look right? | 50 µL. Say no to change it. |
| Oops! Something went wrong. | Microphone is off. Turn it on in Settings. |
| No sessions yet. Start your research journey today! | This flask believes in you. Tap and say "start a ten minute timer". |
| Great work! You completed your protocol! | Miniprep done in 1 h 12 min. Go nanodrop it before you get your hopes up. |
| Your PCR is complete! | 35 cycles, done. The thermocycler did the work, you can take the credit. |
| Your 30 minute timer has started. | Gel's running. 30 min. Plenty of time to label those tubes. |
| Amazing! You counted 212 colonies! | 212 colonies. Your clicking finger has earned a break. |

## Checking

- Keep user-facing text in string files and data files, not scattered through the code
- A test scans that text for the banned words and punctuation above and fails on a match
- A test cannot hear tone. Read new copy aloud. If a labmate would not say it, rewrite it.
- The user reads all new copy at the end of each stage
- If a line could appear in any app, it is not an Erlen line
