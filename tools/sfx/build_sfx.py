"""Builds the finished sound effects in assets/audio/ from raw takes, original files and synthesized notes.

    python tools/sfx/build_sfx.py                                # build everything
    python tools/sfx/build_sfx.py --only cheese_stolen cat_sell   # only these
    python tools/sfx/check_mix.py                                 # then check them in the mix

`takes/` holds the chosen raw takes. The job files in this folder made most of them and can make more:
    python D:/docs/assets/generator/gen.py sfx generate --jobs tools/sfx/polish.json --out <folder>
Another take is tried by copying it to `takes/` and naming it in RECIPES. The meows, punches and other files from
before the Godot 4 version are read from assets/audio/ and left as they are.
"""
import argparse
from pathlib import Path

import numpy as np
import soundfile as sf

RATE = 44100
AUDIO = Path(__file__).resolve().parent.parent.parent / "assets" / "audio"
TAKES = Path(__file__).resolve().parent / "takes"


def load(name: str) -> np.ndarray:
    """A take such as `scale_break_02`, or a file already in assets/audio, as mono at 44.1 kHz."""
    for path in (TAKES / f"{name}.wav", AUDIO / f"{name}.wav", AUDIO / f"{name}.ogg"):
        if path.exists():
            sound, rate = sf.read(str(path), always_2d=True)
            return pitch(sound.mean(axis=1), 0.0, RATE / rate)
    raise SystemExit(f"no take or sound called {name}")


def pitch(x: np.ndarray, semitones: float, stretch: float = 1.0) -> np.ndarray:
    """Plays faster or slower like a tape, so higher is also shorter."""
    length = int(len(x) * stretch / 2 ** (semitones / 12))
    return np.interp(np.linspace(0, len(x) - 1, length), np.arange(len(x)), x)


def trim(x: np.ndarray, longest: float = 9.0, fade: float = 0.03, floor: float = 0.04) -> np.ndarray:
    """Starts right at the attack, ends when it has died away or after `longest` seconds, and fades out."""
    level = np.convolve(np.abs(x), np.ones(64) / 64, "same")
    heard = np.flatnonzero(level > level.max() * floor)
    x = x[max(0, heard[0] - 88):min(len(x), heard[-1] + 440, max(0, heard[0] - 88) + int(longest * RATE))].copy()
    out = min(int(fade * RATE), len(x) // 2)
    x[-out:] *= np.linspace(1, 0, out) ** 2
    x[:44] *= np.linspace(0, 1, 44)
    return x


def tone(x: np.ndarray, *bands: tuple[str, float, float]) -> np.ndarray:
    """Shapes the tone: ("low", 150, -20) turns what lies below 150 Hz down by 20 dB, ("high", 6000, -8) what lies above."""
    freq = np.maximum(np.fft.rfftfreq(len(x), 1 / RATE), 1.0)
    gain = np.zeros_like(freq)
    for side, edge, db in bands:
        gain += db / (1 + (freq / edge if side == "low" else edge / freq) ** 4)
    return np.fft.irfft(np.fft.rfft(x) * 10 ** (gain / 20), len(x))


def push(x: np.ndarray, drive: float) -> np.ndarray:
    """Gives short clicks more body by rounding off their peaks."""
    return np.tanh(x / np.abs(x).max() * drive) / np.tanh(drive)


def bars(notes: list[tuple[float, float]], decay: float, metal: float = 0.0, gap: float = 0.0) -> np.ndarray:
    """Struck bars, like a marimba (`metal` 0) or a glockenspiel (`metal` 1). Notes are (Hz, loudness), `gap` seconds apart."""
    x = np.zeros(int((gap * len(notes) + decay * 3) * RATE))
    for i, (hz, loud) in enumerate(notes):
        t = np.arange(int(decay * 3 * RATE)) / RATE
        wood = [(1.0, 1.0, 1.0), (3.93, 0.28, 0.28), (9.4, 0.07, 0.12)]
        steel = [(1.0, 1.0, 1.0), (2.76, 0.3, 0.55), (5.4, 0.12, 0.3), (8.93, 0.04, 0.15)]
        parts = [(m, a * (1 - metal), d) for m, a, d in wood] + [(m, a * metal, d) for m, a, d in steel]
        note = sum(a * np.exp(-t / (decay * d)) * np.sin(2 * np.pi * hz * m * t) for m, a, d in parts if hz * m < 16000)
        note[:66] *= np.linspace(0, 1, 66)
        start = int(i * gap * RATE)
        x[start:start + len(note)] += note * loud
    return x


def mix(*parts: tuple[np.ndarray, float, float]) -> np.ndarray:
    """Layers (sound, dB, start in seconds), each first brought to the same peak."""
    x = np.zeros(max(int(at * RATE) + len(p) for p, _, at in parts))
    for p, db, at in parts:
        x[int(at * RATE):int(at * RATE) + len(p)] += p / np.abs(p).max() * 10 ** (db / 20)
    return x


def lengthen(x: np.ndarray, seconds: float, overlap: float = 0.12) -> np.ndarray:
    """Repeats an even sound, such as an engine, until it lasts `seconds`, each time fading into itself."""
    n, long = int(overlap * RATE), x
    while len(long) < seconds * RATE:
        blend = np.linspace(0, 1, n)
        long = np.concatenate([long[:-n], long[-n:] * (1 - blend) + x[:n] * blend, x[n:]])
    return long[:int(seconds * RATE)]


def voice(meow: str, speed: float, accent: np.ndarray, db: float, at: float) -> np.ndarray:
    """A cat's hello: one of the original meows at its own `speed`, with a sound of its trade starting at `at` seconds."""
    return mix((trim(pitch(load(meow), 12 * np.log2(speed))), 0, 0.0), (accent, db, at))


RECIPES = {
    # Cats
    "cat_fright": lambda: tone(trim(load("cat_fright")), ("high", 4000, -5)),
    "diva_note": lambda: trim(load("diva_note")),
    "detective_impact_02": lambda: mix((tone(trim(pitch(load("detective_impact_02"), -4)), ("high", 5000, -14)), 0, 0.0),
                                       (trim(load("qubodupPunch02"), 0.15), -4, 0.0)),
    "detective_impact_03": lambda: mix((tone(trim(pitch(load("detective_impact_03"), -4)), ("high", 5000, -14)), 0, 0.0),
                                       (trim(load("qubodupPunch02"), 0.15), -4, 0.0)),
    "trap_snap": lambda: mix((push(tone(trim(load("trap_snap")), ("high", 6000, -6)), 2.5), 0, 0.0), (trim(pitch(load("cucumber_land"), 5), 0.12), -4, 0.004)),
    "trap_set": lambda: push(trim(load("trap_set")), 2.0),
    "king_bite": lambda: mix((trim(load("king_bite_02")), 0, 0.0), (trim(load("crunch.1"), 0.35), -5, 0.0)),
    "rifle_shot": lambda: tone(trim(load("rifle_shot_03"), 0.3, 0.1), ("high", 7000, -5)),
    "star_throw": lambda: mix((trim(pitch(load("whoosh"), 5)), 0, 0.0), (tone(trim(load("star_throw_01")), ("high", 7000, -10)), -5, 0.0)),
    "star_hit": lambda: tone(trim(load("star_hit_01"), 0.15), ("high", 7000, -6)),
    # Hellos, at the pitch each cat had when they still shared two plain meows
    "hello_detective": lambda: voice("meow01", 0.85, trim(load("page_flip_01"), 0.25), -5, 0.42),
    "hello_furry": lambda: voice("meow02", 1.18, trim(load("cat-purr"), 0.6, 0.25), -6, 0.45),
    "hello_sniper": lambda: voice("meow01", 1.05, trim(load("rifle_bolt_01"), 0.3), -4, 0.36),
    "hello_ninja": lambda: voice("meow02", 1.32, tone(trim(load("star_throw_01")), ("high", 7000, -8)), -7, 0.0),
    "hello_diva": lambda: voice("meow02", 1.5, bars([(1568.0, 0.7), (1975.5, 0.8), (2349.3, 1.0)], 0.18, 0.8, 0.055), -9, 0.3),
    "hello_handy": lambda: voice("meow02", 1.14, mix((trim(load("hammer_tap_01")), -2, 0.0), (trim(load("hammer_tap_01")), 0, 0.13)), -2, 0.55),
    "hello_lucky": lambda: voice("meow01", 1.5, trim(load("lucky_bell_01"), 0.5, 0.2), -8, 0.2),
    # Mice
    "king_call": lambda: trim(load("king_call")),
    "king_fall": lambda: mix((trim(load("king_steps_02"), 0.4, 0.15), 0, 0.0), (trim(load("king_fall_01"), 1.6, 0.4), -2, 0.0)),
    "scale_break_1": lambda: trim(load("scale_break_01"), 0.25),
    "scale_break_2": lambda: trim(load("scale_break_02"), 0.25),
    "scale_break_3": lambda: trim(load("scale_break_03"), 0.25),
    "dig_out": lambda: tone(trim(load("dig_out_02"), 0.45, 0.1), ("high", 6000, -6)),
    "prankster_giggle": lambda: trim(load("prankster_giggle_01"), 0.65),
    "pups_squeak": lambda: tone(trim(load("pups_squeak_02"), 0.5, 0.1, 0.2), ("high", 5500, -6)),
    # three bites, then two falling notes that say something was lost
    "cheese_stolen": lambda: mix(*[(tone(trim(pitch(load("mouse_munch_01"), 2 * i)), ("high", 6000, -6)), -3, 0.09 * i) for i in range(3)],
                                 (bars([(659.3, 0.9), (466.2, 1.0)], 0.16, 0.15, 0.12), 0, 0.22)),
    # Coins
    "coin_bonus": lambda: tone(trim(load("coin_bonus_02"), 0.35), ("high", 7000, -5)),
    "upgrade_buy": lambda: trim(bars([(783.99, 0.7), (1046.5, 0.8), (1318.5, 0.9), (1568.0, 1.0)], 0.22, 0.45, 0.065), 0.9, 0.2),
    "cat_sell": lambda: mix((trim(pitch(load("coin_bonus_02"), -3)), 0, 0.0), (trim(pitch(load("coin_bonus_04"), -1)), -3, 0.09),
                            (trim(pitch(load("coin_bonus_02"), 1)), -6, 0.17), (trim(load("whoosh"), 0.3), -8, 0.0)),
    # Level map. The engine lasts as long as the longest drive, and the map fades it out when the van arrives. It is a
    # recording of a tank from Happy Soul Music (CC0), played faster. The first engine and horn were chirps near 3000 Hz,
    # which the user found loud, high and irritating.
    "van_drive": lambda: trim(lengthen(tone(pitch(load("van_engine_01"), 4), ("low", 120, -8), ("high", 1300, -10)), 3.4), 3.4, 0.3),
    "van_honk": lambda: tone(mix((trim(load("van_horn_03"), 0.17, 0.05), -2, 0.0), (trim(load("van_horn_03"), 0.2, 0.06), 0, 0.21)), ("high", 1000, -14)),
    "lock_rattle": lambda: mix(*[(tone(trim(pitch(load("lock_open_01"), step)), ("high", 6000, -8)), db, at) for step, db, at in ((-5, 0, 0.0), (-3, -3, 0.07), (-6, -5, 0.14))]),
}


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--only", nargs="+", help="build only these sounds")
    args = parser.parse_args()
    for name, recipe in RECIPES.items():
        if args.only and name not in args.only:
            continue
        sound = recipe()
        sf.write(str(AUDIO / f"{name}.wav"), sound / np.abs(sound).max() * 10 ** (-1 / 20), RATE, subtype="PCM_16")
        print(f"{name}.wav  {len(sound) / RATE:.2f} s")


if __name__ == "__main__":
    main()
