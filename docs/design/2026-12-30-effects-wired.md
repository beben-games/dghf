# Jeanne's effects wired into the game

**Date:** 2026-12-30. **Issue:** #63. **Written by:** Ben's Claude. **Status: proposed.** Step 2 of the first level slice (`docs/plans/2026-12-30-first-level-slice.md`). What plays where is Ben's, from the brainstorm of 2026-10-25 (`2026-10-25-jeanne-effects.md`); how it is built and the calls below are Claude's, shown to Ben on 2026-12-30 and approved as a design ("Approve the design"). The team judges the look.

## Intent

The ten effects Ben picked sit in `assets/vfx/` and only the thrust's streak plays. Spells are circles and arcs drawn by `systems/combat/projectiles.gd`, and a hit is a star drawn by `systems/combat/hit_sparks.gd`. The slice wants nothing in a fight drawn as a shape, so the effects are wired in, with no generation.

## What plays where (Ben, 2026-10-25)

| Effect | File | Plays on |
|---|---|---|
| The sun | `jeanne_sun` | Both blasts, at two sizes |
| The sword of flame | `jeanne_flame_sword` | The fireball, light and heavy |
| The super's swords | `jeanne_super_sword` | The super, one per lane |
| The light darts | `jeanne_light_dart` | The missiles |
| Fire impact | `jeanne_fire_hit` | Where a sword of flame or the sun hits |
| Light impact | `jeanne_light_hit` | Where a dart hits |
| Blood burst | `hit_blood` | A landed blow |
| Block clang | `hit_block` | A blocked hit |
| Blood death | `death_blood` | A death |
| Taunt aura | `jeanne_taunt_aura` | On Jeanne while her guard taunts |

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
- **The aura** is drawn by the fighter's own view at its feet, behind it, looping while `taunting()` is true. The stage gives it to the fighter it makes a tank.
- **Data:** Jeanne's seven spell moves name their sheets and impacts. Sizes are set by eye from captures of a fight.

## Claude's calls, for Ben to correct in play

- The blood burst plays on every landed blow, an enemy's on Jeanne and one body bowling into another included.
- The blood death plays at the killing blow. The body still flies, lands and fades as today.
- The heavy fireball is the same sword of flame, larger, as Ben mapped it. It is 2.5 times the light one's hit, so its pixels are coarser than everything around it. The alternative is the super's sword at a smaller size.

## Left to the builder

Names and signatures inside the two systems, the tests, and the art sizes, which are tuned on the stage and reported with captures.
