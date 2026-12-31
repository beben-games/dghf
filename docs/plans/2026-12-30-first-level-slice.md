# Plan: the first level slice

**Date:** 2026-12-30. **Written by:** Ben's Claude, from a review of the roadmap with Ben the same day (issue #149). **Status: proposed.** Ben set the goal and made the three choices quoted below; everything else is Claude's call, marked as such. Ben read it and approved it as written on 2026-12-30 ("Approve the plan"); T and E have not seen it. The team can change it at the weekly meeting. Each step is an issue; a fresh session picks the first open one in order.

## The goal

Ben, 2026-12-30: "I'd like to deliver a first vertical slice with a playable single level (no story, just fighting and advancing) with AI generated visuals for all spells attacks, weapons, and enemies."

His three choices in the review:

- **"Crowd only."** The level does not end on a boss. The Captain has no art, and a boss sheet is the largest single art job left.
- **"T and E first."** The slice is delivered as a build for T and E to play, not as a public release. The finish line is a zip that runs on Windows.
- **"Build first, then steps."** A Windows build of today's `main` comes first, since it is the one part never tried. Then one step at a time, each on its own issue and pull request, played by Ben before the next.

Why this and why now: the level already plays. "The camp" (`data/levels/melee.tres`) is two arenas and four waves, 43 small fry on a stage three screens wide, with its road and backdrop as art and a results screen. What stands between today's `main` and the goal is art and wiring, not a new system. And nobody but Ben has played anything since the first proof of concept: a build with real art is what the first meeting can be held around.

## What is in

From Ben's words:

- **The level:** the camp from the first wave to the results screen. No story, no boss. (Changed by Ben the same day: a short intro dialogue and a victory line, issue #176, and a character select before the level, issue #175. Still no boss.)
- **Jeanne:** every attack and all seven spells drawn from generated art, with the spear she carries now. ("Weapons" is read as the weapon in her hands, not a choice of weapons. Claude's reading.)
- **Enemies:** all four kinds as footsoldiers, the thrower's rock included.

Claude's calls on what Ben did not name, shown to him on 2026-12-30 and not objected to:

- **The running attacks get their own animations.** They replay the standing light and heavy today.
- **A spell gets its own casting pose** where the fireball's does not fit: a blast around her and a fireball thrown forward should not look the same.
- **Enemies die with the effects Ben picked:** the blood death, and the burning deaths already in the axe man's sheet when fire kills.
- **Barrels and potions get art.** They sit in the middle of the fight.
- **The bars stay drawn by code**, tidied, not generated.
- **Solo first.** Co-op keeps working, with every player as Jeanne.

## What is out

The Captain and any boss. The other two characters. Story. A second level. A choice of weapons, and the fire and light versions of the spear. A left-facing set: Jeanne stays mirrored when she turns. A generated interface. The real sounds and music, which are E's list (#87): the placeholder sound stays. A public release.

## Where it stands on 2026-12-30

| Part | In `main` | Missing |
|---|---|---|
| The level | Two arenas, four waves, the camp's road, tents and far valley, the results screen | Nothing required. Its length and pacing are unplayed since the art went in |
| Jeanne's attacks | Light, light 2, light 3, heavy, both air attacks, the thrust's steel streak (18 animations in `assets/sprites/jeanne/auburn_lys/`) | Nothing since 2026-12-30: the running light and heavy have their own (step 5) |
| Spells | All seven work as move data and, since 2026-12-30 (step 2), are drawn from the effects Ben picked: the sun, the sword of flame, the super's swords, the light darts | Nothing since 2026-12-30: the blast, the missiles and the super have poses of their own (step 5), and the two fireballs share theirs |
| Hits and deaths | Hit sparks in code; the thrust's streak; since 2026-12-30 (step 2) the blood, block, fire and light impacts, the blood death and the taunt's aura | Since step 6 the burning deaths play when fire kills, for all four footsoldiers |
| Enemies | The plain one (`footsoldier/hood`), the shielded one (`footsoldier/axe`) and, since 2026-12-30, the fast one (`footsoldier/knife`) and the thrower (`footsoldier/stone`) with his rock | Nothing since step 6: a man whose shield breaks is drawn without it, and fights without it (#167) |
| Props | Barrels in three states, potions | Since step 6 the barrel is drawn from art (Ben's pick, A1); the pickup is a bowl of gruel (Ben, 2026-12-30: food in place of potions) |
| A build | `scripts/build.sh`, export presets that leave the working folders out (#134) | Run on Ben's Windows PC on 2026-12-30 (#151). A pad and the frame rate there are not tried (#152) |

## The steps, in order

Sizes are in sessions, as in the earlier plans: a day with Ben at the keyboard playing and picking. Ben's way of working holds: a step is built on a branch with a proposed spec and tests, Ben plays it there and says what is off, the fix lands on the same pull request, then he asks for the merge. Art follows `docs/art-rules.md`, and is checked in a fight before it is called done.

| # | Step | Issue | Size | Needs |
|---|---|---|---|---|
| 0 | **Ben plays `main`.** The nine changes of 2026-12-20, the two strings, the footsoldiers and the camp are unplayed. His notes decide what gets tuned, and go on each issue. | the list in `docs/STATUS.md` | Ben's | nothing |
| 1 | **A Windows build of today's `main`**, run on Ben's Windows PC, with the default skin showing and a pad working. What breaks is fixed here. `scripts/build.sh` replaces `builds/windows-x64`, `builds/linux-x64` and the zips of the same version, so it runs on Ben's say only. **Done on 2026-12-30:** the melee played to its results screen from the zip, all drawn right; a pad and the frame rate were not tried and go to #152. Two bugs found on the way are fixed (#153, #155). | #151 | 0.5 | Ben's Windows PC |
| 2 | **The effects wired in.** The sun on both blasts, the sword of flame as the fireball, the super's swords, the light darts as the missiles, the four impacts where a hit lands, the taunt's aura, the blood death. No generation. **Built on 2026-12-30** (`docs/design/2026-12-30-effects-wired.md`): nine in pull request #157, and the aura in a second one, from the layers of PixelLab's pack that hold it without the knight. | #63 | 1 | nothing |
| 3 | **The fast one:** his look from a short brainstorm with Ben, stills, a sheet, drawn on the `fast` kind. **Built on 2026-12-30:** a light knife man (`docs/design/2026-12-20-footsoldier-warrior.md`, section "The fast one"). | #4 | 1 | Ben's picks |
| 4 | **The thrower and his rock**, drawn on the `thrower` kind, and his numbers while he is being played: he backs off less, within Jeanne's reach. **Drawn on 2026-12-30:** a stone thrower by hand and a grey rock (`docs/design/2026-12-20-footsoldier-warrior.md`, last section). His numbers are still to tune with Ben at the keyboard. | #4, #97 | 1 | Ben's picks |
| 5 | **Jeanne's missing animations:** the running light and heavy, and casting poses for the blast, the missiles and the super where the fireball's does not fit. **Built on 2026-12-30:** Ben's picks of four poses, seven animations (`docs/design/2026-11-09-jeanne-paladin-and-generated-skins.md`, section "The running attacks and three casting poses"). | #104 | 0.5 to 1 | step 2, to see which poses do not fit |
| 6 | **Deaths and props:** the burning deaths played when fire kills (**built 2026-12-30**), a broken shield that looks broken, barrels and potions as art (**the barrel, a bowl of gruel and the axe man without his shield built 2026-12-30**). | #63, #64 | 0.5 to 1 | step 2 |
| 7 | **The level pass:** wave sizes, length and how it ends, from Ben's play with everything drawn; the bars tidied (**the bars built 2026-12-30**; the waves and the ending wait for Ben's play). | #62 | 0.5 to 1 | steps 2 to 6 |
| 8 | **The slice's build for T and E:** the Windows zip, a short list of what to try, sent with the tour. | #152 | 0.5 | step 7 |

About six to eight sessions. Steps 3 and 4 need nothing from step 2 and can go first when Ben wants an art day.

**Timeline, Claude's estimate:** at two sessions a week, late January 2027. The pace is set by how fast Ben can play and pick, not by generation or code.

**Art budget:** PixelLab's period runs to 2027-01-27 with 10,721 generations, none spent on 2026-12-30. Claude's estimate for the slice is 1,500 to 2,500 (an enemy took 150 to 300 with its stills; an animation is 2 for 12 frames; the camp took 795). The budget is not the limit, and what the slice leaves unspent expires.

## Risks

- **The Windows build.** Tried on 2026-12-30 (#151): it runs and shows the default skin. A pad and the frame rate on Windows are still unmeasured (#152).
- **Sheet size.** The axe man's sheet is 2,304 by 3,584 pixels and grows with every animation. Older graphics hardware is safe up to 4,096 a side, and the bake reports it since step 5. Jeanne's sheet was already 4,608 tall; it is 3,952 by 4,096 with step 5's animations in, since a frame is stored once and the sheet is 13 cells wide, with ten cells left.
- **Draw calls with four sheets.** A lane's bodies are not grouped by sheet: with two sheets and two kinds of figure, 500 bodies took 679 draw calls. Measured on 2026-12-30 with all four kinds on sheets (`crowd_draw_bench.gd --mixed`, Apple M4): 53 draw calls and 3.4 ms a frame at 48 bodies, 219 and 4.2 ms at 200, 531 and 11.8 ms at 500. Fewer than before, since no kind is a plain figure any more.
- **T's and E's machines** are unmeasured (#3). The slice's build is the first chance to measure them.
- **GitHub's test runs** stayed queued for about five hours on 2026-12-30 (#147, an outage on GitHub's side, closed): they pass again. `scripts/test.sh` on our own machines stays the check that is always there.

## What goes to the meeting, not into the plan

- **The order of the milestones.** The game bible proposes three characters and co-op (Milestone 3) before one complete level with art (Milestone 4). This slice puts a level with art first. Both are proposed; the team says which.
- **The licence and how the use of AI tools is disclosed**, before anything is released publicly. Not needed for a build sent to T and E.
- Everything already on the agenda in `docs/STATUS.md`: the fourth button (#96), a limit on ground combos (#112), the combat feel (#80), who the three characters are (#33, #98).
