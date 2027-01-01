# Jeanne's effects wired into the game

**Date:** 2026-12-30. **Issue:** #63. **Written by:** Ben's Claude. **Status: proposed.** Step 2 of the first level slice (`docs/plans/2026-12-30-first-level-slice.md`). What plays where is Ben's, from the brainstorm of 2026-10-25 (`2026-10-25-jeanne-effects.md`); how it is built and the calls below are Claude's, shown to Ben on 2026-12-30 and approved as a design ("Approve the design"). The team judges the look.

## Intent

The ten effects Ben picked sit in `assets/vfx/` and only the thrust's streak plays. Spells are circles and arcs drawn by `systems/combat/projectiles.gd`, and a hit is a star drawn by `systems/combat/hit_sparks.gd`. The slice wants nothing in a fight drawn as a shape, so the effects are wired in, with no generation.

## What plays where (Ben, 2026-10-25)

| Effect | File | Plays on |
|---|---|---|
| The sun | `jeanne_sun` | Both blasts, at two sizes, until 2027-01-01; no move since (last section) |
| The blast's fire | `jeanne_blast` | Both blasts, at two sizes, laid on the ground (since 2027-01-01, last section) |
| The sword of flame | `jeanne_flame_sword` | The fireball, light and heavy |
| The super's swords | `jeanne_super_sword` | The super, one per lane |
| The light darts | `jeanne_light_dart` | The missiles |
| Fire impact | `jeanne_fire_hit` | Where a sword of flame or a blast hits |
| Light impact | `jeanne_light_hit` | Where a dart hits |
| Blood burst | `hit_blood` | A landed blow |
| Block clang | `hit_block` | A blocked hit |
| Blood death | `death_blood` | A death |
| Taunt aura | `jeanne_taunt_aura_behind`, `jeanne_taunt_aura_front` | On Jeanne while her guard taunts |

## Goals, and what it must not do

- Every spell, impact and the aura is drawn from its sheet in the camp level.
- Only drawing changes. The fight's rules, its replays and its state hashes are untouched: an effect is never read by the fight.
- The crowd stays cheap: no node per effect, one drawing site per system (`docs/architecture.md`, section 7).
- A move that names no art looks as it does today. The thrower's rock and the Captain's shot are fireballs to the code and must not become swords of flame.

Not in this step: the burning deaths (step 6 of the slice), the taunt's streaks from the crowd, the old-school blink of a death, any new generation.

## Approaches

1. **Each move names its art, as data (picked).** A move's file names its projectile's sheet and how large it is drawn; a hit names its impact. Works for every skin and for the plain figure, and an enemy's move names its own art the same way when it has some.
2. **The skin carries the spells' art**, as it carries the thrust's streak. Consistent with "a skin changes only what is drawn", and it would let a fire or a light spear change the spells. But the plain figure and every other skin lose their spells' art, and enemies' projectiles need a second path.
3. **The projectile's kind picks the art** in code. The least data, and wrong: the rock and the Captain's shot are the fireball's kind.

Ben approved the first with the design.

## The design

- **`Vfx.sheet(name)`** reads `assets/vfx/<name>.png` with PixelLab's own `<name>.json` (frame rectangles, durations in milliseconds, the anchor), once, and keeps it. An unknown name gives nothing, silently. `EffectSheet` learns grids (`columns`, `region(frame)`); a skin's one-row sheet reads as before.
- **`Move.projectile_art`** and **`Move.projectile_art_scale`**: the sheet a projectile is drawn from and the factor it is drawn at (times the lane's depth). The size is its own number, not derived from the hit's radius, so each sheet can sit at or near its own pixel size.
  - A fireball's and a missile's sheet loops. A fireball's is mirrored when it flies left; a missile's is turned along its flight.
  - A burst's sheet plays once, its frames spread over the burst's life, at full size from the first tick.
  - A fireball that hits every lane (the super) draws its sheet once per lane.
- **`HitBox.impact_art`**: the sheet played where this hit lands. Unnamed, a landed blow on a body that fights plays the blood burst, a blocked one the block clang, and the blow that kills the blood death in place of the burst. A hit on something that does not fight (a barrel) keeps the code's spark. The impacts play through `Effects`, the pool that plays the thrust's streak.
- **The aura** is drawn by the fighter's own view at its feet, behind it, looping while `taunting()` is true. The stage gives it to the fighter it makes a tank. (Built in a second pull request: see "The aura, wired after all".)
- **Data:** Jeanne's seven spell moves name their sheets and impacts. Sizes are set by eye from captures of a fight.

## Claude's calls, for Ben to correct in play

- The blood burst plays on every landed blow, an enemy's on Jeanne and one body bowling into another included.
- The blood death plays at the killing blow. The body still flies, lands and fades as today.
- The heavy fireball is the same sword of flame, larger, as Ben mapped it. It is 2.5 times the light one's hit, so its pixels are coarser than everything around it. The alternative is the super's sword at a smaller size.

## Left to the builder

Names and signatures inside the two systems, the tests, and the art sizes, which are tuned on the stage and reported with captures.

## What the build changed (2026-12-30)

Built on `code/63-effects-wired`. Nine of the ten effects play. Where the build left the design above, it says so here.

- **The aura was not wired in the first pull request (#157).** The sheet then in `assets/vfx/` had the knight it was generated around drawn into every frame (the effect was made on 2026-10-25, when the player was the knight), so behind Jeanne it would have shown a grey knight with a sword. What this note first said next was wrong: that nothing could be cut out of it and a new aura had to be generated. See "The aura, wired after all" below.
- **A kill by a hit with its own impact shows both**, the fire or the light and the blood death. The design said the death takes the burst's place; that holds for a hit that names nothing. Until the burning deaths (step 6 of the slice), a kill by fire would otherwise show no death at all.
- **The super's three swords are each the size of their lane** (`Projectiles.lane_scales`), like the bodies there.
- **The sheets are read when the stage is built** (`Vfx.warm`), not at the first cast: the sun takes 25 ms to read, longer than a frame.
- **`Effects` holds 128 at once**, up from 64: a blast into a full crowd showed 73.

**Sizes**, set from captures in the sandbox (the factor on the sheet's own pixels, before the lane's depth): the sword of flame 1.0 and 1.5 for the heavy one, the super's swords 1.0, the darts 1.5 and 2.0, the sun 1.0 for the shove and 1.5 for the heavy blast, which puts its last ring on the blast's reach. Jeanne's own sheet is drawn at 1.0, so anything above that has coarser pixels than she does.

**Cost**, with `scenes/stress_test/stage_draw_bench.gd` changed to cast a spell every half second into 48 bodies (Apple M4): 3.1 ms a frame with the art and 3.3 ms with the plain shapes, 188 draw calls against 230. The art costs nothing over what it replaces.

**Faults for Ben to judge in play:**

- The sun grows over its own frames and reaches its full ring about two thirds through, while the blast hits at its full reach from its first ticks (the shove at once, the heavy blast after 10 of its 28). Bodies fly before the ring reaches them.
- The fire impact is 96 pixels on a body about 230 tall. It reads, and it is small.
- A blast or the super lands its impacts in a level row, since each is drawn where the spell's box and the body overlap.
- ~~A kill by fire shows blood, until the burning deaths.~~ The burning deaths play since the section below.
- The rock and the Captain's shot are still plain shapes (steps 4 and later).

**From the review of the branch** (a second, independent pass on 2026-12-30). Fixed: in the boss fight, which has lanes of its own, the super's swords were drawn on the melee's lanes; the stage now tells the projectiles the lanes wherever they change. Tests added for a projectile keeping its art when another goes, and for a body bowled over that bleeds or dies. Left as they are, and small: `EffectSheet.from_vfx` trusts the shape of PixelLab's JSON (a file with a frame that has no rectangle is a script error, not a quiet nothing); the stage read only the players' sheets up front; since the rock got a sprite (2026-12-30, #4) it reads the small fry's moves too, and the Captain's shot joins the day it names art.

## The aura, wired after all (2026-12-30, second pull request)

Ben asked for a new aura to be generated. Looking at how the first was made showed that none was needed: an effect PixelLab builds around a figure comes with a game pack, and the pack has the effect alone. For aura C, the one Ben picked ("unhinged, but lowkey good"), the pack holds `whole-with-sprite` (what had been committed), `whole`, and the same effect cut in two layers, `behind` and `front`, with the note "draw behind, then your own character, then front". No generation was spent.

- **Assets:** `jeanne_taunt_aura_behind` (the flames, the rings and the ground disc) and `jeanne_taunt_aura_front` (the sparks) replace `jeanne_taunt_aura`, each with data in the shape `Vfx` reads, made from the pack's manifest. A test counts steel-grey pixels in both and wants none, so a sheet with a figure in it can't come back unnoticed.
- **Where it sits:** the anchor is placed by hand on the centre of the aura's ground disc (x 165 of the layer's 334), not on the pack's own anchor (x 200), which was a point of the knight's canvas to the right of his body. That is Ben's note of 2026-10-25 that the aura sat off the player's centre. Jeanne's feet are on the disc's centre.
- **Drawing:** the fighter's own view draws the behind layer after its shadow and before the fighter, and the front layer after, while `taunting()` is true: no extra node. The aura runs from its first frame each time the guard is raised, a frame every 5 ticks, twelve frames a second round. It is mirrored with a fighter facing left. The stage gives both sheets to the view of every player whose guard taunts, and reads them when it is built.
- **Faults for Ben to judge:** it is still a perfect circle (his other note of 2026-10-25, which only a change on PixelLab or a new generation answers); the aura's ground disc covers Jeanne's own shadow; the front layer's sparks are few and small; a second player's colour tint and the white flash of a hit colour the aura with the fighter, since it is drawn by the same view.

## The burning deaths in play (2026-12-30, proposed)

Step 6 of the first level slice, issue #63. Ben on 2026-12-30: each of the three other footsoldiers gets his own burning death in the look he picked for the axe man (thrown back, a bright outline of fire, a charred black shape, a heap of ash).

**The art.** Two takes each of the axe man's flying-off burning death, with his words, from the hooded man's, the knife man's and the stone thrower's own stills (`_burn_fly_a` and `_burn_fly_b` in their recipes, 24 generations with `/animate-pixminimax`, 16 frames each). In each sheet `burn_launched` is the flight and `burn_down` the landing and the ash, as in the axe man's. The takes used: the hooded man's second, the knife man's second, the stone thrower's first. The others showed the body back in its unburnt colours for a frame before the ash. The first frame or two of each flight, where he still stands upright in the fire, are left out: in the game he is already in the air.

**The rule, in code:**

- A hit has `burns`. Jeanne's five spells of fire have it: both fireballs, the super, both blasts. The darts of light do not.
- A hit that burns sets on fire the body it kills, and also a body it reaches already dying. Without the second half most of a crowd would die in blood: the first man the fire kills is thrown into the next and kills him before the fire gets there. Seen in the first capture and changed.
- Only a body whose art has both halves burns (`Body.can_burn()`; a crowd body asks its kind's skin). A fighter, the Captain or a kind without the frames dies in blood as before, with the fire's impact.
- A burning body is drawn from `burn_launched` in the air and `burn_down` on the ground and dead. The fire runs on its own count of ticks (`Body.burn_ticks`), so a hit on the burning body in the air does not light it again. The blow that sets a body on fire shows the fire's impact and no blood death.
- Only drawing reads any of it: the fight is the same.

**Every death flies**, since the killing blow launches a body whatever it was doing (issue #113). So the axe man's standing burning death, `burn_stand`, is in his sheet and still not asked for.

**Measured:** the crowd's drawing bench is unchanged with the larger sheets (the four kinds mixed, Apple M4: 53 draw calls and 1.78 ms a frame at 48 bodies, 219 and 4.14 ms at 200, 531 and 11.85 ms at 500). `skin.py check` measures nothing on the three sheets outside the burning frames, where it reports the fire's colours.

**Faults for Ben to judge in play:**

- The flight lasts about 25 ticks and the burning flight's frames 28 to 32, so a body lands as the charred shape before the last frame or two of its flight have shown.
- The heaps of ash differ by kind, a pile of grey stones for the hooded man and a brown mound for the knife man among them. The stone thrower's body turns grey and cracked for a frame before it falls apart; the others go straight from black to ash.
- A man killed by a body thrown into him bleeds from that blow, then burns when the fire reaches him. One the fire never reaches dies in blood beside the burning ones.
- The ash fades with the body after about 80 ticks on the ground. Nothing is left on the floor.

**Not decided:** whether a burning body thrown into another sets it on fire too.

## The taunt's aura, in front of her only (2026-12-31, proposed)

A first-time player, 2026-12-31 (#63): "Taunt animation shouldn't be 360 because it gives a false sense that blocking is 360." Her guard stops nothing from behind. Ben picked "draw only the front half of the aura, or generate a one-sided one" from a list before the weekend's playtest; this is the first, which needs no new art.

`FighterView` draws each of the aura's two layers from 30 pixels behind her feet forward (`AURA_BEHIND_FEET`), on whichever side she faces, and leaves the rest of the frame out. The 30 pixels put the cut behind her body and her rear leg. `aura_all_round` on a view draws the whole frame as before, for a character whose guard would cover every side.

**Faults for Ben to judge in play:** the cut is a straight vertical edge, and it shows on the flames between her legs and at the ground disc; the ring's arc stops dead above her head. A one-sided aura generated for the purpose would have neither, and is the other half of what he picked: not made yet.

**Tested:** `tests/vfx_test.gd` (the rectangle and the part of the frame drawn, both ways she faces, and the whole frame when told to).

## The taunt's pull, in place of the aura (2026-12-31, evening, proposed)

Ben played the front half of the aura: "Aura is ugly, we should generate a new "pulling" directional effect and use that (maybe even with an effect on mobs caught by it)". Of seven pulls generated that evening (`art/work/taunt_pull_2026-12-31/review.html`, local), his words: "P1 and P6 look best".

- **P1 is the one in the game:** `jeanne_taunt_pull`, five ribbons of golden light running into her shield. **P6**, `jeanne_taunt_glare`, a fan of rays into a flare, was in the assets too and showed with `--taunt=glare`, so that he could compare the two in a fight and keep one; he kept P1, and the glare and its switch are gone ("The taunt marks whom it catches", below). The aura's two sheets are deleted, with the code that cut them in half.
- **Where it sits:** the sheet's anchor goes on her shield, `PocStage.TAUNT_AT`, 110 pixels in front of her feet and 146 over them in the guard Ben kept that day. The sheet reaches forward from there, so nothing of it is behind her, and it is mirrored about her feet when she faces left. The point belongs in the skin's data once a second character guards.
- **Drawn over the crowd.** A taunt draws the crowd onto her, so drawn with her the pull was hidden by the men it had drawn in (seen in a capture). It is on a layer of its own (`FighterView.TauntLayer`), over every lane's bodies and the effects.
- **One frame every 5 ticks, twelve frames**, from the first each time the guard is raised, as the aura was.

Faults for Ben to judge: P1's ribbons all stop on one vertical line 390 pixels out, and hardly move; P6's flare was cut in half by its canvas, a white wedge on the shield, and its rays were dim. Both reached 390 pixels where the taunt's range is 900. **Not built that evening:** the mark on an enemy caught by the taunt, of which seven were generated (M1 to M7 on the same page); Ben picked one that night: see "The taunt marks whom it catches", the last section.

## What hits is seen (2026-12-31, night, proposed)

Ben, three times that day, last: "the sword should always render if it's hitting enemies". He was right, and his Claude's first two answers (a cast cut short, bodies he had thrown) were only part of it. His run of 19:04, played back: **15 of his 19 projectile hits came from a projectile that was never drawn**, all 13 missiles and 2 of the 6 light fire swords. Sent into a body at arm's length, which is where the crowd stands, a projectile hits on the tick it appears and is removed by the fight before the screen is drawn once.

So a projectile that hits and is spent less than 10 ticks after it appeared (`Projectiles.SHOWN_AT_LEAST`) is drawn on until the tenth, nine frames on screen for one that hit at once: from its own sheet, flying on through what it hit at its own speed, whole for five ticks and fading over the rest (`Projectiles.spend`, called by the fight in place of `remove`).

- **Drawing only.** What is shown hits nothing, is not among the projectiles the fight or a replay's check counts, and the kept replays did not change. His run plays back tick for tick.
- **Every kind, every side:** her swords and darts, the thrower's rock, a shot with no sheet (as its plain shape). A burst is never spent; a sword that goes through what it hits (the heavy one, the super) flies on as itself.
- A missile shown this way keeps the heading it had: one homing on a body behind her is seen leaving that way.

Not changed: where a spell appears (150 pixels in front of her for the light sword, the only sword that is ever spent; the heavy one at 170 and the super's at 190 go through what they hit), so a body nearer than that is still hit by a sword that appears behind it. For Ben to judge in play whether ten ticks is enough to read.

Tested in `tests/vfx_test.gd`: spent at once, after a few ticks, after ten; flying left; a missile; no sheet; one that goes through; and that what is shown is not among the projectiles a replay's check counts.

Known and left: a restart mid-fight does not clear what is flying or shown (it never cleared what was flying), and a shot that covers every lane would be shown once, not once a lane; nothing is spent that way today.

## The taunt marks whom it catches (2026-12-31, night, proposed)

Ben, once the pull and the glare were both on `main`: "Let's do P1 with the lys flowers on the enemies". P1 stays as the taunt's effect. P6, the glare, is deleted with the `--taunt=` switch that showed it. The mark is M3 of that evening's seven, a small golden fleur-de-lys with a dark orange outline: `assets/vfx/jeanne_taunt_mark.png`, 8 frames of 29 by 24 in rows of 3, 100 ms each. Nothing was generated for this: the sheet is the pack's "whole" clip as PixelLab made it on 2026-12-31 (6 generations, in `art/ledger.jsonl` as `m_sigil`), and its prompt is in the `.json` beside it.

- **Who wears it:** a body whose target holds a guard that taunts (`CrowdDirector.answers_taunt`). That is exactly what the fight asks before it sends a body into her lane and piles it on her side, so the marked men are the men the taunt is moving. The taunt's range (900 pixels) plays no part here, as it plays none in the fight once a body has its target: it only chooses between players. So with one player every man in the fight wears the mark, however far, and all of them from the tick the guard goes up, since she is already their target. With two or three players, a body within range of the taunter takes her as its target when it next thinks, every 6 ticks, and is marked then. They all lose it on the tick the guard is let go; the pile stays for the taunt's linger after that, unmarked. Nothing is stored on a body, the fight does not ask, and a replay's check does not see it.
- **Only on a man on his feet.** Launched, on the ground, getting up or dead, he wears none: it would float over nothing.
- **Where:** on the middle of the man, its foot 10 pixels over a head taken as 226 pixels over the feet, times the kind's size and the lane's (206 for the plain figure). The five sheets' idle frames measure 220 to 230 and their walks bob up to 235, so in the sheets' own pixels the real gap runs from 1 (the axe man at the top of a step) to about 15 (the knife man standing); at 6 the lys' foot sat on the helmets of walking men. A swing can reach higher (237). Over the red mark of a telegraphed move it sits 10 pixels above that mark, not on it.
- **Its own size in every lane, on whole pixels.** The mark is 29 pixels wide. Drawn at a lane's 0.8 or 1.2 its petals came apart and rows of its outline dropped out (seen in a capture by the reviewer), so only its height over the feet follows the lane. A man in the back lane, drawn at 0.8, wears the same mark as one in the front.
- **Mirrored towards her.** The sheet's one sparkle drifts off to the left; when the player he answers is on his right the mark is drawn mirrored, so the sparkle drifts to her on either side.
- **One clock.** Every mark shows the same frame, one every 6 ticks of the director's own count.
- **Drawn by the crowd's renderers** (`CrowdRenderer`), after a lane's bodies and their red marks, all from the one sheet: at most one more draw call a lane, no node and no pooled effect per body. On a frame nobody taunts the renderers do not look (`CrowdDirector.taunted`). The director holds the sheet (`taunt_mark`); the stage gives it `PocStage.TAUNT_MARK`. The pass that flashes a hit man white draws no mark; it is drawn after the marks, so a man flashing in front of a pile is over them for those ticks.

**What it costs** (`scenes/stress_test/crowd_draw_bench.gd`, which takes `--taunt` and `--taunt=bare` since this change: a knight holding a taunting guard, with and without the mark, the four kinds mixed, on an Apple M4): 2 or 3 draw calls more, at most one a lane, whatever the crowd's size (measured before the mark kept its own size in every lane; the draw is the same but for the rectangle). At 24 and 100 bodies the frame's time with and without the mark falls inside the spread between runs (2.1 to 2.9 ms). At 200 bodies it is 5.4 ms against 4.8, about 0.6 ms more in each of three pairs of runs; at 500, 21.4 against 19.1, and that fight is over a tick's budget without the mark too, since every body piles on one spot. The level's biggest wave is 20 bodies, 24 on screen with the four who may still stand when it comes.

**Faults and limits, for Ben to judge:**
- Asked for a fleur-de-lys, the model drew three fat petals on a foot: close up it is nearer a clover. At the game's size it reads as a lys.
- **It does not pulse.** The prompt asked for a flower "pulsing gently brighter and dimmer"; the flower is the same in all eight frames. Frames 0, 1, 2 and 7 are identical, and 3 to 6 differ only by a sparkle of at most 3 by 3 pixels at its left edge. In play it is a still emblem with a glint.
- It is 29 pixels wide over men 230 tall, and it does not point anywhere. In a pile the marks of the men in front sit on the faces of the men behind.
- The knife man leans forward, standing and running: his head is about 30 pixels ahead of his feet, so his mark is over his feet, behind his head.
- With one player the whole fight is marked while she guards, since the whole fight answers: the mark then says "the taunt is on" more than "this man, not that one". It sorts men only in co-op.
- The plain figure (a kind with no sheet; none in the game today, shown by the bench's `--figures`) leans as it winds up a guard breaker, and the lys stays straight over its feet, beside its head. A kind with a sheet that lacks an animation would be drawn as the plain figure with the mark at a sheet's height.
- Rule 3 of `docs/art-rules.md` (one or two fleurs-de-lys on a figure, never a pattern) is about a character's own gear. A dozen of these over a crowd is a pattern of a sort; Ben saw them so on the review page and chose them.
- One mark for the whole crowd, named for Jeanne: a second character who taunts would show her lys until the mark is named by the taunter.

**Tested:** `tests/crowd_test.gd` (who answers, near and far, in her lane and another, and nobody before she guards; what each lane's renderer draws, and nothing on the flash pass; where, to the pixel: the gap, the smaller kind, the back lane, mirrored by her side, over the red mark, the plain figure and its red mark; its own size on whole pixels; not on a man launched, down, getting up or dead; gone with the guard, with no sheet, with a crowd that is not fighting; each of twelve deliberate breaks of the code fails it) and `tests/vfx_test.gd` (the sheet is read, the glare is gone, the stage gives the crowd its mark and reads it before the fight).

**Reviewed by a second session before it was pushed.** It found no crash, nothing that changes the fight, and the mirroring right. Its corrections are above: the mark asked for the taunt's range where the fight does not, so far men walked in unmarked; the 6-pixel gap put the lys on walking helmets; the lane's size broke the mark's shape; the draw and six of the test's claims were not really tested; and four statements of this note were false (the biggest wave, marks coming up over a few ticks, the pulse, three draw calls at every size).

## Added on 2027-01-01: an area spell is drawn with depth (#227)

**Status: proposed.** Ben picked the sheet from captures; he has not played this build. It came with the rule that a blast reaches its caster's lane and the lanes beside it (`docs/design/2026-10-18-way-out-of-the-pile.md`, last section): the upright sun, some 340 to 770 pixels across over lanes 50 pixels apart, was drawn over men the blast no longer hit.

- **The sheet lies on the ground** (`Move.projectile_art_flat`, a number). Over 0, a burst's sheet is drawn as wide as upright, around its caster, and as deep as the lanes it reaches: what lies on the ground runs from half a lane behind the first lane to half a lane in front of the last, three lanes deep from the middle lane and two from a side lane. The number is the share of the sheet's cell height that lies on the ground at its widest, since that is the part fitted to the lanes (0.74 for the round sun), and it is placed around the sheet's anchor, so a sheet with fire rising over its ground can be anchored low. 0 draws the sheet upright.
- **One blast is one sheet** (Ben, 2027-01-01: "the Jeanne blast shouldn't have projectiles conceptually. It's a single fireblast expanding outward"). A first build also played a small flame in six places along each lane; it was taken out on his word, with its code. Several sprites are for a spell that is several things, such as a storm of separate bolts; none exists yet.
- **The blasts' sheet is the wash** (`assets/vfx/jeanne_blast`, 16 frames of 512 by 192, anchored on its middle). `art/jobs/vfx_blast.json` holds everything generated for the blast with PixelLab's pro effects artist on 2027-01-01, 58 generations: two ground rings and two flames (rejected with the flames), then three single blasts (a wall of flame as a flat ellipse, a filled wash of fire, a low dome). Ben picked the wash from five takes captured in play, and asked that it not be trimmed: its later frames were cut by the canvas, so the same effect was asked, through its conversation, to stay inside it (`blast_wash_whole`, 4 generations). At its widest a frame's fire is 470 by 171 of the cell. The blasts' values: the share on the ground 0.885, drawn at 1.0 (light) and 1.45 (heavy), as wide as each hits. The round sun (`jeanne_sun`) is no longer named by a move; its sheet stays in `assets/vfx/`.
- **The fire is where the hit is** (`Move.projectile_art_full_frame`; Ben, 2027-01-01: "Speed up the fire"). A burst's sheet used to spread its frames evenly over the burst's life, so the fire took some 15 ticks to reach the width the blast hit at once (the light) or within 10 ticks (the heavy), and men at the rim flew before it reached them. A move can now name the frame on which its sheet is at its full size (10 of the wash's 16): the sheet is on it by the tick the hit is at full size, and no sooner than 4 ticks in (`Projectiles.SPREAD_LEAST`), so a blast that hits at once is still seen to spread; the remaining frames take the rest of its life. The heavy blast's fire is full on the tick its hit is (the tenth); the light blast's hit is full at once and its fire 4 ticks later. A burst that names no such frame is spread evenly, as before.
- **Drawn under the fighters** (Ben, 2027-01-01, on the fire hiding her kneeling cast: "Fire under fighters"). A burst laid on the ground is drawn on a layer of the projectiles' own (`Projectiles.ground`) at height 0, and the stage makes the projectiles its first child. So the fire comes after the stage's own drawing (its plain ground and lane lines where there is no art; the camp's art is lower still) and before every body and its shadow, a player in the back lane included. A first build put the layer at -1, which a stage painting its own ground covered: found by the second reader, seen fixed in a window. Everything else a move sends out stays on the layer over the bodies. A burst without the stage's lanes (a test's) is upright and over them, as before.
- **The fight does not change**: nothing here is read by a hit. A burst without lanes from the stage (a test's) is drawn upright.
- **What it costs.** One more canvas item for the whole fight, redrawn when the projectiles are; the sheet is still drawn once.
- **Tested** in `tests/vfx_test.gd`: the depth of what lies on the ground from each lane and for a burst that hits every lane; its width at the move's size and the lane's; its depth with lanes 50 and 70 apart; that a sheet anchored off its middle is placed by its anchor; that it keeps to its projectile when the pool is reshuffled; that a fireball does not lie down; that each blast is one sheet, laid flat, drawn as wide as it hits; that each blast's fire is on its widest frame by the tick its hit is at full size or 4 ticks in, passes through frames between, and plays forward to its last frame; that this timing stays with its projectile when the pool is reshuffled; and that no frame of the blast's sheet comes within 4 pixels of its cell's edge. That only a flat burst in the stage's lanes says it lies on the ground, and that in the stage the ground's layer is at height 0 with the projectiles first among the stage's children, before a player moved to the back lane, the props and the crowd. Which layer a burst is then drawn on is not tested: the drawing calls run only in a window. **Seen in a real window**: both blasts from the back, middle and front lane, with men standing untouched in the lane it does not reach; the heavy blast under her from each lane, on the camp's art and on a stage with its own plain ground. Both blasts tick by tick with the fire timed to the hit.
