# Story

**Decided by the user, 2026-12-24:** the cats are hired exterminators. Different people in different places have different
pest problems, and that is the reason why levels can take place in very different biomes.

**Approved the same day:** the ten jobs below, and a title screen in the style of a fighting game. The name is still open.

## Premise

Frisky and Witch are two broke cats who open a pest control agency. Every level is a job for a new client. The mice at
each job look unrelated, until it turns out that all the gangs work for the Rat King. When the agency has cost him enough,
he comes for its own pantry.

What this explains in the game as it is:

| In the game | In the story |
|---|---|
| Starting coins | The client's advance |
| Coins per mouse | The bounty per head |
| Stars, when they exist | The client's review, with a one-line comment |
| A new cat per level | Someone met on the job who joins the agency |
| Armored mice and the Rat King | The gangs get better equipped as their boss takes notice |

## Jobs

The cats and mice are those each level already has (see `roster_plan.md`), so roads, waves and balance can stay.

| Level | Client and place | Ground | What the mice want | New cat | Why these mice |
|---|---|---|---|---|---|
| 1 | Old lady's cheese shop, back garden | Grass, as today | Cheese | Frisky and Witch, the founders | Ordinary mice, an easy first job |
| 2 | Farm at harvest | Golden field | Pumpkins | Fat, the farm's lazy cat | Big mice, fattened on corn |
| 3 | Mountain temple | Raked pale sand and moss | Rice balls | Ninja, trained there | The first gang in armor |
| 4 | Building site | Gray concrete | Lunch boxes | Handy, from the crew | Mother rats nest in the unfinished house |
| 5 | Desert diner | Red sand | Pies | Furry, shedding in the heat | Kangaroo mice live here |
| 6 | Foggy manor at night | Dark blue-green lawn | The banquet | Detective, already on the case | Burrowers dig up the lawn. First hint of the Rat King |
| 7 | Theater on opening night | Stage boards, red carpet as the road | The buffet | Diva, the star of the show | Pranksters are out to ruin it |
| 8 | Ski lodge | Snow | Fondue | Sniper, the mountain ranger | Few, tough mice, seen from afar |
| 9 | Harbor | Planks and wet stone | Fish crates | Lucky, the fishermen's charm | Every ship brings a rush, with quiet in between |
| 10 | The agency's own street at night | Cobblestones | The agency's pantry | None, the team is complete | The Rat King comes in person |

New jobs in new places are an easy way to add levels after the release.

**After the story** (idea of the user, 2026-12-31, not planned in detail yet): the ten levels are the story. Once the Rat King
is beaten, a few more levels open at each house. The clients calling the team back is a natural reason for it. Each place
keeps its spot on the map, its ground and its song, so an extra job mostly needs a road, waves and a line from the client.
All ten cats are there by then, so every extra job can mix any mice, unlike the story levels, which only bring what the cats
so far can answer.

## Telling it

- A short opening, a job card before each level (client, place, problem), a line or two when a cat joins, the
  client's review at the end, and an ending after level 10.
- Tone: deadpan and silly, like the existing texts ("Eats and sleeps. That's pretty much all he does.").
- Clients can stay off screen, as a name and a voice on the job card, which avoids drawing people.

## Screens that follow from it

- **Title:** a showdown as in a fighting game, asked for by the user: cats on the left, mice on the right, in menacing
  fight poses against each other. (An office with a ringing phone was turned down.) It looks like the box cover of an
  epic fantasy war game, painted in full earnest: the joke is the contrast between grand concept art and a silly,
  friendly little game (user, 2026-12-24). The user picked
  "Storm" out of five candidates (`docs/title_takes.jpg`), and it is in the game: `docs/title_screen.jpg`. A first version
  drawn in Affinity was turned down. The fighters first wore armor and
  carried weapons the game does not have. Since 2026-12-29 they wear what their sprites have and what goes with it, such as a
  robe for the witch, and have the bodies of real cats and mice instead of muscles, as the user asked. How the picture was
  made is in `AGENTS.md`, under the art workflow.
- **Level map:** the region with its ten places, and the agency's van driving from job to job.
- **Winning:** the client's review and the new colleague. **Losing:** an angry review with no stars, and a tip beside it. The
  clients and their lines are in the translations, as `client_<level>` and `review_<level>_<stars>`.

## Name

The game stays **Cats vs Mice** (**Gatos x Ratos** in Portuguese) for now (user, 2026-12-24).

An idea that was not taken up: **Hired Claws** in English, after "hired guns", and **Gatos de Aluguel** in Portuguese,
after "assassinos de aluguel". A quick web search on 2026-12-24 found no game with either name. That is not a
trademark check. "Cats vs Mice" is close to several existing games about cats defending food from mice.

## What it takes

- **Ground:** level 1 lies on a meadow made by `tools/ground/build.py` from the blades in `terrain.afdesign`, and the game lays its
  road on it (see "Grounds of the levels" in `AGENTS.md`). Any other level can use the same picture with its own road. The
  golden field of level 2 is made from the same blades in other colors, with ears of wheat, poppies and cornflowers. Both have
  scenery that belongs to their place: the garden of the cheese shop a pond, a cabbage bed and flowers, the farm pumpkins,
  a hay cart, bales and a scarecrow. The other levels still draw `assets/terrain.png`. The dark lawn of level 6 can use the
  same blades; desert, snow and floors need a material of their own in the same script.
- **Food:** one sprite per level instead of `cheese.png`, on the road's end and next to the life counter. The bait on the
  Handy cat's traps can stay cheese.
- **Texts:** English and pt_BR.
- **Readability:** cats and mice were drawn for green ground. The white Diva cat on snow and the two night levels are the
  ones to test first.
- Biomes are looks only to begin with. Rules such as slippery ice would mean balancing the levels again.
