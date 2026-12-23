"""Sound features and the network. `WakeSpotter.swift` does the same sums, and a test compares them."""
import math

import torch
from torch import nn

RATE = 16_000
FRAME, HOP, FFT, BANDS, FRAMES = 400, 160, 512, 40, 150
WINDOW = (FRAMES - 1) * HOP + FRAME  # about 1.5 seconds


def mel_filters():
    def mel(hz): return 2595 * math.log10(1 + hz / 700)
    low, high = mel(80), mel(7600)
    edges = [700 * (10 ** ((low + (high - low) * i / (BANDS + 1)) / 2595) - 1) for i in range(BANDS + 2)]
    bins = [i * RATE / FFT for i in range(FFT // 2 + 1)]
    return torch.tensor([
        [max(0.0, min((f - edges[b]) / (edges[b + 1] - edges[b]), (edges[b + 2] - f) / (edges[b + 2] - edges[b + 1])))
         for f in bins] for b in range(BANDS)])


FILTERS = mel_filters()
HANN = torch.hann_window(FRAME, periodic=True)


def frames(sound):
    """(..., samples) to (..., time, bands): the loudness of each pitch band, on a log scale."""
    pieces = sound.unfold(-1, FRAME, HOP) * HANN
    power = torch.fft.rfft(pieces, FFT).abs() ** 2
    return torch.log(power @ FILTERS.T + 1e-6)


class Spotter(nn.Module):
    """Two convolutions listen for short sounds, and the LSTM follows their order."""

    def __init__(self):
        super().__init__()
        self.first = nn.Conv1d(BANDS, 32, 5, stride=2)
        self.second = nn.Conv1d(32, 48, 5, stride=2)
        self.order = nn.LSTM(48, 48, batch_first=True)
        self.answer = nn.Linear(48, 1)

    def forward(self, features):
        # Taking the average away makes a loud room and a quiet one look alike.
        x = (features - features.mean(1, keepdim=True)) * 0.25
        x = torch.relu(self.second(torch.relu(self.first(x.transpose(1, 2)))))
        steps, _ = self.order(x.transpose(1, 2))
        return self.answer(steps[:, -1]).squeeze(1)

    def weights(self):
        """Every number in the order the app reads them."""
        lstm = self.order
        parts = [self.first.weight, self.first.bias, self.second.weight, self.second.bias, lstm.weight_ih_l0,
                 lstm.weight_hh_l0, lstm.bias_ih_l0 + lstm.bias_hh_l0, self.answer.weight, self.answer.bias]
        return torch.cat([part.detach().flatten() for part in parts])
