"""Finds the big hits of a song, where the drums bang and the guitars strike a chord at once, to time a picture to them.

    python tools/music/find_hits.py assets/audio/music/title.ogg --bpm 140

Prints every hit with how much the drums (below 150 Hz), the guitars (150 to 2500 Hz) and the cymbals (above 5000 Hz) jump
up in decibels, how loud it stays afterwards, and its place in the bar. `score` weighs them; `ring` is how long the hit
rings before the next one, since a hit with room after it stands out more than one in a fast riff.

Needs numpy and ffmpeg.
"""
import argparse
import pathlib

import numpy as np

from build_music import RATE, read
from find_loops import FINE, measure_tempo, onsets

STEP = FINE / RATE


def levels(mono: np.ndarray) -> np.ndarray:
    """The loudness in decibels of drums, guitars and cymbals every 2 ms."""
    spectrum = np.fft.rfft(mono)
    pitch = np.fft.rfftfreq(len(mono), 1 / RATE)
    rows = []
    for low, high in ((35, 150), (150, 2500), (5000, 14000)):
        part = np.fft.irfft(np.where((pitch >= low) & (pitch < high), spectrum, 0), len(mono))
        power = (part[:len(part) // FINE * FINE].reshape(-1, FINE) ** 2).mean(1)
        rows.append(power)
    return np.array(rows)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("song", type=pathlib.Path)
    parser.add_argument("--bpm", type=float, required=True, help="about how fast the song is")
    parser.add_argument("--show", type=int, default=45, help="how many hits to print")
    options = parser.parse_args()
    mono = read(options.song).mean(1)
    power = levels(mono)
    rise = onsets(mono)
    tempo, first = measure_tempo(rise, options.bpm)
    usual = 10 * np.log10(np.median(power, 1))

    def loud(start: float, end: float) -> np.ndarray:
        i, j = max(0, round(start / STEP)), max(1, round(end / STEP))
        return 10 * np.log10(power[:, i:j].mean(1) + 1e-9)

    # every clear rise of the sound, at most one in 80 ms
    peaks = [i for i in range(1, len(rise) - 1) if rise[i] == rise[max(0, i - 40):i + 41].max() and rise[i] > np.percentile(rise, 97)]
    hits = []
    for i in peaks:
        at = i * STEP
        after, before = loud(at, at + 0.12), loud(at - 0.13, at - 0.01)
        jump = np.clip(after - before, 0, 20)
        above = np.clip(after - usual, -5, 12)
        stays = loud(at + 0.05, at + 0.35)[1] - usual[1]
        hits.append([at, jump, above, stays, 0.5 * jump[0] + 0.7 * jump[1] + 0.4 * jump[2] + above.sum() * 0.6 + stays * 0.6])
    strong = sorted(hits, key=lambda hit: -hit[4])[:options.show]
    beat = 60 / tempo
    print(f"{options.song.name}: {len(mono) / RATE:.2f} s, {tempo:.2f} BPM, {len(hits)} hits")
    print("   time | jump of drums guitars cymbals | above usual      | stays | score | beat")
    for at, jump, above, stays, score in sorted(strong):
        print(f"{at:7.3f} |  {jump[0]:5.1f} {jump[1]:5.1f} {jump[2]:5.1f}            | {above[0]:5.1f} {above[1]:5.1f} {above[2]:5.1f} |"
              f" {stays:5.1f} | {score:5.1f} | {(at - first) / beat:6.2f}")


if __name__ == "__main__":
    main()
