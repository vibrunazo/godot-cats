# Release plan: everything around the battles

Status: proposed 2026-12-23 and written down at the user's request. Done so far: the story, the title screen and saved
progress. The battles are considered polished; the level map, win and lose screens, options and music are still to do.

Suggested focus: hold new cats, mice and active abilities until these rounds are done. The ten levels take about
40 minutes at normal speed without retries, which is enough for a first release if stars give a reason to replay.

## What is there today (checked 2026-12-24)

- **Progress:** `scripts/Progress.gd` saves the best stars of every level. Winning a level opens the next one.
- **Level select:** `scenes/UI/LevelSelectMenu.tscn` is a scrolling list with stars and padlocks, until the map replaces it.
- **Title:** `scenes/maps/MainScene.tscn` holds the title and the level select. The Settings button in `MainMenu.tscn` has
  no signal connected. The language choice is remembered.
- **Pause, win and game over:** text over a tinted battle. Only the win screen shows a result, the stars.
- **Options:** `scripts/Config.gd` has one setting, `confirm`, which no screen can change. The volume is fixed in
  `Global.master_volume`; the buses for music, sfx and ui already exist.
- **Android:** no `quit_on_go_back` setting, so by Godot's default the back button closes the game mid-battle (not
  tested on a device). The launcher icons in `export_presets.cfg` are empty and the splash is Godot's.
- **Missing:** a story, credits, tutorial, introductions of new mice. No text in the game says why cats guard cheese, who the
  mice are or where any of it happens.

## Rounds

The order matters: the story decides what the map, title, music and store page show, and the map, win screen and options
depend on progress being saved. Saving and unlocking levels do not depend on the story, so they can go ahead.

### 0. Story, name and how it earns
- The user pointed out on 2026-12-23 that screens like the title need this first: why do the cats fight these mice?
- Decided on 2026-12-24: the cats are hired exterminators, so each level can be another client in another biome. The
  premise, the ten jobs (approved) and name ideas are in `docs/story.md`.
- New ground pictures for the biomes are part of the work now, and changing them is easiest before the level map is drawn.
- The name stays "Cats vs Mice" ("Gatos x Ratos" in Portuguese) for now (user, 2026-12-24).
- The game is meant to earn money (user, 2026-12-23). How is not decided, and it affects the menus, the level map, the
  privacy policy and the store page. The repository is public and has no license file, which is worth a thought
  before selling the game.

### 1. Progress and the level map
- Done on 2026-12-24: levels unlock one by one, with up to three stars for the cheese saved. Progress and the language
  are saved, and Play opens the list on the next level to beat.
- The level list becomes one picture of the place the story happens in, seen from above and drawn like the battles. A
  mouse trail runs through it with ten stops, one per level. Each stop shows whether it is locked, its stars and the cat
  it unlocks. Tapping a stop plays that level. This is a new screen, not something that exists already.
- A picture of the map goes to the user for approval before the screen is built. Drawn on 2026-12-25. The user approved the
  general direction and asked for textures as polish, which GPT-6.3 Astra added the same day at the user's request.
  Then the user found it still too flat, so it got hills, large bevels and gradients like the cats have:
  `docs/level_map_tablet.jpg` and `docs/level_map_phone.jpg`. The bottom row is worked by day, the top row in
  the evening, and the last job is next door to the first. Cats that have not joined yet are silhouettes.
- The user rejected that layout on 2026-12-25: the buildings are good on their own, but fronts of houses on land seen
  straight from above look amateurish, building corners hang over the road, and the farmland is a crude polygon.
  Agreeing on a rough layout before drawing any detail saves a lot of rework.
- The user then had Nano Banana repaint the map as a cozy 3D game, liked that far better, and asked for the viewpoint of the
  cat stands, and for the isometric look of an earlier test beside it. Both were painted over a 3D blueprint on 2026-12-25:
  `docs/level_map_stand.jpg` and `docs/level_map_corner.jpg`. The user prefers the cat stand view ("99% there") but found it
  too painterly, and made a version with more real textures from the same blueprint in the Gemini app. `docs/level_map_stand.jpg`
  was then painted again in that look. The user picked ours (2026-12-25), and the river, which came out from under
  a small mountain, now flows out of the lake: `tools/map_art/paint/takes/stand_river.png`. Three more
  versions were painted from the corrected blueprint: the user is comparing `takes/option_a.jpg` (2) and `takes/option_b.jpg` (3)
  and likes the metal silo of 3. Versions 1 (`takes/stand_wide.png`) and 3 (`takes/option_b_wide.jpg`) have the extra land for
  tablets and wide phones, 1935x1290 in the game's pixels with the 1664x768 screen in the middle. The picked one can come
  from the paid API in 4K, sharp enough for tablets. Next: build the screen with medallions, stars, cats and the van on top.
- Movement on the map, to try out one by one (user, 2026-12-25): smoke from the chimneys, birds, a water shader for the river
  and the lake, flowers swaying in the wind. The painting leaves these out on purpose, so the game can add them.
- The back button pauses a battle and goes back a step in menus.
- A home base where the player goes back to upgrade the cats comes later (user, 2026-12-25). Where it goes is open. Suggested:
  a screen of its own inside the agency, opened by tapping the agency's building on the map, with the van staying the
  marker for the next job. Leaving room for that tap on the map screen is enough for now. The user could not
  find the agency on the mock-up (2026-12-25): behind its padlock it looks like any other level, so a home base there
  needs a clear sign of its own, open from the start and apart from the stop of level 10. Lasting upgrades would need
  something to pay with and a new look at the balance, since the levels are balanced without them.

### 2. Winning and losing
- Winning counts up the stars, then reveals the new cat.
- Losing shows which mouse got through and which cat handles it.

### 3. Title screen and options
- A showdown as in a fighting game (user, 2026-12-24): cats on the left and mice on the right, in menacing fight poses,
  with a proper logo. One big Play button continues where the player left off.
- Painted like the box cover of an epic fantasy war game, for the contrast with the silly little game (see `story.md`).
  Done on 2026-12-24: the "Storm" picture, Play in the middle, Settings and Exit beside it.
  The painting moves (user, 2026-12-24: "it should be animated"): the fighters breathe and threaten each other,
  lightning strikes, clouds roll, rain and embers fly. The title is set in Permanent Marker, which the user picked.
- Options: music and sound volume, language, upgrade confirmation, credits, reset progress.

### 4. Music
- One matching set: title, map, calm battle, tense battle, Rat King, win and lose.
- Candidates come from the Smooth Generator (ACE-Step is fine for shipped games). The user picks music by ear.

### 5. First minutes
- Level 1 teaches placing and upgrading a cat. Each new mouse gets a short introduction.

### 6. Store release
- App icon (adaptive), splash, the name from round 0, no "dev #N" stamp in
  release builds, privacy policy, screenshots, store text, content rating.

## Music and sound rights

Read from search results on 2026-12-23, except where noted; the license pages were not opened.

| Track | Used in | What was found |
|---|---|---|
| "Distance", Anno Domini Beats | Levels 2 and 4 | No license found that covers games. If it came from the YouTube Audio Library, that license reportedly covers only YouTube videos. Worth replacing before any release |
| "Happy Memories" and the stingers, One Man Symphony | Menu, pause, win, game over | Commercial use allowed with credit |
| "Mall", Komiku | Default for levels | Another track of the same album is CC0; this one is not confirmed |

Some original sound effects carry credits too (qubodup's punches and Tito9's crunches from opengameart.org), and the origin
of the others is unknown. The credits screen is a good moment to sort that out. `tools/sfx/takes/manifest.json` records
the generated ones.

## Google Play rules

Read from Google's own pages on 2026-12-23. They change often, so checking again before release is worthwhile.

- **12 testers for 14 days:** only for personal accounts created after 13 November 2023. Older personal accounts and
  organization accounts are outside it.
  [Source](https://support.google.com/googleplay/android-developer/answer/14151465?hl=en)
- **Identity verification:** accounts from before September 2023 had their own deadlines, with rollout until February 2025
  plus an optional 90 days. An unverified account has its profile and apps removed.
  [Source](https://support.google.com/googleplay/android-developer/answer/14177239?hl=en)
- **Inactive accounts are closed:** an account over a year old that never submitted an app for review, or one with under
  1,000 installs, unverified contact details and no Play Console use for 180 days.
  [Source](https://support.google.com/googleplay/android-developer/answer/11605267?hl=en)
- **Trader declaration:** due 1 February 2027 for every active account. Ads, purchases or a price point towards "trader",
  which shows the developer's address and phone number publicly on a personal account. [Source](https://support.google.com/googleplay/android-developer/answer/17594752?hl=en)
- **App registration:** each Play app has to be registered in Play Console since 30 September 2026. Most were registered
  automatically; the Play Console home page shows which.
  [Source](https://android-developers.googleblog.com/2026/06/android-developer-verification.html)
- **Android version:** new apps and updates need to target API 36 (the number comes from a
  search result). Build 8 does.
  [Source](https://support.google.com/googleplay/android-developer/answer/11926878?hl=en)
