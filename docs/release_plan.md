# Release plan: everything around the battles

Status: proposed 2026-12-23 and written down at the user's request. Done so far: the story, the title screen, saved
progress, the level map, the win and lose screens, and the options. The battles are considered polished; of the music, the songs for winning and losing are missing.

Suggested focus: hold new cats, mice and active abilities until these rounds are done. The ten levels take about
40 minutes at normal speed without retries, which is enough for a first release if stars give a reason to replay.

## What is there today (checked 2026-12-24)

- **Progress:** `scripts/Progress.gd` saves the best stars of every level. Winning a level opens the next one.
- **Level map:** `scenes/UI/LevelMap.tscn` shows the ten jobs, their stars and padlocks, the cats that join and the van.
- **Title:** `scenes/maps/MainScene.tscn` holds the title and the level map. Settings opens the options.
- **After a battle:** `scenes/UI/JobReport.tscn` shows the client's review, the stars and the next cat, or the mice that got through and a tip.
- **Pause:** still plain text over a tinted battle.
- **Options:** `scenes/UI/OptionsMenu.tscn` has the volume of music and sounds, the language, whether upgrades ask first, the
  credits and starting over. `scripts/Config.gd` saves them.
- **Android:** the back button goes back a step everywhere (tested in the emulator). The launcher icons in `export_presets.cfg` are empty and the splash is Godot's.
- **Missing:** a story, a tutorial, introductions of new mice. Only the clients' reviews tell what the cats do and for whom.

## Rounds

The order matters: the story decides what the map, title, music and store page show, and the map, win screen and options
depend on progress being saved. Saving and unlocking levels do not depend on the story, so they can go ahead.

### 0. Story, name and how it earns
- The user pointed out on 2026-12-23 that screens like the title need this first: why do the cats fight these mice?
- Decided on 2026-12-24: the cats are hired exterminators, so each level can be another client in another biome. The
  premise, the ten jobs (approved) and name ideas are in `docs/story.md`.
- New ground pictures for the biomes are part of the work now. Done on 2027-01-01: the meadow of level 1, which the user picked
  after several versions. Since 2027-01-02 the road is laid by the game, so levels share such a picture, and level 2 has its
  golden field. Both got scenery as tiles to paint with. Left: the other eight, `docs/story.md` says what each place is.
- The name stays "Cats vs Mice" ("Gatos x Ratos" in Portuguese) for now (user, 2026-12-24).
- The game is meant to earn money (user, 2026-12-23). How is not decided, and it affects the menus, the level map, the
  privacy policy and the store page. The repository is public and has no license file, which is worth a thought
  before selling the game.

### 1. Progress and the level map
- Done on 2026-12-24: levels unlock one by one, with up to three stars for the cheese saved. Progress and the language
  are saved, and Play opens the map on the next level to beat.
- Done on 2026-12-25: the level map replaced the list. A road leads through ten stops, one per level. Each shows its stars or
  a padlock and the cat that joins there. One tap sends the van there, and a start button appears when it arrives. After a win the van drives to the next job and
  its padlock comes off.
- A picture of the map goes to the user for approval before the screen is built. Drawn on 2026-12-25. The user approved the
  general direction and asked for textures as polish, which GPT-6.3 Astra added the same day at the user's request.
  Then the user found it still too flat, so it got hills, large bevels and gradients like the cats have.
  The bottom row is worked by day, the top row in
  the evening, and the last job is next door to the first. Cats that have not joined yet are silhouettes.
- The user rejected that layout on 2026-12-25: the buildings are good on their own, but fronts of houses on land seen
  straight from above look amateurish, building corners hang over the road, and the farmland is a crude polygon.
  Agreeing on a rough layout before drawing any detail saves a lot of rework.
- **Final picture (user, 2026-12-25): `tools/map_art/map_final.jpg`**, 4992x3328, shown as it is in the game in
  `docs/level_map_phone.jpg` and `docs/level_map_tablet.jpg`. Nano Banana painted it over a 3D blueprint in the viewpoint of
  the cat stands. The river runs out of the lake, and the user likes the metal silo. It covers 1935x1290 of the game's pixels
  with the 1664x768 screen in the middle, for tablets and wide phones. The stops are in `tools/map_art/paint/guide_stand.json`,
  as shares of the 1344x756 painting that lies at (110, 154) of a 1564x1042 canvas.
- Movement on the map, to try out one by one (user, 2026-12-25). Smoke from both chimneys, running water, wind in flowers, wheat and trees, and passing gulls are in
  (2026-12-26). The painting leaves these out on purpose, so the game can add them.
- Done on 2026-12-26: the back button pauses a battle, goes back a step in menus and leaves the game only from the title.
- A home base where the player goes back to upgrade the cats comes later (user, 2026-12-25). Where it goes is open. Suggested:
  a screen of its own inside the agency, opened by tapping the agency's building on the map, with the van staying the
  marker for the next job. Leaving room for that tap on the map screen is enough for now. The user could not
  find the agency on the mock-up (2026-12-25): behind its padlock it looks like any other level, so a home base there
  needs a clear sign of its own, open from the start and apart from the stop of level 10. Lasting upgrades would need
  something to pay with and a new look at the balance, since the levels are balanced without them.

### 2. Winning and losing
- Done on 2026-12-26: both are one screen, the client's review on a clipboard. Winning counts up the stars and the saved
  cheese, tells what the next star takes and introduces the cat of the next level. Losing shows which mice took the most
  cheese and which cat handles them. A lost job gets no star rather than one, as on the map.
- Each of the ten clients has a line for one, two, three and no stars, in English and Portuguese.

### 3. Title screen and options
- A showdown as in a fighting game (user, 2026-12-24): cats on the left and mice on the right, in menacing fight poses,
  with a proper logo. One big Play button continues where the player left off.
- Painted like the box cover of an epic fantasy war game, for the contrast with the silly little game (see `story.md`).
  Done on 2026-12-24: the "Storm" picture, Play in the middle, Settings and Exit beside it.
  The painting moves (user, 2026-12-24: "it should be animated"): the fighters breathe and threaten each other,
  lightning strikes, clouds roll, rain and embers fly. The title is set in Permanent Marker, which the user picked.
- Done on 2026-12-26: options with music and sound volume, language, upgrade confirmation, credits and starting over. The title
  and the pause menu open them. The flag on the title moved there.
- The pause menu is still plain text. It could get the look of the options and the report.

### 4. Music
- One matching set: title, level map, a theme for each level that fits its place, win and lose. The user asked for the themes
  on 2026-12-31, instead of the calm and tense battle songs planned before.
- Candidates come from the Smooth Generator (ACE-Step is fine for shipped games). The user picks music by ear.
- Started on 2026-12-30 with the title song, as the user asked. `tools/music/title.json` holds five styles: epic war, mock-heroic,
  metal showdown, western standoff and agency jazz. The style the user picks sets the other songs.
- Title: done on 2026-12-30. The user picked the metal showdown (take 3A of the listening page) by ear. It starts with the first
  lightning, loops without its opening and fades over to the song of the map. Since 2026-12-31 the lightning strikes on its big
  hits, as the user asked. On 2027-01-02 a lead guitar took the place of its shrill strings. The other songs should fit it.
- Level themes and the map: done on 2026-12-31. `tools/music/levels.json` holds the styles the user chose from by
  ear: for each place a relaxed one with instruments of the place, and the same place with the guitars of the title song. The
  picks were MA, 2B, 3B, 4B, 5A, 6B, 7D, 8B, 9B and 10B, so mostly the ones with guitars; its "offered" list tells which take that is.
  Level 1 keeps "Mall", which the user likes. "Distance" and "Happy Memories" are gone.
- Level 7: the user found both swing songs horrible and asked for three more. The tango with metal guitars (7D) is "amazing".
- Still to do: the win and lose songs.

### 5. First minutes
- Level 1 teaches placing and upgrading a cat. Each new mouse gets a short introduction.

### 6. Store release
- App icon (adaptive), splash, the name from round 0, no "dev #N" stamp in
  release builds, privacy policy, screenshots, store text, content rating.

### Later, after the release rounds
- Extra jobs at each house once the story is won (user, 2026-12-31): a few more levels per place, on the same ground and with the
  same song. `docs/story.md` has the reason in the story. `LevelMap` and `Progress` expect one level per stop so far, so a stop
  needs a way to choose between its jobs.
- The home base for upgrading cats (see the level map above), which would give the stars and coins of extra jobs a use.

## Music and sound rights

Read from search results on 2026-12-23, except where noted; the license pages were not opened.

| Track | Used in | What was found |
|---|---|---|
| The `.ogg` songs, made for this game with ACE-Step 1.5 (MIT) | Title, level map, levels 2 to 10 | Settings of the takes are in `tools/music/takes/manifest.json` |
| The stingers, One Man Symphony | Win, game over | CC BY 4.0, commercial use allowed. The author's pages disagree on whether credit is needed, so the credits name them |
| "Mall", Komiku | Level 1, and any new level without a song of its own | CC0 according to its page on the Free Music Archive (search result, 2026-12-26). A comment there reports copyright claims on YouTube videos that use it, which could hit trailers. Level 1 keeps it: the user likes it |

Sound effects by others, from the tags in the files and search results of 2026-12-26: qubodup's punches and magic, rubberduck's
breaking glass and the crunches of StarNinjas (recorded by their brother Tito) are CC0. The van's engine comes from
a CC0 recording of the Happy Soul Music Library. The origin of the meows, the kick and the flags is unknown. The credits in
`scenes/UI/CreditsList.gd` name the known ones. No scene uses `electric_high_tempo2.wav` (made from a recording by InspectorJ
on Freesound, who usually asks for credit) and `forceField_003.wav`, yet both are in the APK, so removing them is simplest. `tools/sfx/takes/manifest.json` records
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
