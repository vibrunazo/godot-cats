"""Finds where a song can jump back to an earlier bar without anybody noticing, for the recipes in build_music.py.

    python tools/music/find_loops.py tools/music/takes/farm.ogg --bpm 128

`--bpm` is the tempo the song was ordered with; the real one, often one or two beats off, is measured near it. Every beat is
compared with the ones a whole number of bars later, at least `--shortest` seconds: the notes and the sound of the two bars
before and after both places, and their rhythm. The later place then moves by a few milliseconds until the hits of both fall
together. Prints the best pairs as `enter` and `leave`, both a moment before a hit. 1 is the same music. `step` says how
much the music changes at the jump: the share of the bar lines of the song where it changes less, so around 50 % is an
ordinary one. `loud` is how much louder the two seconds after the jump are than the two before; within 1 dB is hardly heard.

Needs numpy and ffmpeg.
"""
import argparse
import pathlib

import numpy as np

from build_music import RATE, read

WINDOW = 4096
HOP = 1024
FINE = 88  # 2 ms, for the rhythm
LEAD = 0.015  # how long before its hit a place lies


def features(mono: np.ndarray) -> tuple[np.ndarray, np.ndarray]:
    """The sound (loudness in 48 bands) and the notes (12 semitones) of every moment."""
    pitch = np.fft.rfftfreq(WINDOW, 1 / RATE)
    edges = np.geomspace(60, 12000, 49)
    bands = [(pitch >= low) & (pitch < high) for low, high in zip(edges[:-1], edges[1:])]
    note = np.round(12 * np.log2(np.maximum(pitch, 1) / 440)).astype(int) % 12
    tonal = (pitch > 80) & (pitch < 4000)
    window = np.hanning(WINDOW)
    sound, notes = [], []
    for start in range(0, len(mono) - WINDOW, HOP):
        power = np.abs(np.fft.rfft(mono[start:start + WINDOW] * window))
        sound.append([np.log(1e-4 + power[band].sum()) for band in bands])
        notes.append(np.bincount(note[tonal], power[tonal], 12))
    sound, notes = np.array(sound), np.array(notes)
    return sound - sound.mean(0), notes / (np.linalg.norm(notes, axis=1, keepdims=True) + 1e-9)


def onsets(mono: np.ndarray) -> np.ndarray:
    """How strongly the sound rises every 2 ms, over three ranges of pitch."""
    spectrum = np.fft.rfft(mono)
    pitch = np.fft.rfftfreq(len(mono), 1 / RATE)
    total = 0.0
    for low, high in ((30, 200), (200, 2500), (2500, 12000)):
        part = np.fft.irfft(np.where((pitch >= low) & (pitch < high), spectrum, 0), len(mono))
        power = np.sqrt((part[:len(part) // FINE * FINE].reshape(-1, FINE) ** 2).mean(1))
        power = np.convolve(power, np.ones(5) / 5, "same")
        total = total + np.maximum(0, np.diff(np.log(power + 0.02 * power.max()), prepend=0))
    return total


def measure_tempo(rise: np.ndarray, near: float) -> tuple[float, float]:
    """The tempo whose eighth notes fit the hits of the whole song best, and when its first beat falls."""
    when = np.arange(len(rise)) * FINE / RATE
    best = (0.0, near, 0.0)
    for tempo in np.arange(near * 0.96, near * 1.04, 0.02):
        turn = (rise * np.exp(-2j * np.pi * when * tempo / 30)).sum()
        best = max(best, (abs(turn), tempo, (-np.angle(turn) / (2 * np.pi)) % 1 * 30 / tempo))
    return best[1], best[2]


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("take", type=pathlib.Path)
    parser.add_argument("--bpm", type=float, required=True, help="about how fast the song is")
    parser.add_argument("--shortest", type=float, default=60.0, help="shortest loop in seconds")
    parser.add_argument("--show", type=int, default=8, help="how many places to print")
    options = parser.parse_args()
    mono = read(options.take).mean(1)
    sound, notes = features(mono)
    rise = onsets(mono)
    tempo, first = measure_tempo(rise, options.bpm)
    beat = 60 / tempo
    bar = 4 * beat
    song_end = len(mono) / RATE
    size = int(bar * RATE / HOP)
    span = 2 * size

    def alike(one: float, two: float) -> list[float]:
        """The notes and the sound of the two bars from both places on."""
        i, j = round(one * RATE / HOP), round(two * RATE / HOP)
        a, b = sound[i:i + span], sound[j:j + span]
        return [float((notes[i:i + span] * notes[j:j + span]).sum(1).mean()),
                float((a * b).sum() / (np.linalg.norm(a) * np.linalg.norm(b) + 1e-9))]

    def line_up(one: float, two: float) -> tuple[float, float]:
        """How far the later place has to move for the hits of both to fall together, and how alike the rhythm is then."""
        half, reach = int(1.5 * bar * RATE / FINE), 25
        i, j = round(one * RATE / FINE), round(two * RATE / FINE)
        a = rise[i - half:i + half]
        a = a - a.mean()
        best = (-1.0, 0)
        for shift in range(-reach, reach + 1):
            b = rise[j - half + shift:j + half + shift]
            b = b - b.mean()
            best = max(best, (float((a * b).sum() / (np.linalg.norm(a) * np.linalg.norm(b) + 1e-9)), shift))
        return (best[1] + j - i) * FINE / RATE, best[0]

    def change(end: float, start: float) -> float:
        """How different the bar before `end` is from the one after `start`."""
        i, j = round(end * RATE / HOP) - size, round(start * RATE / HOP)
        return float(np.linalg.norm(sound[i:i + size].mean(0) - sound[j:j + size].mean(0)) / 7
                     + 1 - (notes[i:i + size].mean(0) * notes[j:j + size].mean(0)).sum())

    def louder(end: float, start: float) -> float:
        i, j = round(end * RATE), round(start * RATE)
        return float(10 * np.log10(np.square(mono[j:j + 2 * RATE]).mean() / np.square(mono[i - 2 * RATE:i]).mean()))

    beats = np.arange(first, song_end, beat)
    beats = beats[(beats > 2.1 * bar) & (beats < song_end - 2.2 * bar)]
    usual = np.array([change(place, place) for place in beats])
    found = []
    for one in beats:
        for count in range(int(np.ceil(options.shortest / bar)), int((beats[-1] - one) / bar) + 1):
            two = one + count * bar
            after, before = alike(one, two), alike(one - 2 * bar, two - 2 * bar)
            step = float((usual < change(two, one)).mean())
            found.append((sum(after + before) / 4 - 0.15 * step, one, two, count, after, before, step))
    found.sort(reverse=True)
    lined = []
    for score, one, two, count, after, before, step in found[:150]:
        length, rhythm = line_up(one, two)
        middle = round(one * RATE / FINE)
        near = rise[middle - 20:middle + 21]
        hit = (middle - 20 + int(np.argmax(near))) * FINE / RATE
        lined.append((score + 0.3 * rhythm + 0.05 * min(near.max() / np.percentile(rise, 99.5), 1.5), hit - LEAD, length, count,
                      after, before, rhythm, near.max() / np.percentile(rise, 99.5), step))
    lined.sort(reverse=True)
    print(f"{options.take.name}: {song_end:.1f} s, {tempo:.2f} BPM")
    print("  enter   leave  length  bars  tempo | notes before, after | sound before, after | rhythm | hit | step | loud")
    for score, enter, length, count, after, before, rhythm, hit, step in lined[:options.show]:
        print(f"{enter:7.3f} {enter + length:7.3f} {length:7.3f} {count:5} {240 * count / length:6.2f} |    {before[0]:.2f}   {after[0]:.2f}      |"
              f"    {before[1]:.2f}   {after[1]:.2f}      |  {rhythm:.2f}  | {hit:.1f} | {step:4.0%} | {louder(enter + length, enter):+.1f}")


if __name__ == "__main__":
    main()
