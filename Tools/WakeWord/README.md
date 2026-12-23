# "Hey Erlen" spotter

A small network that listens for the name: two convolutions, one LSTM and one output, 32,833
numbers in all. The app runs it in plain Swift (`WakeNetwork.swift`, `WakeSpotter.swift`), so
there is nothing to install on the phone.

## Train it

Needs a Mac, Python 3 with PyTorch and NumPy, and no network.

    python3 make_clips.py clips
    python3 train.py clips out

`make_clips.py` has the Mac's own voices read the name, phrases that sound close to it and
ordinary text. `train.py` adds echo, hood noise, hum and other voices, trains, and prints how
often the name was heard and how often something else set it off. Eight voices are only used for
those scores.

Copy `out/WakeSpotter.weights` to `Benchside/Resources`, and put the printed score for the test
tone in `WakeSpotterTests.swift`. That test fails if Python and Swift ever disagree.

## What it can't tell you yet

Every clip is a computer voice. Before the spotter is trusted on its own, it needs recordings of
real people saying "Hey Erlen" in a real lab, and hours of ordinary lab talk without it. Until
then it only helps the speech recognizer: a call counts when the recognizer writes the name, or
when the spotter hears it and the recognizer writes a greeting.
