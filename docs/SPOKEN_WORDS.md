# From words to sounds

The natural voices read phonemes, not letters. `SpokenWords` makes them from a line of text, on the
phone. The code is in `Benchside/Features/Voice/Natural/Words`. Nothing in the app uses it yet.

```swift
let words = try SpokenWords(accent: SpokenAccent(voice: "af_heart"))
let line = words.line(for: "Add 5 µL of Taq.")
line.phonemes  // "ˈæd fˈIv mˈIkɹəlˌiɾəɹz ʌv tˈæk."
line.guesses   // words that are in no list, and how they were read
```

Make it when a natural voice first speaks, on a background thread, and keep it. Do not make it at
launch.

## The steps

1. `TextCutter` cuts the line into numbers, letters and symbols.
2. `LabReader` turns those into words: "4 °C" into "four degrees Celsius", "MG1655" into "M G
   sixteen fifty five". Unit names come from the `unit.` entries in the string file. Text that the
   app already spells out passes through as it is.
3. `SpokenWords` looks up each word in `HandWords.tsv`, then in the dictionary, then without its
   ending. What is left is put together from known parts, spelled out, or guessed from its letters
   by `LetterSounds`.

A sentence longer than the model takes is cut in `PhonemeTokens.sentences`.

## Adding a word

Add a line to `HandWords.tsv`. The top of the file explains the columns. A test fails if a word of
the app or the lab lexicon is guessed, and names the word.

## The dictionary

`WordBook` is the protocol, with one method. `PackedWordBook` reads the files made by
`Tools/WordBook/build_wordbook.py`. Another dictionary needs a type with that method, or its words
in the same format. Its sounds have to be in the alphabet of the Kokoro voices.

The files are mapped, so a lookup reads only a few pages of them. `THIRD_PARTY_NOTICES.md` says
where they come from and which other files must not be used.

## Limits

- Cues from nearby words choose between "to record" and "the record". They are simple and can be
  wrong.
- A name that a person typed is a guess. Names from outside English are often wrong.
- "1:30" is a time after a word such as "at" or "for", and a ratio otherwise.
