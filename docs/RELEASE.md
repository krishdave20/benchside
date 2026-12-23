# Getting into the App Store

What has to be true before 1.0, and the text for the store page. The owner decides when it goes up.

## Done in the app

- Privacy manifests for the app and the timer widget. The app collects nothing and tracks nothing.
  `StoreReadyTests` fails if the manifest goes missing.
- The encryption question is answered in `Info.plist`: only checksums, so no.
- Every permission says what it is for, and the app works with all of them refused.
- The privacy policy opens from Settings, About Erlen. So do the credits and licenses.
- The account is a page on the phone. It can be deleted in the app.
- Research and teaching use only, said in About Erlen.

## Only the owner can do

- Join the Apple Developer Program (99 USD a year).
- Make the app's record in App Store Connect, with the bundle ID `dev.benchside.Benchside`. It
  cannot change after the first upload.
- Check that nobody holds "Erlen" as a trademark for software.
- Give a way to reach a person. The store page needs a support page with real contact details, and the
  website has none yet.
- Have someone who works in the field check each ready-made protocol, or leave out those nobody has.
- Read real lines aloud (Settings, Voice, "How well Erlen hears me"). All scores so far come from
  computer voices.
- Decide on a beta with other labs through TestFlight first. This is the best test there is.

## Before each upload

1. Every test passes on the Mac and on a phone.
2. Build the Release version, not only Debug, install it on a phone and open it.
3. Look at every main screen in light, dark, a small phone and the largest text.
4. Go through the welcome from a fresh install, with every permission refused and then allowed.
5. Check that the store page and the website say only what the app does.

## Store page

Name: `Erlen: Lab Bench Companion`

Subtitle: `Timers, lab math and notes`

Keywords: `lab,protocol,timer,dilution,molarity,pcr,master mix,biology,chemistry,notebook,buffer,plate,research`

Promotional text:

> Hands full? Say "Hey Erlen" and get the timer, the math or the next step without taking your gloves off.

Description:

> Erlen is a flask with opinions, and a bench companion for people who work in a lab.
>
> Follow a protocol one step at a time, by tapping or by talking. Start timers that show on the Lock
> Screen. Work out a dilution, a master mix, a gel or a spin speed, and see the formula with every answer.
> Say a note while you pipette, and find it later with the time next to it.
>
> Keep what you own in one place: your bottles, where they are down to the spot in the box, and what's
> running low. Paste in a protocol you already use. Export your record as Markdown, CSV or PDF for
> whatever notebook your lab keeps.
>
> Erlen never goes online. Speech is turned into text on your phone, there's no sign-in, and what you
> save stays with you. It works in the cold room, where there's no signal anyway.
>
> For research and teaching. Not for clinical or diagnostic use, or for dosing people or animals. Check
> every number before it goes in a tube.

Category: Productivity, then Education. Privacy label: Data Not Collected.

Notes for the reviewer:

> No sign-in is needed. Everything works by touch and by typing if the microphone is refused. To try the
> voice: on Bench, tap the microphone and say "Set a timer for five minutes" or "Dilute 5 molar to 500
> millimolar in 50 milliliters". Hands-free listening is off until it's turned on, or until a bench session
> is started, and a line on screen shows when the microphone is open.
