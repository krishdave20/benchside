# Design direction

Apple native, scientific, and readable at a glance. This adds detail to the "Design"
section of `CLAUDE.md`. Text follows `docs/COPY.md`.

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
  the personality in the data. For benchside that means the numbers, timelines and plate
  maps.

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
- Motion explains a change, such as one step moving to the next. None for decoration.
