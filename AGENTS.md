## 1. Project Overview
- **Engine**: Godot 4.7.2 stable official (Windows, Android).
- **Genre**: 2D Top-Down tower defense game.
- **Plans**: `docs/release_plan.md` lists what is left before the game can ship (progress, level map, menus, options, music, store) and in which order. `docs/story.md` says who the cats work for and where each level takes place. `docs/roster_plan.md` covers the cats, mice and levels.

This project was originally made in Godot 3 and has been migrated into Godot 4. When fixing issues consider the regression might have been caused by differences between Godot 3 and 4.

If you ever need to compare current build with the latest Godot 3 build, the latest Godot 3 commit was b1d5736546667f745c.



## 2. Coding Guidelines
1. **Strict GDScript Typing**:
   - `warnings/untyped_declaration=1` is enforced in `project.godot`.
   - Every variable, parameter, and function return type must be explicitly typed (e.g. `var x: float = 0.0`, `func foo(bar: int) -> void:`).
2. **Documentation Integrity**:
   - Preserve and maintain all docstrings (`## ...`) and comments on classes, exported variables, and functions.
3. **Git Commits**:
   - The user asks agents to commit and push after significant changes, without waiting to be told each time. Running the playtests first (`python tools/capture/run_playtests.py`) keeps `master` in a working state.
   - The GitHub repository is public, so it helps to look through new files for keys, passwords and personal data before committing. Signing files and API keys live outside the repository.


## 3. General suggestions:

When writting to this AGENTS.md file or any documentation to future agents, avoid using strict language like "always", "never" or "must". These are supposed to be suggestions and recommendations, not hard rules set in stone. Consider there might be exceptions you didn't consider.

Wrap headless Godot invocations in an external process runner (such as Python) configured with a hard timeout parameter to avoid hanging when scripts hit compilation issues, cyclic preloads, or runtime exceptions.  

Prefer running subprocesses with shell=False and argument lists so timeout signals terminate the engine directly rather than leaving orphaned background processes holding open I/O pipes.  

Resolve the engine binary dynamically (such as via shutil.which("godot")) to maintain portability across native terminals, containers, and WSL environments.  

For standalone diagnostic scripts executed with the -s flag, inherit from SceneTree and call quit() explicitly to ensure the main loop initializes and shuts down cleanly.  Confine temporary scripts to an isolated directory containing a .gdignore file to prevent the editor from scanning, importing, or locking disposable assets. 

If you find a helper python script could be helpful, write them to tools/ and keep it there for future features and future agents.

We have screenshot and recording tools at tools/capture/ if you need to take screenshots of record movies of gameplay for debugging, consider using those tools. If those tools are not sufficient for your use case, consider adding or improving these tools to help future agents with similar needs.

Tests should focus on generalized mechanics and not hardcoded values. Consider that designers might change game balance. Good test: if damage is X then was final health after taking damage the expected value?  Bad test: is damage set to 4?

### Godot CLI & Script Execution - consider these recommendations to avoid scripts hanging indefinitely:
- Include `--headless` and `--path .` on terminal commands to ensure the engine initializes the project directory without waiting on window servers.
- When window rendering is needed for visual captures (without `--headless`), pairing commands with an engine frame budget like `--quit-after 300` provides a fallback so errors or await stalls do not leave the engine waiting indefinitely on user interaction.
- Standalone `-s` scripts inherit from `SceneTree` so Godot's main loop starts properly, and deferring entry point logic with `call_deferred("_run")` allows engine autoloads (`Global`, `GameData`, `Config`) to initialize before script logic accesses them.
- Subprocess runners should use `shell=False` and argument lists so OS timeouts can terminate the process tree cleanly without leaving pipe handles open.
- On Windows, dynamic resolution like `shutil.which("godot")` can return a `.cmd` or `.bat` wrapper. Running batch files creates an intermediate `cmd.exe` process; if timed out, the underlying engine can become an orphaned process holding open I/O pipes. Resolving directly to the underlying engine executable (such as `Godot*_console.exe` or `Godot*.exe`) allows subprocess timeouts to terminate the engine directly.
- In `--headless` mode, Godot utilizes a dummy rendering server where viewport textures are not produced, causing `root.get_texture().get_image()` to return `null`. Checking for `null` before accessing image methods prevents runtime exceptions that would otherwise halt execution before `quit()` is reached.
- Adding an in-script safety timer (such as `create_timer(seconds, true, false, true).timeout -> quit(1)`) in standalone test scripts helps ensure the process exits cleanly even if unhandled exceptions interrupt normal completion.
- For inspecting UI scenes or dialogs, prefer driving them through a runner script instead of targeting the UI component file directly with `-s`.


## 3. Tooling & Workflow Recommendations
- **UI Diagnostics**: For inspecting control positions, anchors, and bounding rects at runtime, consider using `tools/inspect_ui.py <scene.tscn> [--node <path>]` before making manual scene adjustments.
- **Engine Migration Checks**: When investigating UI layout or button issues in migrated projects, check for properties that changed between engine versions. For example, `TextureButton` properties like `expand` changed to `ignore_texture_size` (paired with `stretch_mode`), and resaving inherited scenes in newer editor versions can occasionally serialize `layout_mode = 0` overrides that disable intended anchor behaviors.
- **Cross-Platform Execution**: Environments may run natively or through WSL. If Linux utilities (such as bash pipelines or grep) are preferred, WSL can be utilized. When running subprocesses, argument lists with dynamic executable resolution help maintain compatibility across platforms.
- **Dedicated Scripts over Complex Shell Chains**: For non-trivial inspection, data parsing, or regex checks, writing a small helper script in `tools/` is typically cleaner and more reliable than complex one-liners with multi-layered quoting, which can behave differently across different host shells.
- **File Handling in Automation**: When generating or overwriting images and logs, ensuring open file handles or viewers are released helps prevent file lock issues across different operating systems.
- **Lean Visual Context**: Large ultra-wide or high-resolution images can stress connection limits and streaming buffers. Cropping screenshots to the specific region of interest before inspection helps maintain fast, uninterrupted turns.
- **Process Wait Timeouts**: Setting excessively long synchronous process wait times can leave streaming connections idle for extended intervals. Moderate synchronous wait times (e.g. 3–5 seconds), or transitioning long runs to background tasks, help prevent gateway connection timeouts.
- **Scoped Command Outputs**: Restricting command output volume using line limits, head/tail filters, or targeted diff flags (`-U1`, line ranges) helps avoid flooding communication channels with unbounded logs or thousands of lines of scene definitions.
- **Signals and exports**: A connection from a scene to a button inside an instanced scene works in the project, but the export drops it without a warning unless that scene is marked "Editable Children". That made the Play button dead in builds 9 and 10. Giving the inner scene its own signal avoids it, and `playtest_connections.gd` finds such connections.
- **Testing an export**: `emulator -avd <name> -read-only -no-window -gpu host` runs an APK without a tablet, and `adb shell input tap` presses its buttons. The game only drew there with the Compatibility renderer, so a copy of the project with `rendering_method.mobile="gl_compatibility"` is handy for that.
- **Progress and settings**: `scripts/Progress.gd` keeps the best stars per level in `user://progress.cfg`, `scripts/Config.gd` the settings in `user://settings.cfg`. Levels unlock in the order of `GameData.LEVELS`. Scripts run with `-s` keep both in memory, so tests do not touch the player's save; a test that opens a later level can call `Config.set_unlock_all(true)` first. Test builds show a switch for that on the level map, release builds do not. `playtest_progress.gd` covers all of it.
- **Level map screen**: `scenes/UI/LevelMap.tscn` is the map with its ten `MapStop`s, shown by `MainScene.tscn` behind the title. "Next" and "Exit" in a battle call `MainScene.open_map()`. The van remembers the level where the player last saw it (`LevelMap.van_level`) and drives on from there; the new job keeps its padlock until the van arrives. A stop's node name is its level. Stops and road come from `tools/map_art/paint/guide_stand.json`, whose shares become map pixels as `((110 + x * 1344) * k, (154 + y * 756) * k)` with `k = 1935 / 1564`; another painting from another blueprint needs them again. The arrow keys follow the `focus_neighbor_*` of the stops, since the guess the engine makes from their places skipped level 3. `playtest_map.gd` checks the map on a phone, a wide phone and a tablet and leaves pictures of it in `captures/new/`.
- **Level Balance**: `tools/level_table.py` prints every level's cats and waves, and `tools/capture/balance_levels.py` plays levels with automatic builders. Levels inherit values they do not set, such as starting coins, from `Map.tscn`. `docs/roster_plan.md` lists which cat unlocks where and why.


## 4. Building & Publishing (Google Play)
- **Automated Script**: `tools/publish_play.py` handles headless Android AAB export (`Android Play` preset in `export_presets.cfg` → `build/cats.aab`) and uploads it to Google Play Internal Testing (`com.vibrunazo.cats`, track `internal`) via the Android Publisher REST API v3 using the service account key at `G:\My Drive\dev\keystores\play-publisher.json`.
- **Typical Usage**:
  - Build, increment `version/code`, and upload: `python tools/publish_play.py --bump --notes "Short release notes"`
  - Build and upload using the current `version/code` (useful if `export_presets.cfg` was already bumped): `python tools/publish_play.py --notes "Short release notes"`
  - Build the signed AAB only: `python tools/publish_play.py --build-only`
  - Upload an already-built AAB: `python tools/publish_play.py --skip-build --track internal`
- **Version Code Check**: Consider checking `version/code` under the `Android Play` preset in `export_presets.cfg` before running `--bump`, since Google Play rejects duplicate version codes and a previous session may have already incremented it.
- **Background Execution**: Gradle export + upload typically takes 30–60 seconds, so running it with a short initial wait and letting it finish as a background task works well.
- **Play Store Link**: After a successful upload, sharing `https://play.google.com/store/apps/details?id=com.vibrunazo.cats` lets the user jump straight to the update page on Android.


## 5. Art: the Affinity workflow
The look of the game comes from Affinity designs: flat fills shaded by the same few layer effects (bevel, inner shadow, outer shadow). New sprites tend to fit in best when they start from an existing design and reuse its effects. Sprites drawn by a script (PIL and similar) looked out of place next to the others and were replaced.

- **Where things live**: the sources are `.afdesign` files in `G:\My Drive\dev\svg\cats\`, named after the sprite (`cat01`, `cat01_hand`, `mouse01`, `cat05_furry`, `sniper_shot`...). Exported PNGs go to `assets/`. New work is best saved under a new name, leaving existing designs as they are.
- **Drawing by script**: `tools/affinity/` holds one script per new design and `kit.js`, the shared helpers (open a template, recolor, draw paths and ovals, copy effects, export, save). `cat07_ninja.js` is a short example of a new cat, `mouse04_mother.js` of a mouse and `props.js` of small props. `title_fighters.js` draws large posed characters on an empty `canvas()`, with `tube()` for limbs and `place()` to turn and scale parts.
  - Try out: `python tools/affinity/build.py cat08_diva --preview` leaves the results in `cats_affinity_work/out` on the Desktop.
  - Install: `python tools/affinity/build.py cat08_diva` copies the PNGs to `assets/` and the design to the design folder. A design that already exists there is kept, since it may hold hand edits; `--force` replaces it.
  - Clean up: `python tools/affinity/build.py --clean` removes the working folder.
- **Connection**: Affinity needs to be running with its MCP server on (port 6767; it answers a few seconds after the app starts). `node tools/affinity_mcp_call.mjs list-tools` checks the connection, and `... call execute_script --script-file <file.js>` runs a script by hand. The SDK documentation is available through the `list_sdk_documentation` and `read_sdk_documentation_topic` tools.
- **File access**: Affinity scripts can only read and write on the Desktop, which is why `build.py` copies templates to a working folder there and the results back.
- **Shading values**: the light comes from the top left in every design (azimuth 135°, elevation 45°), with a bevel depth of 5.

  | Part | Bevel radius / soften / opacity | Inner shadow | Outer shadow |
  |---|---|---|---|
  | Cat body and head | 8 / 8 / 0.5 | 8 | 16 |
  | Cat ears, hands, tail | 5 / 5 / 0.5 | 4 to 8 | 4 (ears 16) |
  | Mouse body and head | 5 / 5 / 0.75 | 16 and 8 | 16 and 12 |
  | Props and costumes | 2 to 6 / 0 to 5 / 0.5 to 0.8 | 2 to 6 | 3 to 5, plus a thin dark outline on hard objects |

- **Sizes**: cat parts are 128x128 and share one document, so body, head and tail line up when exported separately. Hands are 32x32. A mouse body is the 89x60 area at (36, 34) of a 128x128 document, which the `// crop:` line of its script cuts out. The mouse itself only fills about x 51 to 111 and y 50 to 78 of it, with the ears near x 92 and the eyes near x 101, so costumes fit best inside that outline.
- **Checking**: a sheet with the new sprite beside its neighbors on a grass color shows style differences quickly, and a gameplay capture shows whether it still reads at game size.

- **Drawn level map**: `tools/affinity/level_map.js` drew a first map in the look of the battles. The painting below replaced its land and buildings; the van and the medallions in `assets/map/` still come from it: `python tools/affinity/build.py level_map --preview --only van stops` leaves them in the working folder as `map_van`, `map_stop` and `map_stop_locked`. What it taught about shading helps with other large pictures, such as grounds for the levels. The textures are layers named `texture_...` in the designs; their strength and direction are in the `swatch(...)` list of the script, and the tiles come from `tools/map_art/textures/generate.py`. Roads look right when they are sunken as in the battles, with shadow inside the top and left edge and a light lip outside the bottom and right one; an even dark rim makes them bulge like a log. Depth comes from two things the user asked for by name, and `put()` adds both to every solid shape with effects: a bevel about a sixth as wide as the shape (Cat01 has 8 on a body of 48), and a fill that darkens from top to bottom. Inner shadows are 0.5 strong as on the cats, except on hills and other land, where they would dull the bright crests. The shade is deeper in color rather than only darker, since plain darkening turned cheese olive and cream gray. Large areas look flat as one sheet however good the texture is; `hill()` and `folds()` lay them out as long hills with a bright crest and a dark foot.
- **Painted level map**: the user found fronts of houses on land seen from straight above amateurish, however well each was drawn. What worked is a simple 3D model as a blueprint and an image model that paints over it. `tools/map_art/blockout.py` renders the blueprint with Blender, in the viewpoint of the cat stands (`stand`) or with turned buildings (`corner`), and writes where each stop lies on the picture. `tools/map_art/paint/run.py` has Nano Banana paint it through `agy` on the user's plan, e.g. `python run.py stand 16:9 guide_stand.jpg` in that folder; with a small Gemini model passing the order on, four pictures together took under 1% of the weekly limit (`agy usage`; a Claude model for that job took about 1.5% of its own limit per picture). Pictures also have a limit of their own that `agy usage` does not show: after about 14 in five hours it answered 429 and named the hours left. Asking for another viewpoint in words changed nothing, only the blueprint does. The user found the first `stand` painting too painterly next to the game, with its dark outlines and smooth surfaces, and got a better one in the Gemini app from the blueprint alone. The model was the same (`gemini-nano-banana-3`); the look came from a style picture and the words "hand painted textures". Leaving out the style picture and asking for a cozy 3D game with real materials and no drawn outlines gives the look the user likes. If a style picture is needed, as for `corner`, a small cut-out works better than a whole map, whose layout gets copied. What each building is needs saying: without it the theater became a barn or a Greek temple. Small repairs also work as an edit: `river.txt` with the painting as its only picture led the river out of the lake. The model repaints everything for that and dropped a mountain nobody mentioned, so `patch.py` takes only the wanted area over into the original. `widen.py` puts the painting on a larger canvas, `wide.txt` has the land around it painted, and `widen.py join` puts the untouched painting back in the middle; the first try invented a second lake, which was covered with grass and trees from the same corner (`takes/stand_wide.png`). FLUX inpainting did not match the look. `gen image upscale` at its default strength doubled it. The paid API (`gen image generate --engine nano-banana --aspect 3:2 --size 2K --thinking high` with `wide.txt` and the canvas, about $0.05, or $0.11 for 4K) did both better in one go: no invented lake, the middle unchanged and sharper (`takes/option_b_wide.jpg`). The user is fine with it for this. The final map is `tools/map_art/map_final.jpg`, made from `takes/option_b_wide.jpg` with `final.txt` in 4K; `assets/map/map_ground.jpg` is that picture at 3096x2064, since some phones stop at 4096. Medallions, stars, cats and the van stay out of the painting, since the game draws them on top. The takes are in `takes/`, as no picture can be made twice.
- **Things that move on the painted map**: the user found the first van ugly there, since it is drawn flat from the side (2026-12-25). `tools/map_art/van.py` models a new one in Blender, with the camera angle and light of the map, and renders it in any direction. Nano Banana painted over a sheet of five views (`paint/guide_van.jpg`, `van.txt`, `style_van.jpg` as a small cut-out of the map; paid API, 2K, about $0.05) and kept every outline in place, so masks rendered from the model can cut the painting into parts (`paint/takes/van.jpg`). Not in the game yet.
- **Painted art**: the title picture is the exception to the Affinity look. It is generated with an image model (Nano Banana 3) as an epic fantasy war painting, on purpose, for the contrast with the friendly game. Prompts and reference sprites are in `tools/title_art/`, the pictures in `takes/`. There is no seed, so a picture cannot be made again from its prompt. `takes/title_storm.jpg` is the one the user picked; it got more scenery on all sides (`storm_wide.txt`), so it fills screens from 4:3 to 21:9 without cutting a fighter, then the Smooth Generator's `image upscale` doubled it to `storm_final.jpg`. Describing a style in words, rather than naming an artist or feeding in other games' pictures, helps keep the art original.

- **Animated title**: `scenes/UI/TitlePainting.tscn` moves the painting in layers. `tools/title_art/find_fighters.py` tells the fighters apart (only needed for another painting), and `tools/title_art/build_layers.py` cuts `storm_final.jpg` into the pictures in `assets/title/`. How a fighter moves is in the shader parameters of its material, in pixels of the 2688x1792 painting: a body part is a center, a radius and a distance. Parts look best when the radius covers the whole limb, since a limb that is only half inside gets squashed. The shaders are in `resources/title/`. `threat_strength` on the scene sets how far the fighters lunge; the user found the full lunge too much and wants it subtle, and likes the lightning as it is.

## 6. Sound effects
- **Where things live**: finished files are in `assets/audio/`. `tools/sfx/` holds the raw takes, the prompts that made them (`*.json`, for the Smooth Generator) and `build_sfx.py`, which trims, cleans and layers takes into the finished files. Changing a recipe there and running it again tends to work better than editing a finished file.
- **Checking**: `python tools/sfx/check_mix.py` lists every sound as loud as its scene plays it, and flags late, harsh or clipping ones. It helps to run it after adding a sound, since the numbers show problems that are hard to notice without listening.
- **Loudness**: the original sounds set the scale. On the tool's `loud` column, hits sit around -19 to -25, meows at -18, a mouse dying at -13. Frequent sounds work better quieter (armor scales -24, ninja stars -26), and rare important ones louder (stolen cheese -15, the Rat King -13).
- **Crowds**: `Sfx.play_in_crowd()` lets only a few sounds of one kind start together, for anything that can happen to thirty mice at once. A limiter on the Master bus catches the rest.
- **Files from the Godot 3 version** (meows, punches, magic, glass, grass, whoosh) were picked by the user, so new sounds are fitted around them.
- `playtest_sounds.gd` checks that the moments a player needs to notice start their sound.
