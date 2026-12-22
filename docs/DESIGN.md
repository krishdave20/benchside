# Design direction

Academic, fun and a bit cartoony, on top of an app that still works like an Apple app. This
adds detail to the "Design" section of `CLAUDE.md`. Text follows `docs/COPY.md`.

## The look: an illustrated lab notebook

Think of a good textbook figure redrawn by the funniest person in the lab.

- Light mode is a notebook page: paper, faint grid, dark ink. Dark mode is a chalkboard:
  deep board color, chalk lines. Both follow the system setting, and both get equal care.
- Labware is drawn as cartoons: tubes, flasks, plates, pipettes, gels, the centrifuge.
  Thick, slightly uneven outlines, flat fills, rounded shapes. They can have faces and
  moods. They never speak, and they have no names.
- The academic part is the page furniture: figure captions, margin notes, ruled lines,
  labeled axes, brackets and callouts. Use it where it says something true about the data.
- Titles in the system serif, numbers and buttons in the system rounded face with
  monospaced digits, body text in the standard face. No font files.
- The art reacts to what is happening: a tube fills as a timer runs, a flask leans in while
  listening. It must never cover, delay or compete with a number.
- One set of ink, paper and highlighter colors, defined in one place
- Draw the art in SwiftUI or as original vector assets. No stock art, no emoji, nothing
  copied from another app.
- Navigation, sheets, lists, text fields and gestures stay standard iOS

Not this: a plain gray settings-style list, a generic gradient, or a children's game.

## Reference: Flighty

The user loves Flighty, the flight tracking app. Learn from how it works. Do not copy its
layouts, artwork, icons, colors or wording. It is a reference for the look and the
glanceable screens only. The voice is benchside's own, in `docs/COPY.md`.

What to take from it:

- One look answers the main question. For a flight it is "am I on time?". For a run it is
  "what step am I on, how long is left, what is next?".
- The most important number is the largest thing on the screen
- A lot of data, kept calm by alignment, spacing and a clear order of importance
- The screen changes with the moment: before a run it shows prep, during a run the current
  step, after a run the record
- The Lock Screen and Dynamic Island are treated as main screens, not extras
- A finished record worth looking back at
- It looks like Apple could have made it. Standard iOS type, controls and materials, with
  the personality in the data. For benchside the drawn labware adds to that.

## Main screens

- Running: current step in large type, countdown larger still, next step under it, and a
  thin line of progress through the whole run with step times marked
- Several timers: one row each, soonest first, with name, time left and end time
- PCR: temperature steps drawn as a profile, with the current position marked
- Plate: the wells, with the next one clearly marked and filled ones dimmed
- Past session: a timeline of the day, then the details
- Lock Screen: step name, countdown, end time. Nothing else.

## Checks

- Readable from about a meter away, since the phone sits on the bench
- Works in bright light and in a dark room
- Status uses a word or symbol as well as color
- Still clear at the largest text sizes, even if that means showing less
- Motion explains a change or shows what the app is doing. Small character moments are fine
  when nothing is waiting on the user. Reduce Motion gets a still version.
