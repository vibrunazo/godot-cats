"""Plays every level several times with automatic builders and prints how each one did.

For each level it compares three shopping plans, all following the same placement rule (see `simulate_level.gd`):
  base    only the two starting cats and their upgrades
  new     the same plus the last cat in the level's list, to show how much the newcomer helps
  all     goes round every cat the level offers, newest first, with base cats and upgrades in between
A person places and picks cats better than this, so read the numbers against each other rather than as a verdict.
Examples:
    python tools/capture/balance_levels.py
    python tools/capture/balance_levels.py Map03 Map04 --seeds 2 --plan "Cat1,Cat2,Cat7,up"
"""
from __future__ import annotations

import argparse
import re
import sys
import time
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
sys.path.insert(0, str(ROOT / "tools" / "capture"))
from level_table import MAPS, read_level  # noqa: E402
from run_godot import run_godot  # noqa: E402

BASE = ["Cat1", "Cat2"]


def make_plans(cats: list[str]) -> dict[str, list[str]]:
    plans = {"base": BASE + ["up", "up"]}
    if len(cats) > len(BASE):
        plans["new"] = BASE + ["up", cats[-1], "up"]
    if len(cats) > len(BASE) + 1:
        plans["all"] = BASE + ["up"]
        for i, name in enumerate(reversed(cats[len(BASE):])):
            plans["all"] += [name, "up", BASE[i % len(BASE)], "up"]
    return plans


def play(job: tuple[str, str, list[str], int, float]) -> dict:
    level, name, plan, seed, health = job
    name = name if health == 1.0 else f"{name} x{health:g}"
    result = run_godot(["--headless", "--fixed-fps", "60", "--audio-driver", "Dummy", "--path", str(ROOT),
                        "-s", "res://tools/capture/simulate_level.gd", "--",
                        f"map={level}", f"plan={','.join(plan)}", f"seed={seed}", f"health={health}"], timeout=170, cwd=str(ROOT))
    out = result.stdout
    found = re.search(r"SIM \w+ (\w+(?: \w+)?) life (-?\d+)/(\d+), (\d+) of (\d+) mice stolen, .*?, (-?\d+) coins left, .*?, (\d+)s", out)
    if not found:
        return {"level": level, "plan": name, "seed": seed, "error": (out + result.stderr)[-250:]}
    kinds: dict[str, list[int]] = {}
    thieves = re.search(r"stolen by: (.*)", out)
    for thief in (thieves.group(1).split(", ") if thieves and "nobody" not in thieves.group(1) else []):
        # such as "Burrow 200", with the health rounded to tell the waves apart
        words = thief.split()
        kind = f"{words[0].replace('Mouse', '') or 'Regular'} {round(int(words[1]), -1 if int(words[1]) < 100 else -2)}"
        kinds.setdefault(kind, []).append(int(words[-1].rstrip("s")))
    built = re.search(r"built: (.*)", out)
    return {"level": level, "plan": name, "seed": seed, "won": found.group(1) == "WON", "life": int(found.group(2)),
            "max": int(found.group(3)), "coins": int(found.group(6)), "seconds": int(found.group(7)), "thieves": kinds,
            "built": built.group(1) if built else "", "notes": re.findall(r"(?:the Rat King fell|a Lucky Cat earned) .*", out)}


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("levels", nargs="*")
    parser.add_argument("--seeds", type=int, default=2)
    parser.add_argument("--jobs", type=int, default=12)
    parser.add_argument("--plan", help="play only this plan, a comma-separated list")
    parser.add_argument("--only", help="play only these plans, such as base,new")
    parser.add_argument("--health", default="1", help="also try the level with mice this much healthier, such as 1,1.5,2")
    parser.add_argument("--verbose", action="store_true", help="also print what was built")
    args = parser.parse_args()
    began = time.time()
    jobs = []
    for path in sorted(MAPS.glob("Map[0-9][0-9].tscn")):
        if args.levels and path.stem not in args.levels:
            continue
        plans = {"custom": args.plan.split(",")} if args.plan else make_plans(read_level(path)["cats"])
        for name, plan in plans.items():
            if args.only and name not in args.only.split(","):
                continue
            jobs += [(path.stem, name, plan, seed, float(health)) for health in args.health.split(",")
                     for seed in range(1, args.seeds + 1)]
    with ThreadPoolExecutor(args.jobs) as pool:
        results = list(pool.map(play, jobs))
    for key in dict.fromkeys((r["level"], r["plan"]) for r in results):
        group = [r for r in results if (r["level"], r["plan"]) == key]
        for bad in (r for r in group if "error" in r):
            print(f"{key[0]} {key[1]} seed {bad['seed']} FAILED: {bad['error']}")
        good = [r for r in group if "error" not in r]
        if not good:
            continue
        thieves: dict[str, list[int]] = {}
        for run in good:
            for kind, moments in run["thieves"].items():
                thieves.setdefault(kind, []).extend(moments)
        print(f"{key[0]} {key[1]:<9} won {sum(r['won'] for r in good)}/{len(good)}  life "
              f"{', '.join(str(r['life']) if r['won'] else 'lost at %ds' % r['seconds'] for r in good)} of {good[0]['max']}  coins left "
              f"{', '.join(str(r['coins']) for r in good)}  stolen by {', '.join(f'{len(at)}x {kind} ({min(at)}-{max(at)}s)' for kind, at in sorted(thieves.items())) or 'nobody'}")
        if args.verbose:
            print("    " + good[0]["built"])
        for run in good:
            if run["notes"]:
                print(f"    seed {run['seed']}: " + "; ".join(run["notes"]))
    print(f"{len(results)} runs in {time.time() - began:.0f}s")
    return 1 if any("error" in r for r in results) else 0


if __name__ == "__main__":
    sys.exit(main())
