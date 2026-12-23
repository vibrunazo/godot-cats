# tools/capture — reusable Godot screenshot + log tooling (Godot 4.7, project-local `.venv`).

# Setup (once, from the project root)
```sh
python3 -m venv .venv
source .venv/bin/activate
pip install pillow
```

# Capture (needs a real display — do NOT use --headless here)
```sh
source .venv/bin/activate
python tools/capture/capture.py --scene res://scenes/maps/MainScene.tscn --output captures/new/menu.png --wait-frames 180
python tools/capture/capture.py --scene res://scenes/maps/Map01.tscn --output captures/new/level1.png --wait-frames 240
```

How it works: `capture.py` runs `godot --path . -s res://tools/capture/cap_helper.gd --
scene=<tscn> output=<png> wait_frames=<n>`. The helper (`cap_helper.gd`,
`extends SceneTree`, quits explicitly) loads the scene, waits N process
frames, saves `root.get_texture().get_image()` to PNG, and quits. All
subprocess calls use `shell=False` with a hard timeout and resolve the
binary via `shutil.which("godot")`.

# Compare against the phone references
```sh
source .venv/bin/activate
python tools/capture/compare.py --ref captures/<phone_menu>.jpg --new captures/new/menu.png --out-dir captures/new --tag menu
python tools/capture/compare.py --ref captures/<phone_level>.jpg --new captures/new/level1.png --out-dir captures/new --tag level1
```

Writes `<tag>_side_by_side.png` + `<tag>_diff.png` and prints MAE / bad-pixel % / PSNR.

# Gate headless runs for errors/warnings
```sh
source .venv/bin/activate
python tools/capture/check_log.py --timeout 60 -- --headless --path . --import
python tools/capture/check_log.py --timeout 60 -- --headless --path . --quit-after 200
```

Exit 0 = clean, 1 = error/warning signatures found, 124 = timeout.

# Gameplay regression tests (SceneTree harnesses, run with a display)
```sh
source .venv/bin/activate
godot --path . -s res://tools/capture/playtest_combat.gd   # build/spend/spawn/kill/rewards/pause
godot --path . -s res://tools/capture/playtest_upgrades.gd # upgrade popup/delete refund/game over
```
Both print `PLAYTEST* ... ok` lines and finish with `RESULT: PASS`.
`playtest_combat.gd` also saves `captures/new/combat.png`.

# Run every playtest at once
```sh
python tools/capture/run_playtests.py              # all of them, four at a time, about 35 s
python tools/capture/run_playtests.py ninja mother # only these
```
Prints one line per playtest plus any failed checks. Several playtests crash inside the engine
while quitting, after their checks have passed; the runner says so instead of failing them.

# Rough balance check
`simulate_level.gd` plays a level headless and faster than real time from a fixed shopping list,
then prints whether it was won, the life left and which mice got through. The example command is
at the top of the file. Runs vary a little, since mouse health and speed are random.
With `plan=` instead of `build=` it picks the cells itself.
Adding `coins=9999 life=9999` and building a single cat measures that cat alone: the health and
scales it takes off a level's mice, which makes prices easy to compare.

`balance_levels.py` does this for whole levels at once: base cats only, base cats plus the level's newest one, and
every cat on offer. It prints the life left and when each kind of mouse got through.
```sh
python tools/level_table.py                                     # cats, waves, health and coins of every level
python tools/capture/balance_levels.py Map04 Map05 --seeds 2    # play two levels with every plan
python tools/capture/balance_levels.py Map04 --only all --health 1,1.25,1.5  # how much slack does it have?
```
Identical runs can differ by ten life, so it helps to compare several seeds. The builder places cats plainly and a
person does better. A few levels at a time finish in about a minute.

# Files
- `run_godot.py` — shared runner (hard timeout, `shell=False`, `shutil.which`).
- `cap_helper.gd` — SceneTree capture script (loads scene, waits, saves PNG, `quit()`).
- `capture.py` — display capture CLI.
- `compare.py` — Pillow reference comparison + review artifacts.
- `check_log.py` — headless error/warning gate (filters engine-shutdown
  audio noise by default; `--strict-noise` disables the filter).
- `playtest_combat.gd`, `playtest_upgrades.gd` — gameplay regression harnesses.
- `playtest_sounds.gd` — moments that need a sound start one, and crowds start only a few.
- `playtest_teacup.gd` — teacup cat fights in Map01; checks it uses its own attack
  animation and releases one cup per attack. Add `--write-movie captures/new/x.avi
  --fixed-fps 30` to record it (Godot's movie writer may crash on exit after saving;
  the file is still fine), then crop with ffmpeg.
- `anim_frames.py` / `anim_frames.gd` — contact sheet of one cat animation at chosen
  times, without a level (e.g. `python tools/capture/anim_frames.py --anim knock_over
  --call up_teacup --times 0,0.14,0.3,0.62`). Handy for tuning keyframes.
