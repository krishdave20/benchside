# Expanded features

The goal is an app that is useful for a full day in the lab and fun to use. This list adds
to `docs/PLAN.md`. It does not replace the stages or loosen any rule in `CLAUDE.md`: no
network, no accounts, on-device speech, no clinical guidance.

`docs/PLAN.md` decides which phase each feature is in. Items for phase 1 are marked
[phase 1] here. Everything else is phase 0.

Each group names the stage it belongs to. Within a stage, build what `docs/PLAN.md` lists
first, then these.

## Never pushy (asked for by the user, 22 December 2026)

This rule covers every feature in this file and wins over anything written below it.

- **The core is small:** timers, calculators, protocols, bench sessions and their record, by touch
  or by voice. Everything else is an extra.
- **Extras are mentioned once.** The first launch has one step to switch on any that appeal, and it
  can be skipped. After that they wait on the Features page in Settings, each with a plain sentence
  and a switch, and are off until the person turns one on. An extra that is off leaves no
  button, empty card or gap anywhere else.
- **No selling.** No pop-ups, tours, badges, red dots, "try this" cards, "new" labels or
  notifications about features. No asking again after a no.
- **Notifications are only for what the person set,** such as a timer or a reminder.
- **Easy to drop.** Turning an extra off takes one tap and keeps what was saved with it.
- **Setup is short and can be skipped.** Fields and extras are never needed to start.
- The opening ritual, before you leave, thaw reminders, Erlen's shelf, games, bingo and the funeral
  are all extras. Where the text below says one is "offered", it means only once it is turned on.

## Where everything lives (asked for by the user, 23 December 2026)

Features are lumped together so the app stays uncluttered. The ideas in this file are abilities of
the few tools below. None gets its own tab, home screen button or settings page unless listed here.

| Place | Tools in it | Ideas that are part of those tools |
|---|---|---|
| **Bench** | Start or end a session, plan my day, calculators, tubes and plates | Opening ritual, before you leave, batch it, "that looks off", pipette picker, bench math, plate map, place keeper, master mix, balance the rotor, counting, read it back, tube labels |
| **Timers** | Timers | Stagger my samples, leaving the bench, clash warning, handoff and shared equipment cards |
| **Protocols** | Library, follow along, one "Add a protocol" button | Scan, paste, open a file, record someone (shadow mode), same as last time, explain this step, swap |
| **Notebook** | Notes, past sessions, compare, share | Voice notes, glove notes, brain dump, ask-my-PI, ask your notebook, Monday catch-up, what changed, change one thing, gel detective, album, contamination trail, methods draft, recap, PDF |
| **Settings** | You, My lab, Erlen, Features, What's new | You: the account and the backup. My lab: stocks, pipettes, calendars, kits, thaw counts, freezer map, what can I make. Erlen: look, voice, fun, tell Erlen, about |

How to keep it that way:

- **One tool per job.** One note tool with tags, one compare screen, one grid for tubes, plates and
  freezer boxes, one share button. A new idea joins an existing tool first.
- **It shows up when it applies.** "That looks off" is a line under a result, and staggering appears
  when a timer has more than one sample. No menu of everything.
- **Extras come in bundles, not dozens of switches:** Fun with Erlen, Planning helpers, Memory
  helpers, Smart drafts. Single items can be turned off inside a bundle.
- **Before adding anything visible,** say what it joins or replaces. If a screen has more than about
  six choices, group or cut.

## One list of locations (asked for by the user, 23 December 2026)

Anything that can be stored has an optional location: stocks first, then tubes, plates, freezer
boxes, kits and thaw counts. The person makes a location once and picks the same one everywhere.

- One saved list and one picker for the whole app. Things keep the location's id, not a copy of its
  name, so a rename shows everywhere. A location can be inside another, such as a box in a freezer.
- A new one can be added from the picker. A name that is nearly the same offers the existing one.
- Deleting a location never deletes what is in it.
- Locations are managed in Settings, My lab.
- Built for touch: the list, the picker, and a page for each location that shows what is in it. My
  stocks uses them. Deleting an empty location offers Undo. Deleting one with something in it asks
  first, and can move the things somewhere else.
- `LocationBook` in Core holds the list. A new kind of thing joins by having a `location` (`Stored`)
  and by being named in `BenchsideApp`.
- The list opens from Settings, My lab, and from the menu in My stocks. Not yet: voice.

### Materials and My stocks (23 December 2026)

A protocol's materials are joined to the person's own bottles, so nobody has to look twice.

- A material that clearly matches a saved bottle shows its strength and where it is, in one quiet
  line. An expiry date that has passed or is near and the running low list are added, and nothing
  else. A tap opens the bottle. If several fit, it says how many. If none do, the row stays as it was.
- A doubtful match is no match. "Tris" fits neither Tris base nor Tris-HCl, 10X is not 1X, and mg/mL is
  never compared with mM. A stronger bottle that could be diluted is not offered either.
- "Get it all out" is a list to tick, by freezer, fridge or shelf, then box by box. The first step of a
  run has the same list. The app does not know the room, so places come in the order of the list of
  places. What is not in My stocks comes last, and can go on the running low list.
- The bottle that was ticked or picked goes into the record of the run, with its label as it was that
  day: name, strength, note, date made and expiry date. A bottle has no field for a lot, so a lot
  number belongs in its note. "Repeat this run" shows last time's bottles and picks none.
- An expiry date that has passed is stated. It never blocks anything, and the app does not say whether
  a reagent is still good.
- After a run, one question asks if any of its bottles is running low. It can be put away, and it is
  off when suggestions are off.
- By voice: "do I have everything for the miniprep", "what do I need to get out" and "where's the
  ethanol for this". The answers come from saved data only.
- Nothing is ever subtracted from a bottle.

### The shelf, joined up (23 December 2026)

Bottles, kits, recipes, dilutions and the running low list hand things to each other. Each step is one
quiet button, and nothing opens by itself.

- A bottle can go without a concentration, for media, buffers and ethanol. By voice the app still asks
  once, and "none" is an answer. A pasted row without one is saved, and says so. No calculator takes
  such a bottle, and it never matches a material or a recipe line that asks for a strength.
- "Made it" on a recipe writes the batch in the Notebook, with Undo. A volume is written down only if
  one bottle could have been used. After that the batch can be saved as a bottle.
- A recipe line without a bottle opens a new label with the name filled in. The concentration in the
  recipe is the final one, so it is never put on the label.
- A dilution can be saved as a bottle, with the final concentration.
- A running low item that came from a bottle keeps its label and place. Ticking it off offers the new
  bottle in the same place, or in the same box if the spot is in use.
- Rows in My stocks show running low, and the thaw count if the person set a limit.
- Kits can have a location and a spot. A box shows them, and "what's in box A" names them.
- Recipes, kits, running low and tube labels are in Tools too. My stocks is no longer in Settings.

### Boxes with spots (asked for by the user, 23 December 2026)

- A location can say what it is: room, fridge, freezer, shelf or drawer, rack, box, plate, or
  something else. Each has a small drawing. Leaving it out is fine, and older locations have none.
- Boxes, racks and plates have rows and columns, once the person picks them. The size used last is
  offered first, and none is assumed. A size that would lose a spot in use is refused, with the reason.
- A thing can have a spot, such as C4. Two never share one: a spot in use offers to swap.
  "Move it" on a bottle's own page opens its box, and a tap on a spot moves it there, with an undo.
- Choosing goes step by step: the fridge, the box in it, a spot in the box. Any step can be the last.
- An open box is drawn from above. Tap a cap to open it, tap a ring to fill it, or drag a cap. While
  spots are drawn small, a tap only comes closer, so a glove cannot hit the wrong one.
- "Where is it?" on a bottle opens its box with the spot marked.
- Moving or renaming a box keeps what is in it. Deleting it keeps the things and clears their spots.
- All moves go through `LocationBook+Spots`. `WellGrid` is the one grid, also for tubes and plates.
- Not yet: voice.

## Backup (asked for by the user, 23 December 2026)

Someone's lab record has to survive a lost phone. Settings, You, Backup saves everything to one file
and puts such a file back.

- The file goes out through the system's save sheet or share sheet. No network code and no account.
- It is not encrypted, and the page says so. It begins with a line that has the format number and a
  checksum. The rest is JSON.
- It holds everything in `ItemFile`, the timers, the profile, settings and drafts. Saved things are
  copied as the exact text in their files, also the ones this version can't read.
- Calendars stay with the phone: the switch, the ticks and the events left out of the plan. The iPhone
  names those for itself. A lab meeting keeps the link to its event, because the calendar's server
  gives that a name that is the same everywhere.
- A restore checks the whole file first and shows what is in it next to what is on the phone. It
  offers to save a backup, then asks. A damaged file, a file from a newer Erlen or any other file
  changes nothing.
- A restore replaces and never mixes. A kind of thing that an old backup doesn't know about stays.
- What was there before goes into a copy that stays on the Backup page until the person deletes it.
- A restore that is cut off is finished at the next launch. If the phone is full, the old things go
  back. If that fails too, the app says so and waits, because anything added then would get lost.
- Nothing reminds anyone to make a backup.
- `ErlenApp` closes every screen during a restore and makes a new `BenchsideApp` afterwards, so
  nothing old in memory is written over it.

For whoever adds something that is saved: a new `ItemFile` is backed up by itself and won't compile
until `ItemFile.canRead` and `BackupFixtures` know what is in it. A new setting has to be named in
`SavedSettings`. `BackupCoverageTests` reads the source and fails if one is missing, or if a file is
written anywhere else. That test needs the source, so run it on a Mac or in the simulator. On a phone
it only checks that every file in the app's folder is known.

Not yet: a password, opening a backup straight from Files or Mail, and backups by themselves.

## Date made and initials (asked for by the user, 23 December 2026)

Each bottle in My stocks has the date it was made and the maker's initials, like a real label.
This is for stocks only.

- The date fills in as today and can be changed. It is a calendar day, never in the future.
- The initials fill in from the person's name and can be changed for each bottle. The name is optional
  and stays on the phone.
- Bottles saved before this have neither, and the app never guesses them.
- The date helps tell two bottles apart. An expiry date can be added too, on a bottle
  or a kit. Lists show it from 30 days before. The app gives the date and never says that a reagent is
  still good or has gone bad.
- Built: `CalendarDay`, `Profile` and `ProfileKeeper` in Core. Until Settings can show the name, the
  first initials typed on a bottle are remembered for the next one.

## More AI, never for calculations (asked for by the user, 23 December 2026)

Apple's on-device model does more than reword commands. It leads whenever words are the hard part:

- Talking: free questions, follow-ups, and replies in Erlen's own voice that don't repeat.
- Context: it is told about the session, timers, last result and last topic, and picks which of the
  app's actions fits.
- Writing: tidy a brain dump, sum up a session, suggest a title, search the Notebook by meaning.

The calculators do every sum. Amounts, times and units come from them, from saved data or from what
the person said, and code checks that before anything is shown, spoken or saved. General answers
about lab work are marked as such and give no amounts. Common commands still skip the model, so they
stay quick, and everything still works on a phone without it. It stays on the phone: no servers, no
Private Cloud Compute.

## Change or remove anything (asked for by the user, 23 December 2026)

Whatever a person makes in Erlen, they can edit and delete: notes, entries, sessions, stocks,
locations, tubes, plates, protocols and steps. By swipe, from a visible menu, and by voice.

- One small thing goes at once, with an Undo for a few seconds.
- Something that holds other things asks first and says what goes with it or what stays.

## Animations like the website's (asked for by the user, 23 December 2026)

Lines that draw themselves, liquid that sloshes, labware that hops and lands, a swipe of highlighter.
Short and playful, never blocking a tap or moving behind numbers, off with Reduce Motion.

The look stays inked by hand: thick outlines, flat fill, serif titles, roomy rows on one sheet. No
glows, soft shadows or glass.

## A calmer Bench screen (asked for by the user, 23 December 2026)

The user found the home screen cluttered. Each side has one main thing and at most six things to
press, not counting the tab bar. Calculators, My stocks, and tubes and plates share one Tools page.

## Pin to Bench (asked for by the user, 23 December 2026)

A protocol, a calculator, a bottle or a note can be pinned from its own menu. The menus are the ones
with three dots, and a long press on a protocol or a bottle in its list.

- At most three pins. With three, the menu line says that Bench is full.
- Both sides of the Bench screen already have six or more things to press, so pins get no buttons of
  their own. The Tools button turns into "Tools and pins". It shows the names, and opens a menu with
  the pins and all tools.
- Nothing pinned: the screen is the same as before.
- A pin only keeps an ID. A new name shows at once, and a deleted thing takes its pin along. If the
  deletion is undone, the pin is back too.
- Not yet: pinning by voice.

## Shake to tell Erlen (asked for by the user, 23 December 2026)

Shaking the phone opens a small sheet: undo the last thing, write a note, or say what went wrong.

- Undo is there while a bar with Undo shows on the screen below. The bar waits while the sheet is open.
- The report is the person's words, plus the version of Erlen and of iOS. The page shows all of it.
  Nothing is sent. The person shares it or copies it.
- It stays shut while a sheet, a question or a warning is in front, while a page has something typed
  on it, and while Erlen listens or waits for an answer. A calculator with numbers in it counts as
  typed on, so there the way in is Settings.
- Settings, Erlen, Tell Erlen has the same rows by touch, and the switch. It also follows Shake to Undo
  in the phone's Accessibility settings.
- Every new bar with Undo should use `offersUndo`, which tells `UndoDesk` about it.

## Everything works by voice too (asked for by the user, 23 December 2026)

Whatever can be made, found, changed or finished by touch can also be done by saying it. Touch
stays complete on its own, so voice is never the only way.

- **Make things:** "Add a bottle of kan, 50 mg per mL, in the door of the 4 degree fridge." "New
  location, box A in freezer 2." "Start a rack of 12 tubes." "New protocol called miniprep."
- **Find things:** "Where's my kan?" "What's in box A?" "Which wells are left?"
- **Use things:** "Dilute my kan to 50 micrograms per mL in 250 mL." "Next step." "Start a session."
- **Change things:** "Move the kan to freezer 2." "Rename box A to primers." "Scratch that."

Rules:

- Before anything is saved, Erlen shows and says what it heard, and waits for a yes. A plain note
  or a timer can go ahead with an undo.
- If something is missing, it asks for that one thing. Optional things, such as a location, are not
  asked for. It never fills in a concentration, amount or unit that nobody said.
- If two things match, it asks which one. It never picks between two bottles.
- Deleting always needs a yes, and the read-back says what will be deleted.
- It uses the names the person gave their own bottles, locations and protocols.
- What it made by voice opens in the same form as by touch, to check or finish by hand.

### Talk outside the lab: brain dump (asked for by the user, 23 December 2026)

Erlen can be spoken to anywhere, not only in a session. Out of the lab the person can ramble for
minutes: ideas, worries, tomorrow's plan, something they forgot to write down.

- One tap starts it, and it keeps going through pauses until the person says or taps done.
- The exact words are always saved as a note first. They are saved as they come, so a call or a
  crash loses little.
- Then Erlen offers to sort it: to-dos, things for plan my day, questions for my PI, ideas, and
  plain notes. The person keeps, changes or drops each one. Nothing is filed without a yes.
- Sorting uses Apple's on-device model. On a phone without it, the note is saved and can be tagged by
  hand. A sorted item keeps the person's meaning and adds no numbers or facts.
- "Let me ramble" and "brain dump" start it by voice. Commands inside a brain dump are not carried
  out. They become suggestions.
- It lives in the Notebook with the other notes. The sound is not kept.

## Next: a lab buddy, not a command line (asked for by the user, 22 December 2026)

This comes before anything else on the list. Voice is a shortcut for when your hands are
full. It is never the only way to do something.

1. **Everything works by touch.** Timers and 21 calculators do now. Primer melting and
   a digest still need forms, because they take a sequence or a list.
   Protocols have a library, an editor and a screen to follow.
2. **Hear lab words correctly.** On iOS 26 and later, two of Apple's on-device models listen
   together, and the parser picks the guess that makes sense. Two good guesses that disagree
   always need a yes. A custom language model (`SFCustomLanguageModelData`) was tried and got
   the same 46 of 72 test clips right as a plain word list, so it is not used. Show the exact
   words heard, so they can be fixed by tapping. Measure it on recordings made at a
   bench before and after. Training our own recognizer is not planned: it needs far more
   recorded speech than we have. A small network for the name alone is built.
3. **Understand ordinary sentences.** Where Apple's on-device model is available, let it turn
   a sentence into one of our commands. The user suggested iOS 27 and later. Rules for it:
   - It never does math and never supplies a value. Every number and unit has to appear in
     what was said, or the app asks.
   - Our own code still checks, calculates and reads back.
   - The current parser stays for phones without the model.
   - Nothing leaves the phone.
4. **Notice things.** What is running, what is next, and two timers that end together.
5. **Tap free.** A whole session has to work without touching the phone, once hands-free mode
   is on: say "Hey Erlen", give the command, answer questions, confirm, move through a
   protocol, stop a timer. The app hears when a person has finished talking, keeps listening
   for the answer after it asks something, and keeps the screen awake. Rules for it:
   - Off until the user turns it on. It listens only while the app is open, and the screen
     shows that it is listening.
   - Recognition stays on the phone, and nothing heard before the wake word is kept.
   - A small network trained on the sound of "Hey Erlen" helps when the recognizer writes the
     name wrong. It only counts together with a greeting in the transcript until it has been
     tested on real voices. See `Tools/WakeWord`.
   - After the name, casual wording works too. The rules read a request first. If they can't,
     Apple's on-device language model rewords it as one plain command, and the app checks that
     no number, unit or reagent was added, changed or dropped. A reworded request always waits
     for a yes, and the model never does the math.
   - Someone else in the room may have said it. So a calculation, a question for the PI or a brain
     dump heard this way waits for a yes. A clear timer or note goes ahead at once, because it is
     shown, spoken and can be undone. One that could have been something else is asked about first.
   - When the sound could have been two things, Erlen reads out both and shows a button for each.
     "The second one", a tap or a word that only one of them has picks it. A number never does,
     because the number is often what was mixed up.
   - Built so far: calculations, timers, notes, protocol steps and bottles, on the Bench page and on
     every tab during a session. "No, fifteen" after a timer changes that timer and "scratch that"
     takes the last timer or note back. A long step is read in parts, with "go on" for the next.
     "Say that again" also repeats what he said without being asked. "Okay" is never a yes. "Remind
     me in 40 minutes to check the plates" sets a timer with that name. Outside a session, a
     microphone in the top bar of Timers, Protocols and Notebook opens for one exchange. "Ask my
     PI if 30 minutes is enough" and "brain dump" save the words exactly as heard, and nothing in
     them is acted on or answered. Called by name, or when it isn't sure, Erlen reads it back and waits
     for a yes. A brain dump goes on over several recordings of under a minute, and the reply says if
     words may be missing. "What do I need to ask my PI?" reads the open questions, three
     at a time. "What's the molecular weight of EDTA?" answers from the science book, with the source
     on screen. If several things have that name, he lists them and gives no number. "Now do that
     for 50 mL" repeats the last calculation, unless another reagent is named. Not yet:
     interrupting him while he talks, and reminders that repeat.
   - Two recognizers listen. What only one of them understood is asked about. On 36 phrases nobody
     tuned on, three clear synthetic voices came out right at once, after one yes or after picking
     one of two in 89 of 108 quiet clips and 77 of 108 noisy ones. Two robotic voices managed 45 and
     33 of 72. None of the 360 was wrong without a question. Not tested on real voices yet.
   - "How well Erlen hears me" on the voice page has forty lines to read aloud, once somewhere quiet and
     once near equipment. Each can be read again or skipped, and it can be stopped at any time. It
     counts what was right the first time, right after one question, missed, and wrong without asking.
     No sound is recorded. The words that were heard stay on the phone, are never in a backup, can be
     deleted with one button and go with the account. It measures only. Nothing learns from it yet.
   - Test it next to a running hood and centrifuge. Measure misses, false starts and battery
     use before calling it done. The tap target stays.
6. **Animate everything, when polishing.** Screens, cards, numbers, buttons and labware all
   move. Reduce Motion gets still versions, and nothing moves while a number is being read.

## New from the user, 22 December 2026

The user approved all of these. Phase 0 unless marked. Build the first three first, in order.

1. **My stocks.** Save your own bottles once: name, concentration, and an optional note such as
   which prep it was. Calculators and voice then use your stock, and always show which one they
   used. With two bottles of the same thing, ask. Never guess a concentration.
   - Built for touch: a shelf on the Bench tab to add, change and delete bottles, kept on the
     phone only. Dilution, serial dilution and antibiotic calculators offer them. The person
     always picks, even from one. The bottle is named next to the field, over the number pad and
     in the result. Typing over the number, or choosing another antibiotic, lets go of it.
     With no bottles saved, the calculators show nothing about them.
   - The antibiotic calculator matches names through the lexicon, so "Kan" is kanamycin. Only the
     whole name counts. A bottle in X or molar units is refused there, with the reason.
   - Not yet: voice. `StockLookup` in Core is ready for it. A label can be in ng/µL, U/µL or
     U/mL too. A dilution takes all of them, and a digest takes its DNA in ng/µL and its enzymes in
     units from the bottles.
2. **"Did I already add that?"** Tap each tube or well as you fill it. Big targets for gloves,
   undo, and your place is kept if the phone locks or the app closes. This is the plate place
   keeper and "hold my place" from the bench buddy list, by touch as well as by voice.
   - Built (23 December 2026), as one tool with the plate map: "Plates and tubes" on the Tools page.
     With no samples painted on, every well counts.
   - By voice, on the page or after leaving it half done: "next" or "it's in" marks the well that was
     read out and says the next one with its sample and volume. "Back" undoes one, and "where was I?"
     says it again. The master mix works the same way. A well that was not read out, or that changed
     since, is read out first and not marked. With a protocol under way too and neither on screen,
     it asks which. Outside a session the microphone closes after each answer.
   - The next well is named with its sample and volume, over one large button, and "Back" takes the
     last tap back. The master mix has the same two buttons. While a plate or a mix is half done, the
     Bench page has one line, "Where you left off", that goes straight back to it. It is gone once everything
     is in, or a day after the last tap.
3. **Plan my day.** Today in one list, top to bottom, with clock times and "Now" marked: hands-on
   work, waits, meetings, lunch, things to get ready, thaws, reminders, running timers and the time to
   leave. Rebuilt on 23 December 2026, because the first one was confusing and left most days empty.
   - It opens filled in, with no set-up: protocols under way, meetings from the ticked calendars and
     My week, today's reminders and up to five open to-dos. Protocols that are likely today (run on
     this weekday before, pinned or used lately) are offered and never added.
   - Adding is one field and one button, "What's on today?", with one thing per line, typed or pasted:
     "PCR at 2", "email 20 min", "gel after PCR", "tea tomorrow". `DayEntryReader` in Core matches saved
     protocols, plan items and meetings by name. Whatever else there is becomes a task, and a line that
     could be either asks. What was understood is shown per line, and a tap changes it.
   - Times: the step's own, then what the person said, then the usual one after three finished runs, then
     about 5 minutes for a hands-on step and 15 for a task, marked "about". A wait without a time is never
     given one. It says "Time not set", with one tap to set it, and what follows says "or later".
   - `DayPlanner` in Core places everything with plain rules and no AI. Waits overlap, tasks go into
     the waits they fit, and lunch and meetings stay free. A protocol that has not begun is moved as a whole,
     so its waits are never longer than written. One under way stays put, and if two need hands at once,
     the later one waits and the plan says by how long.
   - What cannot be over before the time to leave (or midnight) is named under the list, with one button
     that would help: start the day now, start it earlier, or move it to tomorrow.
   - Drag a line, tick it, or pick Later, Tomorrow, Change or Remove. Every one has an undo. What was
     put off is in the plan the next morning.
   - The times are worked out again every minute. If the day runs 5 minutes or more behind, one line says so.
   - A tap on a protocol starts or opens its run, a wait starts its timer, and a ticked to-do is ticked in
     My week too. The Bench shows what is next, in and out of a session.
   - Everything else is behind Options: start, lunch, time to leave, meetings, reminders, the leaving
     list, thaw reminders, how early to get ready, and work that protocols share.
   - Getting ready: ice, preheating and the like get a time before the step that needs them, from the
     look-ahead in Protocols and the person's own lead times. A tap on the line shows each one, to move or drop,
     and the choices if it clashes. One piece of equipment wanted at two temperatures at once is pointed out.
   - `DayTalk` answers "what's next today" and adds a spoken line. Each answer has words for the screen
     and for a voice.
   - Not yet: machines that are free or taken, and passive time overnight.

Then:

- **Plate map you can follow.** Paint samples onto a plate, then go well by well while
  pipetting. It shares its grid with number 2.
  - Built (23 December 2026), with number 2. Any plate from 6 to 384 wells, or a rack of the person's
    own size. Samples are typed or pasted, then placed in order with their replicates, or painted by
    well, row or column. A filled well cannot be painted over. The ticks can be cleared for the next
    reagent. A plate goes in the Notebook when every well is in. A volume for every well can be typed in,
    and it goes when the ticks are cleared for the next reagent.
- **Master mix that checks itself.** Enter the reactions once, choose the extra volume, and tick
  off each reagent as it goes in. This is also the missing master mix form.
  - Built, on the Tools page. Mixes have names and a list, the one used last at the top. A half ticked one
    opens by itself. Everything is saved as it is typed. A reagent whose amount
    changes after it went in loses its tick and says how much is already in the tube.
  - A plate whose samples all have wells can start its own mix. Each painted well is one reaction, and the
    extra is never filled in without being shown. Reagents can come from an earlier mix. Once everything is
    in the tube, one button takes the volume for each well back to the plate and starts the filling.
- **Snap the label.** Photograph a tube or bottle and read its name and concentration on the
  phone. It fills in the form, and the person checks it before it is used.
- **Rescue mode.** "I forgot the ligase" finds your own notes from the last time it happened. It
  shows what you wrote and never gives its own advice on saving the experiment.
- **The flask reacts to your day.** Sleepy on a long incubation, thrilled when a gel works.
  - Built 23 December 2026, on the Bench screen outside a session. He sleeps while every running timer
    has more than 45 minutes left, and is thrilled for 10 minutes after a timer or a session ends. He
    holds still with Reduce Motion, with Little movements off, and while there is an answer to read.
- **Failed experiment funeral.** A tiny send-off, then one line on what you learned, saved as a
  note. Always optional.
- **Lab year in review [phase 1].** Gels run, tubes spun, hours spent waiting on PCR. Made on the
  phone from your own record.

## My day and my PI: the priority now (decided by the user, 23 December 2026)

- **My day.** Plan my day, before you leave, leaving the bench, thaw reminders.
- **Presenting at lab meeting.** Set the date, gather what is in the record since the last one, and
  put it in order as talking points. Practice them one at a time with a clock. It lists gaps in the
  notes that someone might ask about, and never judges the experiment.
- **Questions for my PI, by voice too.** "Ask my PI about the smeared gel" saves the exact words and
  what the person was working on. Go through them in the meeting, and write down the answers.
- **Around it.** Brain dump, Monday catch-up and the methods draft.

Each part is where people look for it (decided by the user, 23 December 2026). There is no page that
holds them all.

- **Notebook, Lab meeting:** the next meeting and the questions for the PI. The recap and the other
  meetings are behind one row. A new meeting can start from the week, with an undo.
- **Notebook, Notes:** to-dos and the brain dump, above the notes.
- **A session that has ended:** a button to write it up.
- **Notebook, Sessions:** the catch-up card, only after a few days away.
- **Bench tab, out of the lab:** "Coming up", with the next meeting, open questions and open to-dos.
  Each row shows only if there is something in it, and without rows there is no sheet.
- **In a session:** the note button, then one tap for a question or a to-do.

## Erlen speaks up (asked for by the user, 23 December 2026)

One setting, "Erlen speaks up", on the voice page: **Never**, **Headphones only** or **All the time**.
It is Never until the person picks another. Onboarding asks once, on the step where they pick his voice.

- He speaks up about things the person set up: a timer that is nearly done or done, the next step
  after a timer, something due in My day, a sample that is due.
- Short, one thing at a time, and never over the person. Things that come together are said together.
- Headphones only means silent as soon as they are taken out or disconnect. It never moves to the
  phone's speaker.
- "Not now" or "quiet" stops him for the rest of the session. A tap does the same.
- Never still answers when spoken to, and timers still ring.
- Numbers and names come from saved data. Nothing is said about how an experiment is going.

Built so far (23 December 2026), and not yet tried on a phone:

- `SpeakingRules` decides, with the time and the headphones passed in. `SpeakingUp` asks every source.
- Timers: two minutes left, done, still there, two at once, and what ended while the app was closed.
  Protocol runs and My week give their own lines.
- He waits two seconds, so a timer rings first. He also waits for a pause, for an answer and for the
  end of a call. The microphone is closed while he speaks.
- What he had to keep quiet about is let go and not said later.
- iOS doesn't say whether a Bluetooth device is headphones or a speaker. Both count, and the setting says so.
- Only while the app is open. There is no background audio, so a locked phone rings and says nothing.
- Not yet: "say that again", "got it" and "go on", and lines from My day and samples.

### More of it, in protocols and everywhere (asked for by the user, 23 December 2026)

All of this follows the one setting above. Each part of the app gives its lines as `SpokenUpdate`s,
and one place decides whether to say them. Everything said also shows on screen.

**Protocols**
- **Before you start:** offers to read out what the protocol lists, one thing at a time, and waits
  for "got it". Says how long the timed steps add up to, and how many steps have no time.
- **Heads up:** what the next step needs, a little before the timer ends. "Two minutes left. Next
  one says ice."
- **Read it as I go:** a long step in parts, one for each "go on". "Say that again" repeats one part.
- **Last time you wrote:** the person's own note from an earlier run of this step, in their words.
- **Still there?** Once, if a timer ended and nobody has come back to it. Never a second time.
- **How it went:** at the end, offers to take a note about it, and files it with the run.

**Timers, calculators and answers from a step's own words** (23 December 2026)
- Works for every protocol: ready-made, pasted or saved long ago. It is worked out when the step is
  shown, and the protocol itself never changes.
- **Timers:** each time in a step's name and notes is one tap to start, on the step and in the
  overview. "20 to 30 min" gives both ends and picks neither. "Overnight" asks for a time. Skipped:
  "within 15 min", "every 20 min", totals, and anything that only looks back. A cycler program counts
  only if every part of it is clear.
- **Calculators:** at most two in a step, filled in only with numbers the step states. The answer
  stays with the step, and goes into the session if one is open. Fixed rules, no model.
- **On arriving by voice:** the step's name and one thing: the wait, something to work out, or the
  temperature or speed. "Yes" does what was offered. For a range, say which: "the 20 minute one".
- **Ask:** "how long", "what temperature", "how fast", "how much of the buffer", "what do I need",
  "which step has the wash", "how many steps left", "work it out". The answer is the saved text.
- The on-device model may choose which saved sentence answers a question. It only gives the sentence's
  place in the list, so none of its own words are said. If nothing fits, Erlen says so.
- By voice, a master mix, a digest and other long forms open on the page, to fill in there.

**Everywhere**
- **On my way in:** starting a session gives what is on for today and what was left open.
- **While I was gone:** coming back to the bench gives what finished and what is waiting.
- **Two at once:** two timers that will end close together are pointed out early.
- **Bottles:** "That's the last of the kan" is noted, and shown the next time it is looked up.
- **Heading out:** ending a session gives anything still running, then the person's own list.
- **On the way to the PI:** the open questions, read out before the meeting if they ask for it.

- **Get ready** (added by the user): "Step 6 needs the heat block at 42 °C." He looks ahead for ice,
  preheating, chilling and thawing, using only what the protocol says, and warns early enough by a
  lead time the person sets.

## Ask Erlen anything, privately (asked for by the user, 23 December 2026)

Random questions at the bench: "What's the formula for table salt?" "What does EDTA stand for?"
Everything is answered on the phone, so no question ever leaves it.

- **Facts he can look up** come from a reference list that ships in the app: names, formulas and molar
  masses, each with its source. It works with no signal.
- **A formula someone gives him** is added up by code from standard atomic weights.
- **Their own things** come first: their bottles, protocols and notes.
- **Explaining** ("why is it called a Northern blot?") uses Apple's on-device model where the phone has
  it. The answer is marked as Erlen's own words, and it gives no amounts, formulas or safety advice.
- If he doesn't know, he says so and offers to keep the question for later. He never guesses.
- An online lookup would send the question to someone else's server. It is not planned.

Built so far (23 December 2026):

- **The book.** `Reference` in Core reads `reference.json` and the lexicon. It has all 118 elements,
  the chemicals in the lexicon with their formulas, 15 more common ones, five constants and the SI
  prefixes. A file with a fact that names no source does not load.
- **Formulas are added up** from IUPAC's atomic weights. One that can't be read gives the reason.
- **One call for voice:** `answer(about:)` gives one entry, a list to choose from, or nothing. Salts and
  hydrates, close spellings, and letters such as PBS that also read as a formula are always asked about.
- **A page to look things up by touch,** with Copy and Keep for later. A question with no answer can be
  kept as a note to ask someone. It is on the Tools page and in Settings.
- Not yet: a larger list of chemicals, a glossary and explanations. The sources are in
  `docs/REFERENCE_SOURCES.md`, and nothing is downloaded before the user says yes.

## Calendars (asked for by the user, 23 December 2026)

Lab meetings and Plan my day can use the calendars on the iPhone: Apple, Google, Outlook and any other
account added in the iPhone's Settings. Apple's EventKit reads them all, so there is no Google or
Microsoft code, no sign-in and no network call in the app.

- One row in Settings, My lab. It is off until the person turns it on, and only then does the iPhone ask.
  Every calendar is listed under its account, and none is ticked for them. The page says how to add an
  account, and that a work account may be blocked by its IT department.
- **Lab meetings:** "Pick from my calendar" in the form for a meeting fills the day and time. If the event
  moves, the page of the meeting offers the new time, and nothing changes without a tap. For a repeating
  event the link is to one of its times. If the event is gone, the meeting and its points stay. Titles
  that say "lab meeting" and the like come first in the list, as a hint.
- **Plan my day:** timed events block hands-on steps, the start of a protocol, and the end of a wait that
  another step follows. Other waits run through them. All-day, declined, canceled and free events do not
  block. If a clash would push a protocol past midnight, it stays and the plan names the clash. One tap
  leaves an event out.
- **Adding:** a lab meeting or a protocol in the plan can be added to a calendar, only in Apple's own
  sheet, where the person confirms it. The app never writes, moves or deletes an event itself.
- **Erlen speaks up:** `CalendarBook` gives a line ten minutes before, with the kind and time and never the
  title. Nothing says it until that setting is built.
- **Privacy:** events stay in memory. Saved are the ticks, which events were left out of the plan, and for
  a linked meeting its identifiers and last known start. Guests, notes, places and links are not read.
  The one exception is the person's own reply, which EventKit keeps in the list of guests. Turning
  calendars off, or deleting the account, removes all of it.
- `CalendarReading` is the only way in, so tests use a made-up calendar. `DayPlanner+Meetings` has the rules.
- Not yet: moving lunch around a meeting, and events more than 60 days ahead.

## Camera features: later (decided by the user, 23 December 2026)

Nothing that uses the camera is being built now. It waits until boxes with spots work by touch.
On hold: snap the label, printed protocols, and photos in the record. Two ideas to ask the user
about then: a photo of a box that marks which spots look full, and a code on a box that opens it.
Whatever is read from a photo is checked by the person before it is saved, and stays on the phone.

## Bench sessions: in the lab and out of it (asked for by the user, 22 December 2026)

The home screen has two sides, and starting a bench session moves between them.

- **Out of the lab:** plan my day, my stocks, protocols, past sessions and notes, and one large
  "Start bench session" button.
- **In a session:** running timers, the protocol you are on, the tube and plate tracker, common
  calculators, quick notes and photos, and the hands-free switch. Bigger buttons, for gloves.
- Everything stays reachable from both sides. A session changes what comes first and never
  locks anything. A quick calculation never needs a session.
- During a session the screen stays awake and Erlen listens for "Hey Erlen" the whole time, on
  every tab. Starting a session is what turns it on, and the first time explains that. The
  screen always shows that it is listening, with a one-tap mute. The rules under "Tap free"
  still apply. iOS pauses it when the phone is locked or another app is open, and it starts again
  when Erlen is back in front. Measure battery use over a long session, and dim the screen when
  nothing is happening.
- Everything done in a session goes into its record. This is the session of stage 6.
- Ending one shows a short recap and any loose ends: protocols under way, timers still running, half full
  plates and a half done mix. A tap opens each one.
- A protocol followed without a session starts none, so the microphone and the awake screen stay as they are.
  The run has a page of its own among the sessions, with its steps, notes and timers.
- A tapped timer alert opens the step it is for, or Timers. Reminders open the reminders, thawing the plan.
- A session survives a locked phone or a closed app. If one looks forgotten, the app asks. It
  does not end a session by itself, and timers keep running after one ends.

Built so far (23 December 2026):

- **The record.** `Session` and `LogEntry` in Core. A session holds calculations, notes, timers,
  protocol steps and single readings. Values stay typed with their unit and get a label, so search
  can match "annealing temperature" to 58 °C. A correction keeps what the entry said before. Every
  change is saved at once, and a session that was cut off is still running when the app opens again.
- **Start and end.** Ending shows how long it took, what was done and which timers are still going.
  After six quiet hours with no timer running, the Bench tab asks if you are still there. It offers
  to end the session at the time of the last entry. Six hours is this app's own choice.
- **Two sides of the Bench tab.** Out of the lab: Erlen, one button to start a session, and Tools.
  In a session: the time so far, running timers, and three large buttons for Timer, Note and Tools.
  One bar at the bottom of both has the microphone, typing and hands-free.
- **Tools.** The calculators used last, then the rest in groups.
- **Notebook tab.** Past sessions and notes, to open and read. There is one kind of note, with tags
  for a question to ask, the end of the day, and words that were spoken. A note needs no session.
- **Dividers.** Tabs along the top of the Notebook: Sessions, Notes, Lab meeting and My stocks. My stocks is
  the same page and the same bottles as in Tools. With large text the tabs scroll sideways.
- **Topics.** A session sits in one topic or in Loose pages. A topic can hold smaller topics, and no
  deeper. When a session ends, the saved protocol it ran decides: its topic if it has one, or else
  a new topic with the protocol's name. Protocols from two topics only get a suggestion. A topic the
  person chose is never changed. After someone deletes a topic, it doesn't come back by itself.
- Topics can be made, renamed, moved, merged and deleted, with Undo. No session or note is ever deleted by it.
- **Notes in topics.** A note is in its session's topic, and moves with it. The person can pick another
  topic for one note, or Loose pages, and filing never changes that. A topic's page lists each of its
  notes once, under its sessions. Notes sort by Recent, Topics or Kind, and the tag filter works in all
  three. A note with several tags has one kind: the first of question, to-do, idea, end of day, dump.
- Sessions can be sorted by Recent (with months), Topics or Protocols. Months and protocols are read
  from the record. A step keeps its protocol's saved id. Steps from before that have only the name.
- **One search** for topics, sessions, notes, bottles, locations, kits and recipes: `KeptFinder`. Each typed word has
  to begin a word in the text. A result is the saved item, never a copy.
- A calculation can name the saved bottle it used. The session then lists the bottle, matched by its
  saved id only. Deleting the bottle leaves the session as it was. The other direction,
  `SessionsUsing`, is built but not on the bottle's page yet.
- **Calculations by touch.** A finished answer goes into the session by itself. It is finished when
  the number pad is away and it has stood for three seconds, or when it is cleared or its page is
  left. Outside a session a "Keep this" button puts it with the loose notes.
- **Change and delete.** Any note, entry or session can be deleted, by a swipe or from a menu. An
  entry goes at once, with Undo for a few seconds. A whole session asks first and says how many
  entries go with it. The file is changed at once, so closing the app makes it final. Deleting an
  entry about a timer leaves the timer running, and the entry is not written down again. Notes can
  be edited, which keeps what they said before, and a session can have a name.

- **Listening on every tab.** The first session explains it and asks. After a yes, "Hey Erlen" works
  on every tab and page while a session runs. A line above the tab bar says what the microphone is
  doing, with a button to mute it, and shows what was heard and read back there, so nobody is moved
  off the page they are on. A sheet covers that line. A mute lasts until the session ends, also after
  the app was closed. The choice is in Settings, Voice. Listening stops while that page is open.
- **The screen stays on** for the whole session, also when muted. After six quiet hours with no timer
  it may go dark.
- **Topics suggested.** A session without a saved protocol gets one quiet suggestion, always one of the
  person's own topics. A topic whose name was written down comes first. Otherwise Apple's model picks a
  number from the list, on phones that have it, and any other answer is dropped. Nothing is filed
  without a tap, and brain dumps are not read.
- **Plates and tubes.** A finished plate or rack goes into the record with what is in each well. The
  layout can also be kept before that, and it says how many wells were planned and which were filled. "Write
  what you saw" makes a note with the name of the plate. A plate that is half full is listed under loose ends when a session closes.

Not yet: photos in the record. The camera comes later.

## About Erlen (asked for by the user, 22 December 2026)

A fun page in Settings. The flask is front and center and does something silly when tapped, with
a few surprises for people who keep tapping. It says how Erlen got its name from the Erlenmeyer
flask, that what you say stays on your phone, and which version this is. Reduce Motion gets a
still version.

It has an "Erlen's parents" bit, about the person who made it. The user asked for no name, so keep
it playful and anonymous, such as "raised by a scientist who kept losing count of their tubes".

## Get to know Erlen (asked for by the user, 22 December 2026)

The first launch is a short chat with the flask, not a form. Erlen says hello, asks one thing at a
time and reacts to each answer. About a minute, by tapping or typing.

1. "Hi, I'm Erlen! What should I call you?" First name or nickname.
2. "What kind of science do you do?" The fields below, as many as fit.
3. "What do you do most?" Such as PCR, cloning, cell culture or making buffers. This decides which
   calculators and protocols come first.
4. "How chatty should I be?" Quiet, friendly or full of jokes, with a sample line for each.
5. "Pick my color!" The flask changes as you tap.

6. "Want any of these?" A few extras that suit the answers so far, each with a switch, all off, and
   a way to see the rest. "Not now" is as easy to tap as "Done". This is the only time Erlen brings
   them up.

It ends on the home screen, already set up, with the flask using the person's name.

- Every question can be skipped, and so can the whole chat. Skipping it all gives good defaults, and
  Erlen never asks again. "Get to know Erlen" stays in Settings to do or change later.
- Only extras that are built are shown. There is no tour of the core and no asking for permissions. The microphone is asked about the
  first time it is needed.
- Answers stay on the phone. The name is used now and then, such as in a hello or when a long run
  ends. It is never in warnings, numbers or an export unless the person adds it.
- This replaces the separate field question in stage 7. The new to research question joins it when
  that mode is built.

Built (23 December 2026): name, field, what they do most, how long they have been at it, how chatty,
dressing him up, his voice, and the extras. One question to a screen, and he says something back to an answer.

- Every question has "Skip this one", and "Skip the rest" is always at the top. What was filled in is
  kept either way. It only opens by itself at a quiet launch, until an account is made or turned down.
- What they do most puts those calculators first in Tools. It does not sort protocols yet.
- How chatty he is has three steps: quiet is jokes off, friendly is jokes in an indoor voice, and full
  has everything. They replace the two switches in Look and fun, which were the same settings.
- The list of what he can do is gone from here, because there is no tour.
- Now and then the Bench screen uses the person's first name.

## Features and What's new, in Settings (asked for by the user, 22 December 2026)

- **Features:** everything Erlen can do, core first, each with a plain sentence and a way to open
  it. Extras have their switches here, so there is one list and not two. Only what is built is
  listed.
- **What's new:** what changed in each update, newest first, in a few friendly lines. It ships with
  the app and needs no network.
- Neither has a badge, a dot or a pop-up after an update. They are there for people who look.

Extras built so far (23 December 2026): one bundle, Fun with Erlen. Its switch is under the list on the
Features page, with one for each thing in it. It is off at first. Once it is on, tapping
Erlen on the Bench page opens it, and so does a small party popper in the corner there. Neither shows
during a session or while it is off. "Get to know Erlen" asks about it once, as the last question,
and never again.

- **Diary.** One line counted from today's record, and the last seven days that have something in
  them. It is worked out each time and never written into the record.
- **Lab weather.** One line a day, and it says that it is made up.
- **Erlen's shelf.** Seven friends. Each comes out after something happened once, such as a first
  note, and stays even if the note is deleted. The page does not say what brings them out.
- **Bench bingo.** Nine squares out of eighteen. A card stays until the person wants a new one.
- **Balance the rotor.** Five rounds with no clock or score. It stops when a timer goes off, and it
  says to go by the real rotor's manual.
- **Tip jar.** Pipette tips. There is no money in it.
- **Excuse generator.** Never saved.
- **Victory stamp.** On its own page for now, for the last twelve sessions. `VictoryStamp` is ready to go
  on a session's page. It has a row of its own, so it covers no numbers.
- **Send-off.** A kind goodbye, then one line on what was learned, saved as a note if wanted.

## Make it yours, and a fun Settings (asked for by the user, 22 December 2026)

Settings gets the notebook look, and the flask reacts to each change as a live preview. Every
choice has a good default, so nobody has to open it.

- **Your flask:** liquid color, outfit (goggles, lab coat, party hat) and its own name. The wake
  name stays "Hey Erlen", because other names have not been tested with the recognizer.
- **Your notebook:** paper style (grid, lined, dots, chalkboard), accent color and app icon.
- **Your home screens:** choose and reorder the tools on each side of a bench session.
- **Your Erlen:** voice, how chatty it is, jokes (off, some, lots), sounds and haptics.
- **Your lab:** fields, stocks, usual units and usual values.

Warnings, numbers and the listening sign look the same whatever is chosen, and every color pair
stays easy to read.

Built so far (23 December 2026):

- **First page.** Erlen stands on his bench under a speech bubble. A poke gets the website's next
  reply, with its face and move. Under the bench is a shelf with goggles, a party hat and four
  droppers. Drag the goggles or the hat onto him, or off him again. Hold a dropper over his neck and
  the color swirls in, with a joke for each liquid. Drag him sideways and the liquid sloshes. A tap
  does the same as a drag. VoiceOver finds every object by name, with its color in words. The scene
  is `MeetErlen`, so other pages can show it too. Below it are My lab, Erlen, and the foot of the
  page: the app's name, a link to the website, a privacy line, one joke, and the version and build.
- **More to change.** Look and fun has his name, five button colors, six app icons, haptics and little
  sounds. The lab coat hangs on a hook beside him. The icons are drawn by the app's own code with
  `Tools/AppIcons/make.sh`. Every button color passes 4.5 to 1 on paper, on a card and under a
  button's words, in light and dark, and a test checks it. The microphone and the listening sign keep
  their color. Sounds are off at first and stay quiet when the phone is on silent.
- **Usual units.** A page in My lab sets the volume, concentration and mass unit that calculators
  start with. A unit picked on a calculator stays there.
- **Your account.** The first row of My lab opens the account page: name, initials, fields and
  experience, all optional and only on this phone. Without an account the row makes one.
- **The website link** opens in the browser. The app itself still never goes online. The address is
  in `AppFacts.swift` only.
- **Look and fun.** Page color, paper (grid, lined, dots), and three switches: jokes, extra
  excitement and little movements.
- **Little movements.** Hops, wobbles and sloshing, on at first. Off keeps the drawings still, the
  same as Reduce Motion, which always wins. Anything playful asks `staysStill` in `Features/Look`.
- **Jokes.** One switch on that page, on at first. Off swaps every friendly line for a plain one,
  kept in `Plain.xcstrings` under the same name. A test fails if a line that cheers has no plain one.
- **About Erlen.** The name, the parents, what he is good and bad at, privacy, and what the app is for.
- **Features and What's new.** Only what works. No extra is built yet, so there are no switches.

Not yet: lab coat, the flask's own name, accent color, app icon,
choosing the tools on each home screen, sounds and haptics, how chatty Erlen is, fields, usual units
and values.

## Second batch from the user, 22 December 2026

The user approved all of these. Build the opening ritual, the notebook page and Erlen's shelf
first, once bench sessions exist.

In a bench session:

- **Opening ritual.** Erlen asks "What are we doing today?" and sets out the protocol, stocks and
  timers for it. One tap skips it.
- **Glove mode.** Huge buttons, and a wave over the phone for the next step. Test the wave early,
  with gloves and under a bright hood. The buttons work without it.
- **Lab soundtrack.** Your own music dips when a timer ends, then comes back.
- **Handoff card.** "My gel comes out at 3:15" as a picture to send through the share sheet. The
  person picks who gets it, and Erlen sends nothing itself.
  - Built, together with the shared equipment card: the share button on a running timer. It has the
    timer's name, the time and the day, and a line if they type one. A name is on it only if they put
    it there. A timer that is paused, or waits for someone, has no time to give and no button.

Out of the lab:

- **Notebook page.** A session as a clean PDF for a lab notebook, with every number as recorded.
  - Built: opened from an ended session and shown before it is shared. Results keep six digits, not
    the four on screen. Brain dumps are left out, and the page says how many.
- **Gel detective.** Two gel photos side by side with your notes on each. It does not interpret
  the bands.
- **Freezer map.** Draw your boxes, tap a spot, find that tube. Personal, not a team inventory.
  It uses the same grid as the place keeper.
- **Thaw reminders.** A nudge the night before, from what you planned and marked as frozen.
  - Built, in Plan my day, and off until it is turned on. One notification at the time they set, for
    protocols in the plan that have not begun. It says nothing about how long to thaw.

Just for fun:

- **Erlen's shelf.** Little labware friends to unlock, such as a nervous pipette and a dramatic
  centrifuge. Never lost, never tied to a streak, and never a reason to rush a step.
- **Incubation games.** About a minute each, such as balancing the centrifuge. A timer that ends
  always comes first.
- **Bench bingo.** "Dropped a tip box", "someone took my pipette", "it worked the first time".
- **Excuse generator.** Silly excuses for when your advisor asks about the data. Obviously jokes,
  and never saved in a record.

## Third batch from the user, 22 December 2026: fit how labs already work

The user approved all of these. Build the first four first, once bench sessions and saved
protocols exist.

1. **Voice notes.** "Hey Erlen, remember this" and then just talk. The words go into the session's
   record with the time and the step you were on. Erlen reads back a short confirmation, and
   "scratch that" removes it. Keeping the sound as well is a choice, off by default and stored on
   the phone, so a badly heard word can be checked. Nothing in a note is ever acted on.
2. **Printed protocols.** Photograph the page taped above the bench, and Erlen turns it into steps.
   The person checks every step against the photo before the first run. Numbers and units are
   copied as printed, and anything unclear is marked and asked about.
   - Later. The user put camera features off on 23 December 2026. A first version is parked on the
     branch `claude/printed-protocols` and is not in the app.
3. **Same as last time.** Repeat a past session with its protocol, volumes and timers, then change
   what is different. It shows what it copied before starting.
   - Built (23 December 2026), from a protocol's page and from a past session that has steps of a
     finished run. The steps come as they were in the end, with changes made on the way. If the saved
     protocol is different now, each difference is listed and the person picks which steps to use.
   - Calculations and separate timers come along to look at and to start. They are not written into
     the new record, because nobody has worked them out again. A session without a protocol cannot
     be repeated yet. Calculations made by touch are not in the record, so they are not copied.
4. **Before you leave.** A quick check of your own list, such as gel box off, cells back in, samples
   in the freezer. Offered when a bench session ends.
   - Built for touch: the list starts empty and holds only what the person writes. It shows up at
     the end of a session, and is changed there or in Plan my day. An empty list asks once whether
     to make one. The ticks are not recorded.

At the bench:

- **Glove notes.** One giant scratchpad that opens at once and saves to the session.
  - Built: the Note button during a session opens it. Closing it saves it. Tags and topics are one
    tap away, on the usual note page.
- **Tube labels.** *(built, in My stocks)* "Miniprep, 1 to 12" makes a short numbered list to copy onto the caps.
  The same tubes can go on a plate as its samples, and the samples of a plate can be listed as labels.
- **Shared equipment card.** "Centrifuge done at 2:40, mine's the blue rotor", to show or share.
  Built as one thing with the handoff card.
- **Leaving the bench.** "Getting coffee" says how long you have before something needs you.
  - Built for touch, on the Timers tab while there is something to count. It counts to the end of
    the step a timer is on, or to the next hold if a thermocycler is cycling. Paused timers and
    waits nothing is timing are named and not counted.
- **Two experiments at once.** Each gets a color and a name, and keeps its own timers, tubes and
  notes. Never by color alone.

Remembering for you:

- **Kit setup.** *(built: My stocks, Kits)* Note "ethanol added" and the date when you open a kit. Erlen shows it next time.
  By voice: "ethanol added to the miniprep kit" or "I opened the miniprep kit", read back with the day before it
  is saved. "When did I open the miniprep kit?" answers only from what was written down.
- **Expiry and thaw counts.** *(both built, on each bottle; kits have an expiry date too)* Tap a stock each time it is thawed. The person sets the limits, and
  Erlen never says a reagent is still good.
- **Monday catch-up.** Where you stopped, and what is still in the incubator.

Writing it up:

- **Methods draft.** A session as plain sentences, using only what was recorded, with gaps marked.
- **Lab meeting recap.** The week's sessions, photos and notes on one page.
  - Built: the last 7, 14 or 30 days, with gaps in the notes listed under a heading of their own. Lines
    can be left out. No model is used, because every line is already a fact or the person's own words.
    Photos are still to come.

### Smarter with use (approved by the user, 22 December 2026)

The model handles language, and our own code handles numbers and science.

- **Ask your notebook.** "What annealing temp worked last time?" Search finds matching entries in
  the person's own sessions first, and the model may only phrase what was found. Every answer shows
  the entry and date it came from. No match means it says so. It never answers from general
  knowledge. Without the model, it shows the matching entries.
  - Built without the model: a question in the Notebook's search shows the matching entries with their
    values and dates, and says when only some of the words were found.
- **Follow-ups.** "Now do that for 50 mL" and "what about the other one?" refer to the last thing
  done in this session. Erlen reads back the full request, and asks if more than one thing fits.
- **Learns your habits.** Suggests a value the person often uses, such as 250 mL for LB. It is plain
  counting on the phone, with no model. A suggestion is marked as one, is never filled in silently,
  and can be cleared or turned off in Settings.
  - Built for touch, in the calculators, and on at first. The last 12 values of a field are kept, for
    each calculator and reagent. One used at least three times, and at least half the time, is offered
    under the empty field. Only choices count, such as a volume or a target. Readings, counts and stock
    strengths never do. The switch is in Settings, My lab, Usual units.
- **Tidy voice notes.** Pulls out the sample, the problem and what to do next. The exact words stay
  underneath and are what the record keeps.

### Fourth batch from the user, 22 December 2026

The user approved all of these.

Catching mistakes:

- **"That looks off" (core).** A gentle line next to a result when a volume is too small to pipette
  well, or the volumes add up to more than the tube holds. It uses the pipette ranges and tube
  sizes the person entered, and says nothing when it has none. It never blocks a result or
  changes a number.
  - Built: it compares with the largest tube size entered, since nobody has said which one is in use.
    Plates and culture vessels are left out, because what goes in them is not one tube.
- **Pipette picker.** Enter your pipettes and their ranges once, and each volume names the one to
  use. If two fit, it says both.
  - Built: a page to enter them, with an optional name and plunger color. The color is only ever the
    one the person picked, since codes differ between makers and labs. Its name is always written out.
    An old record in the Notebook does not name a pipette.
- **Balance the rotor.** Enter the rotor's places and how many tubes you have, and see where they
  go. If they cannot balance, it says to add a balance tube of equal mass. Check the layouts by
  hand, and point to the rotor's manual.
  - Built (23 December 2026), on the Tools page, for one ring of 2 to 48 evenly spaced places. Every
    layout is checked with whole numbers, not decimals, before it is shown. Every size was compared
    with a search through all ways to fill it. The app remembers the rotor and never the tubes.
- **Change one thing.** Two runs side by side, with only the differences shown.

Saving thinking:

- **Bench math line.** Type "3 x 1.5 mL + 10%" and get an answer with its unit. It shows how it read
  the line, and refuses to add units that do not go together.
  - Built (23 December 2026), at the top of the calculators on the Tools page. Multiplying and
    dividing go first, and a percent after a plus or minus is of everything before it. The parentheses
    under the answer show that. "5 m" is refused, because it could be meters, minutes or molar.
- **What can I make?** *(built, in Tools and My stocks, as Recipes)* Checks a buffer from your own recipes against your stocks, and lists what is
  missing. Recipes that ship with the app need a cited source.
- **Protocol swap.** Send a protocol file by AirDrop or the share sheet, with no account. The other
  person looks it over before saving it. Notes and past runs are not included.
  - Built: "Send a copy" in a protocol's menu. The steps, the materials and the notes that are part of
    the protocol go. Notes written during a run, past runs and the star stay.

Extras, just for fun:

- **Lab weather.** "Cloudy with a chance of contamination." Always made up, and never a real warning.
- **Erlen's diary.** One line about your day, written by the flask from what was recorded.
- **Victory stamp.** "IT WORKED" across a session page. It covers no numbers, and can be taken off.

### Fifth batch from the user, 23 December 2026

The user approved all of these, as parts of the places in "Where everything lives" and not as
separate features.

- **Stagger my samples** (timers). A start and a stop signal for each of several samples that need
  the same time, with a gap the person sets. If two moments would collide, it says so first.
  - Built for touch, in Timers: up to 24 samples. It is one timer, so pausing holds them all. A stop
    and a start less than one gap apart is a collision, and it offers how many fit in one round.
    Timers that end within a minute of each other are pointed out under the timers.
- **Fits in the gap, batch it** (plan my day). What fits in a wait, and what is being made twice.
  - Built for touch, in Plan my day. Fitting things into waits is part of the plan itself now, so the
    card for it is gone. Materials and steps that two protocols share are behind Options. They are
    matched by name, and their amounts are shown as written and never added up.
- **What changed, contamination trail, "is this normal?" album** (compare). Lists differences and
  shared stocks, and shows the person's own photos side by side. It never names a cause.
  - Built: two runs of one protocol, opened from a session. It lists steps, outcomes, numbers and notes
    that differ, and the saved bottles both sessions used. Photos are still to come.
- **Shadow mode** (add a protocol). Records someone showing a protocol and drafts steps to check.
  Everyone present agrees first, a sign shows it is recording, it is started by hand, and the
  sound is deleted once the steps are checked unless kept. Anything unclear is marked.
- **Explain this step** (protocols). The "why" the person or their mentor wrote.
  - Built: a Why field on each step. While following, "Why this step?" unfolds it, and a step without
    one shows nothing. Erlen never writes one. It is not read aloud and not in a session's record.
- **Ask-my-PI list, brain dump** (notes). Both are notes with a tag. The exact words are kept.
- **Count with me, read it back** (tubes and plates). Tap to count with a buzz every ten and undo,
  or hear the plate plan one well at a time.
  - Counting is built (23 December 2026), on the Tools page. The count is saved on every tap, and goes
    in the Notebook after Finish. Reading the plate plan aloud is not built.
- **Tip jar, lab horoscope, Erlen's side-eye** (fun). The side-eye is a look, never a message.

### Camera and on-device AI

The user wants these used where they help: printed protocols, snap the label, voice notes, the
methods draft and the recap.

- Reading text from a photo uses Apple's on-device text recognition. Sorting it into steps, and
  drafting sentences, uses Apple's on-device model where the phone has it. Nothing is sent
  anywhere, and Private Cloud Compute is not used.
- Every number and unit in the result has to be in the photo or the record. Anything else is
  dropped and asked about.
- Results are drafts until the person has checked them, and the original photo is kept.
- Each feature works without the model, with more typing.

## More calculators (stage 2)

All but the ones marked [phase 1] have a form (23 December 2026). A melting temperature needs the
strand and sodium concentrations typed in, because the app has no usual values for them. The recipe
form brings back the last recipe, and does not keep a list of them.

- DNA, RNA and protein concentration from absorbance, with 260/280 and 260/230 ratios
- Ligation: insert mass from vector mass, lengths and molar ratio
- DNA mass to moles and copy number, given length
- Primer tools: GC content, reverse complement, length and melting temperature
- Primer resuspension: volume to add for a target stock concentration
- Cell counting with a hemocytometer, including the trypan blue dilution and viability
- CFU per mL from colony count, dilution and volume plated
- Transformation efficiency
- Doubling time and growth rate from two OD600 readings
- Restriction digest setup: DNA, enzyme, buffer and water volumes
- Agarose gel: mass of agarose for a percentage and volume
- Recipe scaler: enter a buffer recipe once, then scale it to any volume
- Protein standard curve: linear fit and unknowns read from it [phase 1]

## More voice commands (stages 3 and 4)

- Tally counter: "count" adds one, "undo" removes one. For colonies and cells.
- "What did I just add?" reads back the last log entry
- "How long is left on the digest?" reads a timer
- "Next step" and "repeat that" while a protocol runs
- "Repeat the last calculation for twenty mils"

## Timers and protocols (stage 5)

Built so far:

- **The library.** Search looks in names, notes and steps. Favorites come first. One "Add a
  protocol" button leads to paste, type or open a file, or writing it step by step. Rename,
  duplicate, delete and favorite are in one menu, the same on the list and on the page.
- **Quick add.** One step per line. Numbers, bullets and check boxes come off the front, the first
  Markdown heading becomes the name, later headings and lines under a list item become notes. The
  line itself is kept word for word. A numbered step that wraps is joined. "a.", "ii." and "1.2"
  become steps of their own, and "E. coli" keeps its E. A table becomes steps if its first column
  counts 1, 2, 3, and otherwise goes into the notes of the step above it. A materials list before
  the steps becomes the protocol's notes, and one tap on the check screen turns it into steps. If a
  step's number changes, the check screen shows the old one.
- **Files.** PDFs that contain real text, plain text, Markdown and RTF, from the file picker or the
  share sheet. Lines that a page broke in the middle of a sentence are joined, and nothing is left
  out. A PDF can have 25 MB and 100 pages, and pages without text are named on the check screen. A
  scan and a Word file get a message that says what to do. A file that arrives while another sheet
  is open waits until that one is closed.
- **Check the steps.** Every way of adding a protocol ends on this screen. A time, temperature or
  speed is filled in only if it can be read one way. "5-10 min", "every 5 min", "3 times for 5 min",
  "overnight", "5 m" and "at 37" are marked, with what they might mean to pick from, and nothing is
  saved until each is settled. A line can have several timers: "spin 1 min, then wait 5 min" has two,
  and "3 x 5 min" is one time done three times. Each is asked about on its own. The top of the
  screen says how many steps have a timer. One tap opens a timer to change it, removes it, or adds
  one. A time in a note is offered and never set by itself. Several timers in a step are saved as a
  timer program with a hold between them, so the next one waits for a tap. Volumes and concentrations are not read, only shown in the text.
- **The editor.** Steps can be added, changed, dragged, moved from a menu and deleted, with notes and
  an optional time, temperature and speed. A deleted step goes at once and can be undone for a few
  seconds. One save is one new version. rpm and × g are never turned
  into each other.
- **Following by touch.** One step at a time in large type, with next, back, skip and do it again.
  A step's timer is a normal timer, started by a tap, and it keeps going after the step is done. It is
  the largest thing on the page. When it ends the page says what comes next and waits for a tap. A
  setting, off at first, starts the timer when its step opens.
  "Something went wrong" saves a note, with or without starting the step again. A step marked done
  by mistake can be reopened. Every tap is saved, so the place is kept if the phone locks or the app
  closes, and a protocol has one run under way at a time.
- **Get ready.** The app looks ahead for ice, preheating, prewarming, chilling and thawing, and for a
  saved temperature above 25 °C or below 20 °C. These are fixed rules on the step's own words and
  numbers. "Remove from ice" and "do not preheat" don't count. The check screen and the step editor
  show what was found as small marks, which can be changed, removed or added in the person's own
  words. Each kind has a reminder time, 10 minutes until it is changed. If every step up to then has
  a time and the timer is running, the step page gives the clock time to start. If one has none, it
  is said as the last such step starts, with no time. "Got it" counts for that run only.
- **Around a run.** The first step offers a list of what the protocol names, to tick off, with how
  long the timed steps add up to and how many steps have no time. A step shows the note written on it
  in an earlier run, word for word, with its date. The last page asks how it went and keeps the note
  with the run. `RunCues` gives the same lines for Erlen to say, including a heads up two minutes
  before a timer of four minutes or longer ends.
- **Changes during a run.** Steps still to do can be changed, moved and added. They belong to that run
  only. The last page offers to save them to the protocol or as a new one.
- **The record.** A run keeps its steps, times, notes and changes, also after its protocol is deleted.
  During a bench session, each settled step and note goes into the session too.
- **Ready-made protocols.** 84 in all eight fields, converted from the user's guide of common protocols
  by field. One button on the Protocols page opens the list, with the person's fields first and a
  search. Opening one makes the person's own copy, with its source on the page. The copy can be edited,
  deleted and put back as it was when opened. Each names its
  source. The user or someone who has run the protocol reviews it before a release.

Not built yet: voice for protocols and
changing a program with temperatures or cycles. If a step is reopened, a session keeps the line that said it
was done.

The plan:

- Follow-along mode for any saved protocol. It reads each step aloud, starts that step's
  timer if it has one, and waits for "next".
- While following: "repeat that", "go back", "skip this", "pause", "where am I?" and "what's
  next?". Skipped steps are marked as skipped in the record.
- The screen shows the current step in large type, with the next step and progress below
- Leaving the app or locking the phone keeps your place in the protocol
- Quick add: type or paste the protocol you are about to run, one step per line, check the
  steps, then start. Saving it for next time is one tap.
- Saved protocols: a library on the device, with search, favorites and recently run
- Protocol editor: create, rename, duplicate and delete protocols. Add, edit, reorder and
  delete steps. Each step has a name, notes, and an optional time, temperature and speed.
- Start a saved protocol by voice: "start my miniprep"
- Editing a saved protocol never changes a run in progress or a past record. The session
  log keeps a copy of the steps as they were run.
- Edit at any point in a run, whether or not something went wrong: change a step's time,
  temperature or notes, add a step, reorder the steps still to come, or redo a step
- After an edit, choose whether to keep it for this run only or save it to the protocol.
  This run only is the default.
- "Something went wrong" adds a spoken note to the current step and offers redo, skip or
  carry on. It records what happened and does not advise on how to rescue the experiment.
- The record shows the planned step next to what was actually done
- When a run ends, offer to save its edits to the protocol or as a new copy
- Saving needs the SwiftData container in stage 5, for protocols and PCR programs. Stage 6
  adds sessions to the same container.
- Protocol checklists, so a skipped step is visible
- Preloaded protocols, ready to run on first launch. See "Preloaded protocols" below.
- PCR view with the temperature steps and the current cycle
- Time course reminders: "remind me to take an OD every thirty minutes, six times". Built by touch, on
  the same page as other reminders. iOS holds 64 notifications per app, so the next 15 are set at a
  time and the page says how many wait until the app is opened again.

## Preloaded protocols (stage 5)

A built-in library, sorted by toolkit, so a new user can start something in the first
minute.

Phase 0:

- Molecular: PCR, colony PCR, restriction digest, ligation, Gibson assembly, agarose gel,
  miniprep, heat shock transformation, making LB and LB agar plates
- Microbial culture: overnight culture, streak plate, glycerol stock, serial dilution and
  plating for CFU, growth curve, IPTG induction
- Cell culture: passaging adherent cells, thawing cells, freezing cells, cell counting

Phase 1: SDS-PAGE, Western blot, Bradford or BCA assay, immunofluorescence staining, TLC.

How they work:

- The original stays as shipped. Editing makes the user's own copy, and "reset to
  original" is always there.
- Stored as a versioned data file, like the lexicon, so people can contribute
- Every time, temperature, speed, volume and concentration has a cited source, shown on
  the protocol screen. If there is no source, the step says "set from your kit or lab
  protocol" and asks before the run starts.
- Values that depend on the enzyme, kit, strain or cell line are marked as such. The app
  asks for them and does not assume. PCR extension time and annealing temperature are
  examples.
- Steps are written in our own words. Do not copy text from kit manuals, papers or
  protocol sites. Check the license of any source before using more than its facts.
- Steps with a known hazard, such as ethidium bromide, UV light or liquid nitrogen, say
  so and point to the lab's own safety rules
- The user or someone who has run the protocol reviews it before it ships
- App updates never overwrite a user's copy

## Record (stage 6)

- Photos of gels, plates and tubes attached to a log entry, stored on the device
- Plate map for 6, 12, 24, 48, 96 and 384 wells: label wells, then export
- Growth curve chart built from the OD readings logged in a session [phase 1]
- Tags and search across past sessions [phase 1]
- Tube label text: name, date and concentration from a calculation

## Bench buddy (stage in brackets)

Small things that remove a daily annoyance. If one needs its own settings page, it is too
big.

- Plate place keeper [5]: say "next" after each well. The app reads the next well, sample
  and volume, and marks the last one filled on the plate map. "Back" undoes one.
- Master mix tick-off [5]: reads each reagent and volume, and marks it added on "next"
- "Hold my place" and "where was I?" [5]: works in a plate, a mix or a protocol
- Before you start [5]: a short list per protocol of what to thaw, preheat, chill or label
- Finish time [5]: "if I start now, when am I done?" Uses the step times, and says when
  steps have no time set.
- Timer clash warning [5]: says when two timers will end within a minute of each other
- Tomorrow reminders [5]: "remind me to take the plates out at nine". Built by touch, in Plan my day
  and Coming up, and by voice. By voice it is read back with the day and the clock time and waits for a
  yes. A time that is over today is offered for tomorrow, and "every" without a number asks how many
  times. "What are my reminders" reads the next ones, and without headphones only how many there are.
- Running low list [6, phase 1], built in My stocks: "we're low on filter tips" adds a line to a list you can share.
  "What are we low on" reads it out, and "are we low on tips" says if they are on it
- Loose ends [6, phase 1]: at the end of a session, lists timers still running, skipped steps and
  reminders set
- Quiet mode [4, phase 1]: a chime and haptic in place of speech, for shared rooms. Read-back
  before saving stays on screen.

## Fields

During onboarding the user picks one or more fields, or skips. The choice decides what
shows first: calculators, protocol templates, suggested phrases and vocabulary. It never
hides or locks anything, and it can be changed in settings.

Fields overlap, so they are built from shared toolkits. A field is a list of toolkits plus
a few extras. A tool lives in one toolkit and is never copied into a second.

Toolkits:

- Core: timers, protocols, notes, photos, dilutions, serial dilutions, molarity, percent
  solutions, buffer recipes, rpm to rcf, plate maps, tally counter, long-running items
  with a "check at" time
- Molecular: PCR, digests, ligations, gels, primers, minipreps, transformations, master
  mixes, DNA and RNA concentration
- Microbial culture: overnight cultures, incubator plates, OD600, growth curves,
  induction, CFU, media, antibiotic plates, streak and glycerol stock templates
- Cell culture: passage number, split ratio, seeding density, cell counts and viability,
  feeding reminders, confluence notes, transfection, thaw and freeze templates
- Protein [phase 1]: protein concentration, standard curves, SDS-PAGE, Western blots, purification
  fractions, dialysis
- Staining and imaging [phase 1]: fixation, wash series, antibody dilutions, slide and section
  labels, imaging notes
- Synthesis [phase 1]: reagent equivalents, limiting reagent, percent yield, reaction checks, TLC
  notes and Rf

| Field | Shown first | Also suggested |
|---|---|---|
| Microbiology | Core, microbial culture, molecular | Protein, staining and imaging |
| Cell culture | Core, cell culture, molecular | Protein, staining and imaging |
| Molecular biology | Core, molecular, microbial culture | Protein, cell culture |
| Protein and biochemistry | Core, protein, molecular, microbial culture | Cell culture |
| Chemistry | Core, synthesis | Protein |
| Microscopy and histology | Core, staining and imaging | Cell culture, molecular |
| Plant biology | Core, molecular, microbial culture | Staining and imaging, protein |
| Teaching lab | Core, molecular, microbial culture | Synthesis, staining and imaging |

Extras by field:

- Molecular biology: cloning plans that chain digest, ligation, transformation and
  miniprep
- Plant biology: germination and growth logs over days, light cycle notes
- Teaching lab: plain-language prompts, worked steps shown for each calculation

Picking several fields combines their toolkits. The user can also turn single toolkits on
or off in settings.

How it fits the stages:

- Stage 1: tag each lexicon term with the toolkits it belongs to, not the fields. The
  recognizer takes a limited list of phrases, so the active toolkits decide which terms go
  in first. Check the current limit in Apple's documentation.
- Stage 2: the extra calculators above: seeding density and split ratio. Equivalents,
  yield and Rf come in phase 1.
- Stage 5: templates and long-running items. An incubator item has a name, a start time and
  a "check at" time the user sets. The app never claims a culture is ready.
- Stage 7: the onboarding question, one screen, added to the walkthrough

No field covers patient samples, diagnosis or dosing, including animal dosing.

## New to research mode (phase 1)

For someone's first months in a lab. Offered at onboarding next to the field question, and
can be turned on or off in settings at any time.

Lessons are short, a few minutes each, and most end with something to do at the bench:

- Working safely: protective equipment, reading a safety data sheet, labels, waste, what
  to do after a spill. Always points to the lab's own training.
- Basic technique: pipetting, choosing the right pipette, balancing a centrifuge, using a
  balance, labeling tubes, making a solution
- Sterile technique: working near a flame or in a biosafety cabinet, what counts as
  sterile, spotting contamination
- Bench math: units, dilutions, molarity, with practice problems
- First techniques: streaking a plate, running a gel, a miniprep, passaging cells
- How research works: asking a question, controls, replicates, changing one thing at a
  time, keeping a good record, reading a paper, what to do when an experiment fails
- Lab life: asking for help, preparing for a meeting, sharing equipment

How it changes the rest of the app:

- Protocols show a "why" under each step, common mistakes, and what it should look like
- Calculators show the working
- Unfamiliar words can be tapped, or asked aloud: "what does resuspend mean?" Answers come
  from a glossary in the lexicon data, not from a chatbot.
- A practice run walks through a protocol with no samples and shortened timers. The log
  marks it as practice.
- A checklist of techniques to practice with a mentor. The app never certifies anyone.

Rules:

- It does not replace safety training or supervision. The first screen says so, and so
  does every safety lesson.
- Content works offline, has cited sources, is written in our own words, and is reviewed
  by someone with lab teaching experience before release
- Plain and friendly, never talking down

Phase 0 groundwork: preloaded protocols have optional "why", "common mistakes" and "looks
like" fields, and lexicon terms have an optional definition. Fill them in when the source
is at hand.

## Left out on purpose

Lab management (team inventory, equipment booking, roles, a PI view), chat, social feeds,
paper reading, and advice on rescuing an experiment. Each is a separate app or breaks a
rule in `CLAUDE.md`. Friends and protocol sharing are phase 1.5 in `docs/PLAN.md`.

## Fun (phase 1, except items marked phase 0)

- A short closing summary for each session: tubes made, cycles run, colonies counted
- Phase 0: haptics and a small animation when a long run finishes, off with Reduce Motion
- A choice of read-back voice
- Phase 0: fun lines for finished runs, empty screens and waits, on by default with a
  setting to turn them off. Never in numbers, warnings or the record. See `docs/COPY.md`.
- Personal bests, such as most colonies counted or longest protocol. No streaks that nag.

## Lock Screen and Dynamic Island timers (stage 5, approved by the user)

- Live Activities show running timers on the Lock Screen and in the Dynamic Island. They
  need a widget extension target, added in stage 5.
- Started and updated by the app only. No push updates, because those need a server.
- They are a display layer, like the in-app countdown. The scheduled notifications still
  do the alerting.
- Show the countdown with the system's own timer text, so it keeps running while the app
  is suspended.
- A suspended app cannot update other content, such as the PCR cycle number. Show the
  end time and total cycles, and never show a cycle number that may be out of date.
- iOS limits how long a Live Activity can run. Check the current limit in Apple's
  documentation and handle longer runs, such as overnight cultures, with notifications.
- Handle Live Activities being turned off in Settings, and phones with no Dynamic Island.
- Built, and not seen on a phone yet. One display for all timers, with the three most pressing. Each
  has a countdown, the time it ends and total cycles. Named steps, such as staggered samples, are
  listed with their clock times, so the list stays true while the app is suspended.
- Apple ends a Live Activity after eight hours. A timer that ends later than that is left out until
  the app is opened within eight hours of its end. Its alert is not affected. Opening the app also
  renews a display that would run out too early.
- Swiping the display away keeps it away until another timer starts.

## Fitting in with a lab's own system

Many labs already keep protocols and storage somewhere, such as Notion, Benchling, a shared
spreadsheet or a binder. Erlen is for the bench and does not replace any of them.

First, files and sharing, which need no network or account:

- Bring a protocol in by pasting, sharing or opening a text or Markdown file, then check the steps.
  It uses the same checking screen as printed protocols.
- Bring in a list by pasting it. Built, see below. Opening a CSV file and remembering a lab's columns
  are not built.
- Send a finished session out as text to paste, Markdown or PDF.
- Test it with made-up files in the shapes these systems export. Never put a real lab's protocols
  or storage list in the repository.

### Pasting a list (built, not seen on a phone yet)

- "Paste a list" is on the add screen of bottles, kits and locations, under the add button of the
  running low list, and in a new recipe, a new mix, a plate without samples, to-dos, questions for the
  PI and the Before you leave list. It goes away once something is typed there.
- It reads a copied Notion table or spreadsheet (tabs), Markdown tables, CSV with quotes, bullets,
  boxes to tick, numbers and plain lines. A title row is matched by common names, in any order.
- The check screen shows each row as it was understood. The person can change what a column is, skip
  rows and fill in what is missing. Nothing is saved while a row still needs something.
- Asked, never guessed: a date such as 03/04/26, a number without a unit, % without w/v or v/v, and
  numbers such as 1,000 or 5-10. A row for something that is saved already starts skipped.
- What fits no field goes in the note with its column title, or is listed as not added. New locations
  are made if the person leaves that on. One Undo takes the whole list back, except for to-dos,
  questions and a recipe that is still being written.
- At most 300 rows and 100,000 characters at a time. The screen says so if a list is longer.
- Kits have a list of what is in them and a note. Running low items have a note.
- The reader is `Core/Parsing/Paste`, with one plan for each kind of list. `Features/Paste` has the screens.

## Needs a decision before building

- A direct connection to Notion or another system. It would be the first feature to use the network,
  so it needs the user's yes and a change to the rules in `CLAUDE.md`. If built: off by default, only
  the pages the person picks, a copy on the phone for offline use, and a question before anything is
  changed there. Someone using a lab's workspace may need the lab's permission.
- Siri and Shortcuts. The action would start in Siri, so check what leaves the device
  before promising that nothing does.
- Apple Watch timers. A second app target.

## Rules for anything on this list

- Every constant needs a cited source: extinction coefficients, melting temperature
  parameters, average base pair mass, hemocytometer chamber volume. If the source is not
  certain, leave the value empty and ask.
- Melting temperature, OD and absorbance results are estimates. Label them that way.
- Preloaded protocols follow the rules in their own section. No uncited times,
  temperatures or amounts.
- Every calculator gets a hand-checked worked example.
