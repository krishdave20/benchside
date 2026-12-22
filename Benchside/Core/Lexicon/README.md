# Lexicon

Lab vocabulary for speech recognition, as a Swift package. It has no dependencies.

- `LabLexicon.bundled()` loads the vocabulary.
- `terms(matching:)` finds terms by spoken form. It returns every match, because some words
  are ambiguous: "mikes" can mean µg or µL.
- `contextualStrings(for:)` returns up to 100 phrases for
  `SFSpeechRecognitionRequest.contextualStrings`, active toolkits first.

## Adding a term

Edit `Sources/Lexicon/Resources/terms.json`, then run `swift test`.

- `canonical`, `category` and `toolkits` are required. The rest is optional.
- Tag a term with toolkits, not research fields.
- Keep each bias phrase to one or two words. Leave the list out for words a recognizer
  already knows.
- A molecular weight needs a PubChem CID. List salts and hydrates as separate forms. If you
  are not sure of a weight, leave it out.
- A variant shared by two terms has to be added to the list in `LookupTests.swift`.
