"""Trains the "Hey Erlen" spotter: python3 train.py <clips> <output folder> [steps] [minutes]

With `minutes` it stops after that long, saves its place, and exits with code 3. Run it again to
go on from there.

Some voices are never trained on, and every score printed at the end is for those.
"""
import random
import sys
import time
import wave
from pathlib import Path

import numpy as np
import torch

from sound import HOP, RATE, WINDOW, Spotter, frames

HELD_OUT = {"Samantha", "Rishi", "Moira", "Fred", "Reed", "Shelley", "Karen", "Tessa"}
STRIDE = 10  # frames between answers, so ten answers a second


def load(path):
    with wave.open(str(path)) as file:
        return np.frombuffer(file.readframes(file.getnframes()), np.int16).astype(np.float32) / 32768


def phrases(sound):
    """The start and end of each phrase, split where there is a long silence."""
    loud = np.flatnonzero(np.abs(sound) > 0.004)
    if len(loud) == 0:
        return []
    breaks = np.flatnonzero(np.diff(loud) > 0.6 * RATE)
    return list(zip(loud[np.r_[0, breaks + 1]], loud[np.r_[breaks, len(loud) - 1]]))


def read(folder):
    sets = {part: {"name": [], "close": [], "text": []} for part in ("train", "test")}
    for path in sorted(Path(folder).glob("*.wav")):
        kind, voice = path.stem.split("_", 1)
        try:
            sound = load(path)
        except (wave.Error, EOFError):
            continue
        part = "test" if voice.split("-")[0] in HELD_OUT else "train"
        if kind == "text":
            sets[part]["text"].append(sound)
        else:
            found = phrases(sound)
            # A voice that ran two phrases together would be labelled wrongly.
            if kind == "close" or len(found) == 8:
                sets[part][kind] += [sound[max(0, a - 800): b + 800] for a, b in found if b - a > 0.15 * RATE]
    return sets


def cut(sound, end):
    """The window of sound that ends at `end`, with silence where there is none."""
    piece = np.zeros(WINDOW, np.float32)
    a, b = max(0, end - WINDOW), min(end, len(sound))
    if b > a:
        piece[a - (end - WINDOW): b - (end - WINDOW)] = sound[a:b]
    return piece


def example(clips, wanted):
    """One window, and whether it ends just after the name."""
    def speech(seconds):
        source = random.choice(clips["text"])
        start = random.randrange(max(1, len(source) - int(seconds * RATE)))
        return source[start: start + int(seconds * RATE)]

    if not wanted and random.random() < 0.45:
        return cut(speech(2), random.randrange(RATE // 2, 2 * RATE))
    clip = random.choice(clips["name" if wanted or random.random() < 0.35 else "close"])
    is_name = any(clip is c for c in clips["name"]) if not wanted else True
    before = speech(random.uniform(0.3, 1.2)) if random.random() < 0.5 else np.zeros(random.randrange(RATE), np.float32)
    after = speech(1) if random.random() < 0.6 else np.zeros(RATE, np.float32)
    end = len(before) + len(clip) - 800
    if wanted:
        end += random.randrange(-300, int(0.3 * RATE))
    elif is_name:  # Only part of the name has been said.
        end = len(before) + int(len(clip) * random.uniform(0.2, 0.6))
    else:
        end += random.randrange(-800, int(0.3 * RATE))
    return cut(np.concatenate([before, clip, after]), end)


def roughen(sounds, voices):
    """Puts clean clips in a lab: distance, echo, hoods and fans, hum, and other people."""
    count, length = sounds.shape
    # A power of two is many times faster, and leaves half a second for the echo.
    size, tail = 32_768, 8_000
    level = sounds.pow(2).mean(1, keepdim=True).sqrt() + 1e-4
    pitch = torch.fft.rfftfreq(size, 1 / RATE)
    spectrum = torch.fft.rfft(sounds, size)
    # A random tilt stands in for different microphones and distances.
    spectrum = spectrum * (1 + pitch / 1000) ** (torch.rand(count, 1) * 1.2 - 0.7)
    fade = torch.exp(-torch.arange(tail) / (RATE * (0.02 + 0.1 * torch.rand(count, 1))))
    echo = torch.randn(count, tail) * fade
    echo = echo / echo.pow(2).sum(1, keepdim=True).sqrt() * torch.rand(count, 1) * (torch.rand(count, 1) < 0.6)
    echo[:, 0] += 1
    sounds = torch.fft.irfft(spectrum * torch.fft.rfft(echo, size), size)[:, :length]
    noise = torch.fft.rfft(torch.randn(count, size)) * (1 + pitch / 100) ** (-1.6 * torch.rand(count, 1))
    noise = torch.fft.irfft(noise, size)[:, :length]
    moment = torch.arange(length) / RATE
    for harmonic in (1, 2, 3):
        noise = noise + torch.rand(count, 1) * noise.std() * torch.sin(2 * torch.pi * 60 * harmonic * moment)
    babble = voices * (torch.rand(count, 1) < 0.25)
    for other, low, high in ((noise, 0, 30), (babble, 5, 20)):
        quieter = 10 ** (-(low + (high - low) * torch.rand(count, 1)) / 20)
        size_now = other.pow(2).mean(1, keepdim=True).sqrt()
        sounds = sounds + other / (size_now + 1e-6) * level * quieter * (size_now > 1e-6)
    return (sounds * 10 ** (torch.rand(count, 1) * 1.8 - 1.5)).clamp(-1, 1)


def scores(model, sound):
    features = frames(torch.from_numpy(sound))
    if len(features) < 150:
        return torch.zeros(0)
    windows = features.unfold(0, 150, STRIDE).transpose(1, 2)
    with torch.no_grad():
        return torch.cat([torch.sigmoid(model(part)) for part in windows.split(512)])


def fires(answers, threshold):
    """Two answers in a row, then quiet for two seconds. The app does the same."""
    count, last, index = 0, False, 0
    while index < len(answers):
        now = bool(answers[index] > threshold)
        if now and last:
            count, last, index = count + 1, False, index + 20
        else:
            last, index = now, index + 1
    return count


def test(model, clips):
    random.seed(1); torch.manual_seed(1); np.random.seed(1)
    model.eval()
    silence = np.zeros(int(1.6 * RATE), np.float32)
    def noisy(sound, decibels):
        if decibels is None:
            return sound
        rumble = np.convolve(np.random.randn(len(sound)), 0.9 ** np.arange(40), "same")
        voiced = sound[np.abs(sound) > 0.004]
        return (sound + rumble / rumble.std() * voiced.std() * 10 ** (-decibels / 20)).astype(np.float32)
    heard = {n: [scores(model, noisy(np.concatenate([silence, c, silence[:8000]]), n)) for c in clips["name"]]
             for n in (None, 10, 5)}
    close = [scores(model, np.concatenate([silence, c, silence[:8000]])) for c in clips["close"]]
    text = [scores(model, noisy(c, n)) for c in clips["text"] for n in (None, 10)]
    hours = sum(len(t) for t in text) * STRIDE * HOP / RATE / 3600
    print(f"held-out voices: {len(clips['name'])} names, {len(clips['close'])} close phrases, {hours:.2f} h of other speech")
    for threshold in (0.5, 0.7, 0.8, 0.9, 0.95, 0.98):
        found = " ".join(f"{sum(fires(s, threshold) > 0 for s in group) / len(group):.0%}" for group in heard.values())
        print(f"over {threshold}: name heard (clean, 10 dB, 5 dB) {found} | close phrases that fooled it "
              f"{sum(fires(s, threshold) > 0 for s in close)}/{len(close)} | false calls in speech {sum(fires(s, threshold) for s in text)}")


def reference(model):
    """The score for a rising tone, which `WakeSpotterTests` compares with the app's own sums."""
    t = np.arange(WINDOW) / RATE
    tone = (0.3 * np.sin(2 * np.pi * (200 * t + 600 * t * t))).astype(np.float32)
    with torch.no_grad():
        return model(frames(torch.from_numpy(tone))[None]).item()


def main(folder, output, steps=3000, minutes=None):
    torch.set_num_threads(4)
    output = Path(output); output.mkdir(parents=True, exist_ok=True)
    place = output / "place.pt"
    torch.manual_seed(0)
    clips = read(folder)
    print({part: {kind: len(items) for kind, items in kinds.items()} for part, kinds in clips.items()}, flush=True)
    model = Spotter()
    optimizer = torch.optim.AdamW(model.parameters(), 2e-3, weight_decay=1e-3)
    schedule = torch.optim.lr_scheduler.OneCycleLR(optimizer, 4e-3, total_steps=steps)
    began, total, done = time.time(), 0.0, 0
    if place.exists():
        saved = torch.load(place)
        assert saved["steps"] == steps, "the saved run had another number of steps"
        model.load_state_dict(saved["model"]); optimizer.load_state_dict(saved["optimizer"])
        schedule.load_state_dict(saved["schedule"]); done = saved["done"]
    # Another start for each piece, or every piece would train on the same examples.
    random.seed(done); torch.manual_seed(done); np.random.seed(done)
    for step in range(done + 1, steps + 1):
        labels = torch.tensor([1.0] * 32 + [0.0] * 96)
        sounds = torch.from_numpy(np.stack([example(clips["train"], label == 1) for label in labels]))
        voices = torch.from_numpy(np.stack([example(clips["train"], False) for _ in range(16)])).repeat(8, 1)
        loss = torch.nn.functional.binary_cross_entropy_with_logits(model(frames(roughen(sounds, voices))), labels)
        optimizer.zero_grad(); loss.backward()
        torch.nn.utils.clip_grad_norm_(model.parameters(), 1.0)
        optimizer.step(); schedule.step()
        total += loss.item()
        if step % 100 == 0:
            print(f"step {step} loss {total / 100:.4f} after {time.time() - began:.0f} s", flush=True); total = 0.0
        if minutes and step < steps and time.time() - began > minutes * 60:
            torch.save({"steps": steps, "done": step, "model": model.state_dict(), "optimizer": optimizer.state_dict(),
                        "schedule": schedule.state_dict()}, place)
            print(f"stopped after step {step}", flush=True)
            sys.exit(3)
    torch.save(model.state_dict(), output / "spotter.pt")
    model.weights().numpy().astype("<f4").tofile(output / "WakeSpotter.weights")
    print(sum(p.numel() for p in model.parameters()), "numbers in the model")
    model.eval()
    print(f"score for the test tone: {reference(model):.5f}")
    test(model, clips["test"])


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2], *map(int, sys.argv[3:]))
