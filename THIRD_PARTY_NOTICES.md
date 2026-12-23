# Third-party notices

Erlen is MIT licensed, see `LICENSE`. It also contains the work of others, listed here.

## misaki

- What: the pronunciation dictionaries for American and British English, `us_gold.json` and
  `gb_gold.json`.
- Where from: the Python package `misaki`, version 0.9.4, by hexgrad.
  <https://github.com/hexgrad/misaki>
- License: Apache License 2.0, as its publisher states in the package. The full text is in
  `Tools/WordBook/LICENSE-misaki.txt`. The package has no NOTICE file.
- In the app as: `WordBook-American.words` and `WordBook-British.words` in
  `Benchside/Features/Voice/Natural/Words`.

What we changed:

- Both files are packed into a smaller format by `Tools/WordBook/build_wordbook.py`.
- 11 American entries are left out: dedans, deduce, deducible, deduct, deductibility, deductible,
  deduction, deductive, deductively, extended-play and hypothetico-deductive.
- `Sounds.swift` and parts of `SpokenWords.swift` follow misaki's rules for stress and for the
  endings -s, -ed and -ing. They are written again in Swift, with changes.

What we know about the origin: the publisher does not say where the word list and its
pronunciations came from, and we could not confirm it. The 11 entries we left out have a vowel
symbol that is typical of espeak-ng in the middle of the word. In the rest of the American file it
is only in endings such as -ed, which misaki's own rules make.

Not used: the silver dictionaries and the neural networks that come with misaki and its ports. The
silver dictionaries look like the output of espeak-ng, which is under the GPL. Nothing in Erlen is
copied or derived from them.

`HandWords.tsv` in the same folder is our own work, written by hand, and MIT licensed.

## Kokoro-82M

- What: the voice model and six of its voices.
- Where from: <https://huggingface.co/onnx-community/Kokoro-82M-v1.0-ONNX>, a conversion of hexgrad's
  <https://huggingface.co/hexgrad/Kokoro-82M>. `Tools/fetch-voices.sh` gets them. Not changed.
- License: Apache License 2.0, as its publisher states.

## ONNX Runtime

- What: version 1.28.0, by Microsoft, which runs the model. Not changed.
- License: MIT. Its license and its own third-party notices are in `Benchside/Resources/Licenses`.
