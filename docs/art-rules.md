# Generation rules

The rules every generated asset is checked against, drawn from the team's reviews of what the tools produced. **Status: proposed** (they are Ben's reviews of 2026-11-13 and 2026-11-27 on issue #104; the team changes them at a meeting). Read with `docs/art.md`, which says what each kind of asset needs and which tool makes it.

How to use them: write them into the prompt (as what to draw, not as a list of "no": a model told "no flag" often draws one), then check every result against them before it is shown or kept. A result that breaks a rule is named as such on the review page, or dropped and regenerated. New feedback becomes a rule here, with its date and the asset it came from.

## Characters

1. **A warrior first.** A woman fighter reads as a grown woman and a soldier: not boyish (v3 black-haired character), not cute (Pro Flash platinum character, "too cute, not warrior enough").
2. **Never someone else's character.** A design that reads as an existing character from a game, anime or film is dropped however good it is (the v3 platinum character: "pretty much exactly Artoria Pendragon ... too plagiarized"). Check every design for this before showing it, and steer away from the combinations that make it: for a knight, a blonde bun with a blue dress under plate; for Jeanne, a long blonde braid with a banner.
3. **One or two emblems.** The fleur-de-lys appears once or twice on the whole figure (breastplate, shield), never as a pattern.
4. **No long hanging cloth.** A long tabard or a cloth strip between the legs "looks weird"; none, or a short surcoat belted at the waist. No hair ribbon.
5. **Only gear that makes sense.** No scabbard without a sword, no second weapon on the back, nothing she would not carry into this fight.
6. **The in-game view comes from a still, not from a rotation.** Characters built in eight directions come out uneven between angles, and their three-quarter faces look odd. The side stance is generated as its own image.
7. **The team's own rendering.** A subtle anime look with realistic proportions; the realistic knight as a style image ranked last.

## Weapons (generated ones)

8. **A spear is a spear.** A blade at one end of a plain shaft. Not a sword blade on a long handle, and nothing at the other end but a butt cap.
9. **Nothing that hangs or flaps.** No flag, pennon, tassel or ribbon on a weapon: it hides the weapon, and the animation models leave it frozen or mangle it.
10. **Worth looking at.** A plain steel point is bland. The blade's shape or metal carries the character (the fleur-de-lys blade, the radiant blade and the arming sword "look good").
11. **Held the way it is used.** One hand behind the balance point, the point toward the enemy, never reversed. This holds through every frame of an animation. One exception, Ben's pick on 2027-01-01: the blast's cast, where she turns the spear point-down and pushes it into the ground.

## Animations

12. **The motion is the move.** Smooth is not enough: a thrust travels straight and far in front of her (both thrusts were "too short"), a slash lands at the height the move hits (a slash that sweeps the ground reads as a low attack).
13. **Room to attack.** The 256 canvas is the ceiling for anything animated, and a levelled spear already spans it. An attack that must reach starts from a frame with empty canvas in front of the weapon (see `tools/art/skin.py`, `room`).
14. **Everything on the figure moves or is not there.** A part that should swing and does not (the frozen flag) is a defect; rule 9 removes most of them.
15. **Check the small things frame by frame:** eyes, hands and thin straight parts (a shaft) flicker and bend. A frame with such a defect is fixed or the animation is rerolled.
16. **Feet on the ground.** Ground animations keep the planted foot on the same pixels (`docs/skins.md`); measured, not judged by eye.

17. **Describe the body, never the force.** A prompt word for speed, impact, pain or magic ("fast", "snaps", "struck", "a heavy blow", "in pain", "casts a spell", "glowing") comes back drawn: a smeared frame, a red streak, blood, a crescent, sparkles. Say what the body and the weapon do, and ask for crisp frames (found building Jeanne's sheets, 2026-11-27 and 2026-12-19). A take picked for its pose that came back with a crescent is retouched, and its trail is built from the blade's marked path instead (`retouch` and `trail` in `tools/art/skin.py`; Jeanne's three cuts, 2026-12-31, proposed): a drawn one stops at the canvas edge and starts where the model likes, not where the blade was.
18. **Measure before showing.** `tools/art/skin.py check` reports colours the still lacks, oversized frames and feet off the line; a version is shown with the faults that remain named beside it.

## What the reviews said works

- Stills from the Pro image model for the side stance; edits of an approved still for weapon swaps and variants (the figure stays identical).
- Animations from a lone still with PixMiniMax: idle, walk and attacks, the feet steady. The walks "look good" from a still and from a character.
- The effects artist for spells and hits (issue #63).
