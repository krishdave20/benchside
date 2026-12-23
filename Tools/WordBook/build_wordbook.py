"""Packs a pronunciation dictionary into the word books that the app reads.

    python3 -I Tools/WordBook/build_wordbook.py <folder with us_gold.json and gb_gold.json> <output folder>

The input is the gold dictionaries of misaki 0.9.4. The silver ones are left out on purpose. Their
license file says Apache-2.0, but they look like the output of espeak-ng, which is under the GPL.
See THIRD_PARTY_NOTICES.md.

The file, with all numbers little-endian:

    "EWB1", the number of words, the number of blocks (4 bytes each)
    the number of symbols (1 byte), then each symbol as a Unicode scalar (4 bytes)
    where each block starts, counted from the end of this list (4 bytes each)
    the blocks, with 16 words each, sorted by their bytes

A word is: how many bytes it shares with the word before it, how many follow, those bytes, the
length of its sounds, its sounds. A sound is the symbol's place in the list, counted from 1. After
the usual sounds, a zero starts another reading: one letter for its role, then its sounds. No
sounds at all means that it is said letter by letter.
"""
import hashlib, json, re, struct, sys

HASHES = {
    "us": "dc414872a49a28ae6c141463d502fd945f3b2fde040484fdc47d00cc4612686f",
    "gb": "29e62f4b60261c88f7f3c2c7811ca3825978948090b72d2b27d565b729282f71",
}
ROLES = {"NOUN": "n", "VERB": "v", "ADJ": "j", "ADV": "r", "VBD": "d", "VBN": "p", "VBP": "o", "DT": "t", "None": "e"}
BLOCK = 16
# The vowel "ᵻ" belongs in endings such as -ed. The few words that have it anywhere else carry the
# mark of espeak, so they go. The app has its own entries for the ones it needs.
SUSPECT = re.compile("ᵻ(?!(z|d|dli|dnəs|ŋ|st|s)?$)")


def readings(entry):
    if isinstance(entry, str):
        return [("", entry)]
    return [("", entry["DEFAULT"])] + [(ROLES[k], v or "") for k, v in sorted(entry.items()) if k != "DEFAULT"]


def pack(words):
    symbols = sorted({c for entry in words.values() for _, sounds in readings(entry) for c in sounds})
    place = {c: i + 1 for i, c in enumerate(symbols)}
    rows = sorted((word.encode(), readings(entry)) for word, entry in words.items())
    blocks, starts, before = bytearray(), [], b""
    for number, (word, found) in enumerate(rows):
        shared = 0
        if number % BLOCK == 0:
            starts.append(len(blocks))
        else:
            while shared < min(len(word), len(before)) and word[shared] == before[shared]:
                shared += 1
        value = bytearray()
        for role, sounds in found:
            value += (b"\0" + role.encode() if role else b"") + bytes(place[c] for c in sounds)
        blocks += bytes([shared, len(word) - shared]) + word[shared:] + bytes([len(value)]) + value
        before = word
    return b"".join([
        b"EWB1", struct.pack("<II", len(rows), len(starts)), bytes([len(symbols)]),
        struct.pack(f"<{len(symbols)}I", *map(ord, symbols)), struct.pack(f"<{len(starts)}I", *starts), bytes(blocks),
    ])


def main(source, output):
    for accent, expected in HASHES.items():
        data = open(f"{source}/{accent}_gold.json", "rb").read()
        found = hashlib.sha256(data).hexdigest()
        if found != expected:
            sys.exit(f"{accent}_gold.json is not the file from misaki 0.9.4: {found}")
        words = json.loads(data)
        dropped = sorted(w for w, e in words.items() if any(SUSPECT.search(s) for _, s in readings(e)))
        for word in dropped:
            del words[word]
        packed = pack(words)
        name = "WordBook-" + {"us": "American", "gb": "British"}[accent] + ".words"
        open(f"{output}/{name}", "wb").write(packed)
        print(f"{name}: {len(words)} words, {len(packed)} bytes, left out: {', '.join(dropped) or 'none'}")


if __name__ == "__main__":
    main(*sys.argv[1:])
