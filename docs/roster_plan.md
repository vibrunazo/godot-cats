# Roster plan: next cats and mice

Status: approved 2026-12-22, with the Nurse mouse held back until active abilities exist. All four rounds are
built (2026-12-22) and wait for a play session. The Diva and Prankster were moved ahead of the Handy cat. The Nurse
has no round. Numbers are starting points for playtesting, not targets to test against.
Figures about the current game were read from the scenes and scripts on 2026-12-22.

## Who unlocks where

Level 1 starts with the two base cats and every level adds one (user's request, 2026-12-22), so new cats show up
early. Each unlock comes with the mouse it answers, and no level sends a mouse before its answer is on offer.
`playtest_unlocks.gd` checks both, and the build bar lists the cats in this order.

| Level | New cat | New in the waves |
|---|---|---|
| 1 | Frisky and Witch | Regular mice and tiny swarms |
| 2 | Fat | Big single mice |
| 3 | Ninja | Armored packs, then giants without armor for the Fat cat |
| 4 | Handy | Mother rats |
| 5 | Furry | Kangaroo mice, which hop over traps |
| 6 | Detective | Burrowing mice, which pass under traps |
| 7 | Diva | Pranksters |
| 8 | Sniper | Few mice with a lot of health, seen from afar, and an armored giant finale |
| 9 | Lucky | Everything, in dense rushes with quiet gaps that forgive an early investment |
| 10 | None, the roster is complete | The Rat King, with everything else around him |

## What the roster was missing before round 1

| Unit | Job today |
|---|---|
| Frisky cat, $10 | Cheap single target, aims at the highest HP |
| Witch cat, $15 | Splash |
| Fat cat, $20 | Eats any one unarmored mouse whole, whatever its HP, then sleeps 9 s |
| Detective cat, $16 | Reveals burrowers |
| Furry cat, $14 | Slows, grounds kangaroo mice |
| Sniper cat, $22 | Long range, aims at the highest HP |
| Regular, tiny swarm, burrowing, kangaroo mice, plus the armor component | HP, numbers, hiding, speed, hit count |

Gaps on the cat side:

- **Hit count.** Armor loses one scale per hit, whatever the damage. Before upgrades, the fastest
  scale breaker on a single mouse is the Furry cat at 0.9 scales/s. The Witch breaks one per mouse in her splash,
  but only every 2.1 s. Level 3 has 268 scales and level 4 has 418.
- **Quiet time.** No cat does anything useful when no mouse is in range.
- **Neighbors.** No cat affects another cat, so where cats sit relative to each other does not matter.
- **Economy.** Coins come from kills only, and there is no way to invest.

Gaps on the mouse side:

- No mouse helps another mouse. (Waits for the Nurse, see Later.)
- No mouse does anything to a cat.
- No mouse reacts to how it was killed.
- There is no boss, and one Fat cat bite removes even a 3,200 HP mouse.

The build bar had exactly four empty slots (`Slot7` to `Slot10` in `Map.tscn`), so this plan is four
cats, three new mice and one new level per round (7 to 10).

## The set

The level ideas are the original ones. The cats have since moved to the levels above.

| Round | Cat | Mouse | Level idea |
|---|---|---|---|
| 1 | Ninja cat (Gato ninja) | Mother rat (Mamãe rata) | Armored packs and families |
| 2 | Diva cat (Gata diva) | Prankster mouse (Rato brincalhão) | Few good cells, so cats cluster |
| 3 | Handy cat (Gata faz-tudo) | None new: kangaroo, burrowing and tiny mice already test her traps | Long quiet gaps, then rushes |
| 4 | Lucky cat (Gato da sorte) | Rat King (Rei Rato) | Long level with a boss finale |

## Cats

### Ninja cat, $18: many small hits
- Black cat with a red headband. Throws 3 stars per attack: 8 damage each, every 1.5 s, range 1.2 m.
- One star finishes one pup or tiny mouse (8 HP or less), which is what makes the volley an answer to families.
- One star per mouse, furthest along first. With fewer mice than stars, the spare stars go round again.
- Breaks 2 scales/s on a single mouse, about double any current cat before upgrades. Damage is 16/s, close to a Frisky cat that costs $10,
  so it is a poor buy against plain high HP.
- Upgrades: **Extra Star** ($14, 4 stars) then **Star Storm** ($24, 6 stars);
  **Sharp Edge** ($12, +6 damage per star) then **Shadow Step** ($20, -30% cooldown).
- The speed comes from the volley rather than a short cooldown. The throw leaves at the start of the 0.8 s attack
  animation, so shorter cooldowns work but cut the swing short. A fully upgraded Furry cat is already at 0.66 s.

### Handy cat, $16: works while the road is empty
- Calico with a yellow hard hat and a tool belt. Sits beside the road like any cat and tosses mousetraps onto it.
- One trap every 3 s, up to 4 waiting, range 1.1 m. A trap hits the first mouse to touch it for 50 damage and
  holds it for 0.8 s.
- About 17 damage/s in a constant fight, but 200 damage already waiting when a wave arrives.
- Burrowed mice pass underneath. Kangaroo mice clear traps mid-hop unless a Furry cat has grounded them, though a
  hop that happens to end on a trap is caught.
- Upgrades: **Assembly Line** ($16, sets traps 40% faster) then **Toolbox** ($14, 7 traps waiting);
  **Stiff Spring** ($14, +35 damage) then **Cheese Bait** ($28, the snap also hits mice within 30 cm).
- Upgrades and a Diva's cheer also strengthen traps already waiting.
- Tiny mice (8 HP or less) are too light to set a trap off, so swarms stay the Witch's job.
- A trap counts as one hit, so it breaks one scale. Traps leave with the cat when she is sold.
- With mice in range she tosses ahead of them; otherwise she spreads the traps out over her stretch of road.
- First tried at 40 damage every 4 s, which made her the weakest cat for her price. Toolbox came first then and hardly
  helped, because four traps were rarely all used before she had replaced them.
- Alone on level 9 (health taken off the mice): Handy 3,100, Frisky 2,500, Ninja 3,100, Witch 5,000. With every
  upgrade: Handy 13,800, Ninja 13,300, Witch 8,900, Frisky 8,100.

### Diva cat, $20: makes neighbors better
- White Persian with a tiara and a pearl necklace. Does not attack. Cats whose cell center is inside her circle
  (the 8 surrounding cells) get -25% cooldown and recover from frights in half the time.
- Two Divas do not stack on the same cat, and a frightened Diva cheers nobody. Weak early, strong once her
  neighbors are upgraded.
- Upgrades: **Encore** ($16, reaches 12 cells) then **Standing Ovation** ($24, neighbors also get +30% damage);
  **High Note** ($18, every 9 s freezes all mice within her current range for 1.5 s) then **Shattering Note** ($26, the note
  also breaks one scale on each of them).
- Simulated on level 8 with four neighbors, she does about as well as three upgraded Frisky cats for the same money.
  Results vary a lot from run to run, so a real play session says more.

### Lucky cat, $25: economy
- Maneki-neko: white, red collar, gold bell, one paw waving. Does not attack. Mice killed inside her 1 m range
  pay +25% coins, so she competes with attackers for the best cells.
- The bonus and the income stop while she is frightened, and a Diva makes the income come faster. Her tooltip shows what
  she has earned so far, and a coin pops up for every whole coin.
- Upgrades: **Bigger Bell** ($14, range 1.4 m) then **Gold Coin** ($24, +45% instead of +25%);
  **Piggy Bank** ($14, 1 coin every 5 s) then **Savings** ($22, 2 coins every 5 s).
- Simulated without upgrades, bought third and placed beside the attackers, she brought in about $110 on level 9 and
  $40 on level 10. She takes 2 to 3 minutes to pay for herself, so she suits long levels. An early one
  makes level 9 easier, while on level 10 it is a gamble; there she does better after three or four attackers.
- Cats refund 80%, which would make her nearly free to try. A 40% refund for her keeps it a real choice.
- Two Lucky cats do not stack on the same kill.

## Mice

HP comes from the wave, as it does today. Speeds are multipliers on the speed the wave gives.

### Mother rat: how you kill her matters
- 130 to 200 HP, 0.85x speed, pups riding on her back. When killed, 5 tiny pups (8 HP or less) scatter and run on.
- **Answer:** Witch or Ninja for the pups. A Fat cat swallows the whole family, so no pups appear. That gives
  him a job armor usually takes away; an armored mother asks for both.

### Prankster mouse: the first mouse that bothers cats
- 70 to 120 HP, 1.1x speed. Every 7 s tosses a cucumber at the nearest cat within 220 px that
  can be scared. The cat leaps in fright
  and stops attacking for 2.5 s, then cannot be scared again for 8 s.
- A sleeping Fat cat does not notice.
- **Answer:** the Sniper outranges it, cats that are spread out lose less, and a Diva halves the fright of her
  neighbors.

### Rat King: boss
- One per level, about 5,000 HP, 6 scales, crown and cape. Walks at a fixed 24 px/s, about 0.6x a regular mouse, so the
  fight does not depend on a lucky roll. Hits do not make him pause as they do other mice. Calls 8 tiny mice at 75%, 50% and 25% HP.
- Too big to swallow: once the armor is gone, a Fat cat bite deals the cat's 800 damage instead.
- Like other mice he shrinks as he loses health, which stands in for a health bar.
- Reaching the cheese costs 19 life, plus 0.2 for each guard he has not called. Guards he never called scatter when he
  falls. In simulations he fell about halfway down the road after a minute or so.
- **Answer:** everything together. Ninja for the scales, Fat cat and Sniper for the HP, Witch for the guards.

### How each new mouse reacts to existing effects

| | Fat cat bite | Slow | Stun and knockback | Armor | Tiny young or guards |
|---|---|---|---|---|---|
| Mother rat | Eaten, no pups | Normal | Normal | Works | 5 on death |
| Prankster | Eaten | Normal, still throws | No throw while stunned | Works | None |
| Rat King | 800 damage | Half strength | Immune | Works | 8, three times |

## Shared work, in the round that first needs it

1. **Done: choose which cats a level offers.** `available_cats` on `Map.gd` lists them, and each level adds one to the list of
   the level before it.
2. **Done: mice that spawn mice.** A wave can set `young`, and `GameData.mouse_young` holds the default per type.
   `ini_waves` fixes `spawn_max` and `total_worth` up front, and the win check
   compares against them, so pups and escorts need counting there. Suggested rule for young that have not appeared
   yet: they share their parent's fate. Eaten or killed with it, they count as kills; if it reaches the cheese, they
   count as stolen and cost life. Without a rule for every exit, a level can end early or not end at all.
3. **Done: several shots per attack.** `Cat.fire_bullet_at()` launches one bullet at any mouse.
4. **Done: traps on the road.** `Map.traps` holds each `Mousetrap` as a distance along the road, and every mouse reports
   the stretch it walked to `Map.trip_traps()`. No physics is involved. `Mouse.is_on_ground()` says who passes safely.
5. **Done: temporary effects on cats.** `get_damage()` and `get_cooldown()` in `Cat.gd` apply cheers on top of the
   upgraded values. `Map.refresh_cheers()` works them out again whenever a cat changes, and `Cat.scare()` handles frights.
6. **Done: stat text for cats that do not attack.** A cat can override `get_stats_text()`, as the Diva does.
7. **Done: a mouse that resists.** `Mouse.can_be_swallowed()`, `apply_stun()`, `push_back()`, `apply_entangle()` and
   `_on_hurt()` can each be overridden, as `MouseKing` does. `Map.release_young()` can let out part of the young.
8. **Done: bonus coins.** `Map._pay_lucky_bonus()` adds them to `coins` only. Adding them to `kill_worth` would trigger
   the win early.

## Per-unit checklist

- **Cat:** `GameData` entry and scene, `CatNN.gd` and `.tscn`, two upgrade chains of two, button in its slot,
  projectile and blast if it has one, body/head/hand/tail sprites plus the icon, English and pt_BR strings.
- **Mouse:** script and scene, `mouse_scenes` key, armor offset and size, wave entries.
- **Both:** a `tools/capture/playtest_*.gd` that checks the mechanic rather than the balance numbers.
- **Level, one per round:** `MapNN.tscn` with road (`tools/make_road.py`) and waves, a rough balance check with
  `tools/capture/simulate_level.gd`, `next_map` on the level before it (the last level points to
  `MainScene`), and one of the disabled placeholder buttons in `LevelSelectMenu.tscn`.
- **Art:** start from an existing Affinity design and reuse its effects. See "Art: the Affinity workflow" in `AGENTS.md`;
  `tools/affinity/cat07_ninja.js` shows the shortest route, which is to recolor Cat01 and draw the costume on top.
- **Sound:** Smooth Generator, with short clips to pick by ear. The sounds of rounds 2 to 4 are first
  picks and wait for a polish pass (jobs in `tools/sfx/`). For the traps only the first take of `handy.json` was made,
  layered with the cucumber thud.

## Later: Nurse mouse, once active abilities exist

The planned main counter is an active ability the player clicks to target-fire her, so she waits for that system.
Until then nothing lets the player choose a target, and Frisky, Fat and Sniper cats aim at the highest HP, so they
would shoot her patients instead.

- 60 to 110 HP, normal speed, white cap with a red cross. Every 2.5 s heals mice within 130 px for 6% of their
  maximum HP, up to 30. Does not heal herself, other nurses or armor. No healing while stunned.
- Mice already grow and shrink with HP, so healing is visible without new effects.

## Alternates

- **Flying squirrel** (mouse): glides once across a bend. Checked against the real roads with a 270 px reach and a
  900 px cap, there is a usable bend on every level except 1, skipping 16% to 38% of the road. It is the strongest
  alternate, since it changes where cats should go. It is also the riskiest to build, because the mouse has to leave
  its path and rejoin it.
- **Opossum** (mouse): plays dead at 0 HP and gets up once if nothing hits it again. Needs its own win accounting.
- **Chef cat** (cat): damage over time. Better done first as a Witch fix, below.

## Found along the way

- The Witch's Fireball says it burns mice, but no burn exists. It is a 26-damage hit with half the splash radius
  of her normal shot.
- Difficulty used to drop after level 4 and was evened out with the new unlock order. Total health says little about
  it, since kills pay for more cats: level 3 has more health than level 8 and is easier. What
  `tools/capture/balance_levels.py --health` measures works better: how much healthier the mice can get before an automatic
  builder loses. On levels 1 to 10 that was about 2.5, 1.8, 2.5, 1.4, 1.45, 1.5, 1.35, 1.2, 1.4 and 1.1 times (2026-12-22, one
  to four runs each, and some levels were adjusted a little afterwards). Level 9 was at 1.2 before the Lucky cat. Base cats alone lose levels 6, 9 and 10, to burrowers.
- More mice also means more coins, so adding mice to a wave can make a level easier. Health, armor and the pace of
  the first two minutes do more. A mouse just below 124, 243 or 392 HP pays least for its health.
- Cats 4 to 6, the burrowing and kangaroo mice, levels 6 to 8 and rounds 1 and 2 were committed together
  on 2026-12-22, because they share files.
