"""Measures every sound effect as the game plays it, to find ones that stick out of the mix.

Reads the audio players of all scenes, with the settings they inherit, and prints per player:
    loud    loudest 200 ms with the player's volume, K-weighted like LUFS. Compare sounds that happen equally often.
    peak    highest sample with the player's volume, in dB. Above 0 it clips on its own.
    late    milliseconds of silence before the sound starts. Above about 30 it feels late.
    len     seconds until it has faded out, at the player's pitch.
    harsh   share of the energy between 5 and 10 kHz. Above about half it gets tiring when it repeats.
    shrill  share of the energy in the strongest tone between 2 and 5 kHz, where ears are most sensitive. A squeak or
            a beep there is irritating unless it is quiet, as the first horn of the van was. Coins and meows have up to 0.8.
    bright  average frequency in Hz (spectral centroid).
Pitch and volume set by code are not seen, except that `Randomizer` streams list their first file. Examples:
    python tools/sfx/check_mix.py
    python tools/sfx/check_mix.py --sort loud
    python tools/sfx/check_mix.py --files path/to/takes      # candidates, before they are in the game
"""
import argparse
import re
from pathlib import Path

import numpy as np
import soundfile as sf

ROOT = Path(__file__).resolve().parent.parent.parent
AUDIO = {".wav", ".ogg", ".mp3"}


def k_weight(freq: np.ndarray, rate: int) -> np.ndarray:
    """Gain of the two filters of ITU-R BS.1770 at each frequency."""
    z = np.exp(-2j * np.pi * freq / rate)
    gain = np.ones_like(z)
    for f0, q, db in ((1681.97, 0.7072, 4.0), (38.135, 0.5003, None)):
        k = np.tan(np.pi * f0 / rate)
        a0 = 1 + k / q + k * k
        a = (1.0, 2 * (k * k - 1) / a0, (1 - k / q + k * k) / a0)
        if db is None:
            b = (1.0, -2.0, 1.0)
        else:
            high, band = 10 ** (db / 20), 10 ** (db / 20 * 0.4997)
            b = ((high + band * k / q + k * k) / a0, 2 * (k * k - high) / a0, (high - band * k / q + k * k) / a0)
        gain = gain * (b[0] + b[1] * z + b[2] * z ** 2) / (a[0] + a[1] * z + a[2] * z ** 2)
    return np.abs(gain)


def measure(path: Path, volume: float = 0.0, pitch: float = 1.0) -> dict:
    sound, rate = sf.read(str(path), always_2d=True)
    rate = int(rate * pitch)
    peak = float(np.abs(sound).max())
    mono = sound.mean(axis=1)
    freq = np.fft.rfftfreq(len(mono), 1 / rate)
    spectrum = np.fft.rfft(mono)
    power = np.abs(spectrum) ** 2
    weighted = np.fft.irfft(spectrum * k_weight(freq, rate), len(mono))
    window = min(int(rate * 0.2), len(weighted))
    energy = np.convolve(weighted ** 2, np.ones(window), "valid").max() / (rate * 0.2)
    level = np.convolve(np.abs(mono), np.ones(rate // 200) / (rate // 200), "same")
    heard = np.flatnonzero(level > level.max() * 0.05)
    db = lambda v: 20 * np.log10(max(float(v), 1e-9))  # noqa: E731
    return {"loud": db(np.sqrt(energy)) - 0.69 + volume, "peak": db(peak) + volume,
            "late": 1000 * np.flatnonzero(level > level.max() * 0.15)[0] / rate, "len": heard[-1] / rate,
            "harsh": float(power[(freq > 5000) & (freq < 10000)].sum() / power.sum()),
            "shrill": shrill(freq, power),
            "bright": float((power * freq).sum() / power.sum())}


def shrill(freq: np.ndarray, power: np.ndarray) -> float:
    ears = (freq > 2000) & (freq < 5000)
    tone = freq[ears][power[ears].argmax()]
    return float(power[np.abs(freq - tone) < tone * 0.06].sum() / power.sum())


def players(scene: Path, cache: dict) -> dict:
    """Audio players of a scene by node name, each with its file, volume and pitch, and whether the scene set any of them itself."""
    if scene in cache:
        return cache[scene]
    text = scene.read_text(encoding="utf8")
    files: dict[str, str] = {}
    for tag in re.findall(r"\[ext_resource ([^\]]*)\]", text):
        path, key = re.search(r'path="res://([^"]+)"', tag), re.search(r'\bid=\s*"?([^"\s]+)', tag)
        if path and key:
            files[key[1]] = path[1]
    subs = {key: re.findall(r'ExtResource\(\s*"?([^")\s]+)', body)[:1] for key, body in
            re.findall(r'\[sub_resource type="AudioStream\w+" id=\s*"?([^"\]\s]+)"?\]\n(.*?)(?=\n\[)', text, re.S)}
    found: dict = {}
    for name, tag, body in re.findall(r'\[node name="([^"]*)"([^\]]*)\]\n(.*?)(?=\n\[|\Z)', text, re.S):
        base = re.search(r'instance=\s*ExtResource\(\s*"?([^")\s]+)', tag)
        if base and "parent=" not in tag:
            found = {k: {**v, "own": False} for k, v in players(ROOT / files[base[1]], cache).items()}
        if "AudioStreamPlayer" not in tag and name not in found:
            continue
        player = found.setdefault(name, {"file": None, "volume": 0.0, "pitch": 1.0})
        before = {**player, "own": True}
        stream = re.search(r'^stream = (Ext|Sub)Resource\(\s*"?([^")\s]+)', body, re.M)
        if stream:
            keys = [stream[2]] if stream[1] == "Ext" else subs.get(stream[2], [])
            player["file"] = files.get(keys[0]) if keys else None
        for key, field in (("volume", "volume_db"), ("pitch", "pitch_scale")):
            value = re.search(rf"^{field} = (-?[\d.]+)", body, re.M)
            if value:
                player[key] = float(value[1])
        player["own"] = "type=" in tag or {**player, "own": True} != before
    cache[scene] = found
    return found


def show(label: str, m: dict) -> None:
    flags = [w for w, bad in (("CLIPS", m["peak"] > 0.1), ("LATE", m["late"] > 30), ("HARSH", m["harsh"] > 0.5), ("SHRILL", m["shrill"] > 0.7 and m["loud"] > -20)) if bad]
    print(f"{label:<65} {m['loud']:6.1f} {m['peak']:6.1f} {m['late']:5.0f} {m['len']:5.2f} {m['harsh']:5.2f} {m['shrill']:6.2f} {m['bright']:6.0f}  {' '.join(flags)}")


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--files", nargs="+", type=Path, help="measure these files or folders instead of the scenes")
    parser.add_argument("--sort", choices=["loud", "peak", "late", "len", "harsh", "shrill", "bright"], help="order by a column")
    args = parser.parse_args()
    rows: list[tuple[str, dict]] = []
    if args.files:
        for path in (p for item in args.files for p in (sorted(item.iterdir()) if item.is_dir() else [item])):
            if path.suffix in AUDIO:
                rows.append((path.name, measure(path)))
    else:
        cache: dict = {}
        for scene in sorted((ROOT / "scenes").rglob("*.tscn")):
            for name, p in players(scene, cache).items():
                # inherited players that a scene leaves alone are listed once, with the scene they come from
                if not p["own"] or not p["file"] or "/music/" in p["file"]:
                    continue
                rows.append((f"{scene.stem:<15}{name:<15}{Path(p['file']).name:<26}{p['volume']:+5.0f}dB", measure(ROOT / p["file"], p["volume"], p["pitch"])))
    if args.sort:
        rows.sort(key=lambda r: -r[1][args.sort])
    print(f"{'':<65} {'loud':>6} {'peak':>6} {'late':>5} {'len':>5} {'harsh':>5} {'shrill':>6} {'bright':>6}")
    for label, m in rows:
        show(label, m)


if __name__ == "__main__":
    main()
