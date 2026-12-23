"""Records practice clips with the Mac's own voices: python3 make_clips.py <output folder>

Each voice reads three files: the name, phrases that sound close to it, and ordinary text.
Nothing here is a real person, so scores from these clips say little about a real lab.
"""
import re
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

NAME = ["Hey Erlen", "Hey, Erlen.", "Hey Erlen!", "Hey Erlen?", "Hey Urlen", "hey Erlin", "Hey Erlenn", "Hey Airlen"]
CLOSE = [
    "Hey Aaron", "Hey Ellen", "Hey Allen", "Hey Karen", "Hey Siri", "Hey Helen", "Hey girl", "Hey there", "Hey Erica",
    "Hey early", "Hey Arnold", "Hey Alan", "Hey", "Erlen", "Erlenmeyer flask", "Her lens", "They earn it", "A learner",
    "Hey what's up", "Hey can you help", "Okay Ellen", "Say Erwin", "Early on", "Hey Marlon", "Hey Earl", "Hey Lynn",
    "Maryland", "They are learning", "Hay for the barn", "Hey listen",
]
SILLY = {
    "Albert", "Bad News", "Bahh", "Bells", "Boing", "Bubbles", "Cellos", "Wobble", "Good News", "Jester", "Organ",
    "Superstar", "Trinoids", "Whisper", "Zarvox",
}
LANGUAGES = {"en", "de", "nl", "sv", "da", "nb", "es", "it", "fr", "pt", "fi", "pl", "ro", "hr"}


def voices():
    listing = subprocess.run(["say", "-v", "?"], capture_output=True, text=True, check=True).stdout
    found = {}
    for line in listing.splitlines():
        match = re.match(r"(.+?)\s+([a-z]{2})_(\w+)\s+#", line)
        if match and match[2] in LANGUAGES and match[1].split(" (")[0] not in SILLY:
            found[match[1]] = f"{match[1].split(' (')[0]}-{match[2]}_{match[3]}"
    return found


def main(output, repository):
    text = " ".join(path.read_text() for path in sorted((repository / "docs").glob("*.md")))
    sentences = [s for s in re.split(r"(?<=[.!?])\s+", re.sub(r"[#*`|_\[\]()<>-]+", " ", text)) if 20 < len(s) < 200]
    jobs = []
    for number, (voice, label) in enumerate(voices().items()):
        ordinary = [sentences[(number * 14 + i) % len(sentences)] for i in range(14)]
        for kind, lines in {"name": NAME, "close": CLOSE, "text": ordinary}.items():
            pause = " " if kind == "text" else " [[slnc 900]] "
            jobs.append((voice, output / f"{kind}_{label}.wav", pause.join(line.rstrip() for line in lines)))

    def record(job):
        voice, path, words = job
        if not path.exists():
            subprocess.run(["say", "-v", voice, "-o", str(path), "--data-format=LEI16@16000", words], timeout=300)

    with ThreadPoolExecutor(2) as pool:
        list(pool.map(record, jobs))


if __name__ == "__main__":
    folder = Path(sys.argv[1])
    folder.mkdir(parents=True, exist_ok=True)
    main(folder, Path(__file__).resolve().parents[2])
