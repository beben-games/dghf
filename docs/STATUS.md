# Status

**Updated 2026-12-20, late night.** Where the project stands, for a person or a Claude starting a new session. Read it after `CLAUDE.md`. To show someone what there is to play, go to "Showing someone around". Update it at the end of a working session: it is a snapshot, and the issues, the game bible and the design specs stay the sources of truth.

## In one paragraph

Both vertical slices of `docs/plans/2026-10-17-vertical-slices.md` exist. **The melee** is a level: the knight (the player's character, a tank) fights two arenas of mixed small fry along a stage three screens wide, with a camera that follows, mana that hits pay and heavy spells cost, a guard bar that breaks, a guard that taunts the crowd into the knight's lane, a crowd that can't walk through a player and flanks through the lanes, four kinds of small fry including a shield bearer with a telegraphed guard-breaking bash and a thrower, barrels that drop potions, placeholder sound, and a results screen. **The boss fight** is a 1v1 against the Captain, a placeholder boss with strings, telegraphed heavies, an unblockable grab and a second phase, under a fighting-game camera. **Local co-op** for three pads runs in the melee. **The combat feel** changed on 2026-10-17 after Ben played: a landed hit frees you into anything, a dash with a running attack, lights that step. All of it is built on the plain figure and the private placeholder skin; visuals wait until the feel is right (Ben, 2026-10-13). Every design choice since Milestone 1 is **proposed** and waits for the weekly meeting; nobody but Ben has played any of it. Ben played both slices for the review of 2026-10-18 (#92): the shapes are right, the core loop of crowd into spells did not pay off yet, and the work since is the core-loop feel pass of `docs/plans/2026-10-18-core-loop-feel-pass.md`. Its first two steps are merged (the same day): the light blast is the free, instant get-off-me move (#94), and the heavy spells launch and clear a pile, the super sweeps every lane, a three-hit combo pays one heavy spell, and a launched small fry bowls over the ones it flies into (#95). Ben: "pretty nice", and the blasts "feel right". **On 2026-12-20** the first generated art went into `main` and so did nine code changes from a review of the game, spells on a Special button among them; Ben has not played those nine yet. The two sections below say where each stands.

## Since 2026-11-09: a combat slice with generated art (#104)

Ben's direction changed on 2026-11-09: dghf is his main project, and the goal is a working vertical slice of combat with art built from the game's data by the pipeline (`docs/design/2026-11-09-jeanne-paladin-and-generated-skins.md`, proposed). The knight is **Jeanne d'Arc, the paladin** (a witch version comes later): bare head, stylised French plate, a fleur-de-lys, a one-handed spear and shield, in a subtle anime look. All of it is in `main` since 2026-12-20 (pull requests #125, which carried #103, then #117 and #124); #104, #4 and #63 stay open for what is left. Where it stands:

- **The rules** every generation is checked against are in `docs/art-rules.md`, from Ben's reviews.
- **The pipeline:** `tools/art/skin.py plan`, `build`, `check`, `review` with the recipe `art/skins/jeanne.json`. One command generates the animations that are missing or changed and bakes `sheet.png` and `skin.json`.
- **Five versions of Jeanne have full sheets** (17 animations each): `black_lys`, `black_radiant`, `black_sword`, `platinum_lys`, `auburn_lys`, baked in `art/work/skins/jeanne/` (git-ignored until Ben approves one). Play one with `scripts/run.sh -- --skin=art/work/skins/jeanne/black_lys`.
- **A debug skin select screen** (`scenes/tools/skin_select/`) comes after the menu whenever this machine has skins to choose from: it lists every folder with a `skin.json` under `assets/sprites/`, `art/work/skins/` and `local/skins/`, plays the chosen one's animations, and starts the fight with it. One skin for every player; it is a tool for comparing skins, not the game's character select.
- **After Ben's first plays (2026-12-19 and 20), all proposed and on issue #104:** thrusts are baked on their move's ticks so the spear is fully out when the hit lands (`hit: "reach"` in the recipe); a hit box can name its weapon's point so the impact is drawn on the spear (`HitBox.impact`); and a skin can carry one-shot effects the game plays over the enemies (`systems/combat/effects.gd`, an `effects` table in `skin.json`). Ben's pick: every spear version carries the steel streak by default, and the fire one is saved for later (`effect_sets` in the recipe; `auburn_lys_streak_fire` still plays it). His direction for later: Jeanne's weapons are equipped, and can be plain steel, fire or light. Still open from his plays: a left-facing set so she keeps her spear hand when she turns, and what guard does from a crouch (today, nothing).
- **The first enemy has a sheet** (#4; `docs/design/2026-12-20-footsoldier-warrior.md`, proposed). From a brainstorm with Ben on 2026-12-20: anonymous English footsoldiers in basic kit, the same size as Jeanne; the warrior carries the shield and stands in for the `shielded` kind; the fast one and the thrower are different enemies and wait until he is right. Ben picked the axe man from eight stills (the four steered by Jeanne's still matched her height and feet line to the pixel) and approved his sheet as it stands: nine animations (idle, walk, jab, shield bash with its wind-up, block, hurt, launched, knockdown, getup), 77 frames on a 288 by 256 cell, in `assets/sprites/footsoldier/axe/`, built by `python3 tools/art/skin.py build art/skins/footsoldier.json`. A placeholder for the first demo, for T and E to react to. **He is in the game since #132** (`docs/design/2026-12-20-crowd-sheet-renderer.md`, proposed): the shielded kind and the plain small fry are drawn from his sheet, by one renderer per lane (`scenes/enemies/crowd_renderer.gd`) in place of a draw per body; a kind names its skin as data (`CrowdKind.skin`), and the fast one and the thrower, which name none, stay rectangles until they have their own art. Known and left: the plain one shows a shield that does not block, so the two kinds look alike, and a broken shield still shows. Ben has not played it. The debug skin select screen still lists `footsoldier/axe` beside the player's skins (he has no jump, crouch or dodge, so those show the plain figure). The burning death of #63 around his own sprite (`art/jobs/footsoldier_burning.json`, candidates on Ben's Mac): Ben kept the two that animate his still ("good effort, especially 1 and 2") without committing one yet, and asked for a flying-off burning death, since making enemies fly off is a big part of the fun. Of four takes, "6 is very good": it is in his sheet as `burn_launched` and `burn_down` (with `burn_stand` below, twelve animations and 111 frames now; the game asks for none of them yet). "5 is good but the flames could look better": three takes with reworked flames did not beat it ("6 is better, reworked is weird"), and he named the direction for fire on a body: "the whole street fighter dhalsim effects vibe of catching on fire". Of four takes of a standing burning death in that look he liked the kneeling one but for its jump to ash, and picked it with a new ending joined on: `burn_stand` in his sheet. 165 generations.
- **The camp has its floor and backdrop as art** (#5, closed by #124; `docs/design/2026-12-20-camp-stage.md`, proposed). From a brainstorm with Ben on 2026-12-20: an English siege camp outside Domrémy in the summer of 1428, late afternoon, no fantasy (the place and date are story, for the meeting). Ben picked each piece on a 1080p page with Jeanne and the footsoldiers on the lanes: a mud road as a loop of three strips, a rut drawn by code for each lane line, a far valley with the village, a loop of four tents panels, and a looping smoke column, in `assets/tiles/camp/` and `assets/backgrounds/camp/`. 795 generations. **Not wired:** the stage still draws itself in code, and the note lists where the mock-up put each layer. `docs/art.md` changes with it, as proposed: floors are painted strips, not 128-pixel tiles, and no call returns a 1920 by 1080 layer. Ben sent T and E the candidates page.
- **Jeanne's ten effects** (#63) are in `assets/vfx/`, picked by Ben, and not wired: only the thrust's streak plays in the game, as a skin's own effect.
- **A skin changes only what is drawn.** The impact's point feeds the hit sparks and nothing else, so a replay (below) does not record which skin was on.
- **Waiting on Ben:** which version (or versions) of Jeanne to keep, his notes per animation, and a burning death. The approved version moves to `assets/sprites/jeanne/` in its own pull request. His play of the footsoldiers in the melee (#132). Then the fast one and the thrower, the effects of #63 wired in, the Captain and the stage.
- Of the feel pass below, #96 is merged and #97 is left. It does not block the art.

## 2026-12-20: nine changes from a review of the game

Ben had the game and its roadmap reviewed against what is published on modern beat 'em ups, fighting games and engine design. The report is on his Mac, not in the repository. Nine changes came out of it, each with its issue, and all nine are in `main` since 2026-12-20. **Ben asked for the merges before playing any of them. His play is still owed, and every one is proposed.**

- **Spells on a Special button** (#96, pull request #115; `docs/design/2026-12-20-spells-on-special.md`). Key I, the left trigger on a pad. Special alone is the fireball, with forward or back one homing missile, with down the blast. A spell's motion with Special or the heavy gives the heavy spell for 30 mana, and the fireball motion twice gives the super. The motions with J and L still work. It is a fourth button on top of the layout the team agreed, so it goes to the meeting with the build to play. Not tried on a real pad.
- **A spell's motion is read from the tick its button went down** (#106, pull request #109), so a motion finished during a hit's freeze is no longer lost.
- **A blocked swing no longer frees the attacker** (#105, pull request #111): only a hit that lands does.
- **The killing blow sends a body flying even when it was still reeling** (#113, pull request #118). Before, a small fry killed in hitstun stood at zero health and soaked up hits.
- **The crowd's cost grows in line with its size** (#107 and #116, pull requests #114 and #119). The director's spacing and the carried launches compared every pair of bodies; both now look only at neighbours, and the fight is the same to the last bit (identical state hashes against the old code). Headless on an Apple M4, logic only: a tick with 500 bodies went from 19.0 ms to 2.7 ms, and with 1,000 from 70.8 ms to 6.9 ms, against 16.7 ms for a tick. `scenes/stress_test/crowd_director_bench.gd` prints the table. Drawing is not in these numbers.
- **The tests run on every pull request** (#108, pull request #110). `scripts/test.sh` runs every test script with a 120-second limit each (40 at first, which the slowest test overran on a slow runner, #130) and reads Godot's output for errors, and `.github/workflows/tests.yml` runs it on every pull request and every push to `main`: about a minute on GitHub's runner. Making it a required check is a repository setting, Ben's to turn on.
- **A session records itself** (#120, pull request #121; `docs/design/2026-12-20-replays.md`). The mode, the seed, each player's inputs and the debug keys that change the fight are kept, with a hash of the fight every second. F10 saves it; `scripts/replay.sh <file>` plays it back in a window, `--check` says whether the fight still matches, `--bless` accepts a change made on purpose. No replay is kept in `tests/replays/` yet, and none was tried from a Mac to the Linux runner.
- **Looking closely** (#122, pull request #123): P freezes the fight without the pause menu, N plays one tick with whatever is held, H shows each player's input history as the game read it. None of the three is recorded.

**Left from the review.** Read the report with Ben before picking one up.

- **Buildable:** the first kept replays as tests, and one recorded on a Mac checked on the Linux runner; a check in `tools/art/skin.py` that a baked sheet stays within 4,096 pixels a side, the safe texture size on older graphics hardware (the footsoldier's is 2,304 by 3,584); moves that send events, so the fight's rules stand apart from what is drawn and heard. The shared renderer for the crowd's sheets is built (#132).
- **Ben's call first:** the throwers (#97) and whether to widen it; the director's tokens; waves as budgets; an armoured elite; the light blast's price; a back attack and a throw; co-op scaling and a revive; the boss's armour; frame pacing and a minimum machine.
- **The team's call:** the licence and how the use of AI tools is disclosed; the story with #33; a limit on ground combos (#112); the fourth button; what goes into a first build to show.

## The core-loop feel pass: three steps merged, the throwers (#97) left

Ben played both slices end to end on 2026-10-18 (issue #92; his words are quoted on the issues each thing belongs to). **The shapes pass:** the boss fight is the right size and feel, only too weak for now; the level and the kinds are nice; the swing is reactive enough. **The core loop does not pay off yet:** being surrounded is too hard to get out of, the spells neither clear a pile nor cast easily in one, the throwers flee out of the knight's short reach, and the knight's tank kit (guard, taunt) has no answer to a crowd when played alone. The plan that follows is `docs/plans/2026-10-18-core-loop-feel-pass.md`: a feel pass on the loop, not a new slice and not a change of direction. Its steps, in order:

1. **A way out of the pile** (#94): the light blast as the free, instant get-off-me move; a cap on the crowd's chain and invincible hop ticks if that isn't enough. Built on `code/94-way-out` on 2026-10-18 (`docs/design/2026-10-18-way-out-of-the-pile.md`, proposed): the headless sandbox test found the crowd leaves gaps and the kit had nothing to clear with; the blast now comes out at once, invincible, launching everything around the knight in every lane, a shove through shields, 6 damage, free. Ben played it on 2026-10-18: he gets out every time with one input, and the melee no longer frustrates when the crowd closes in. Merged as pull request #100 on 2026-10-18.
2. **Spells that clear** (#95): the heavy spells hit hard, wide and launch, the super sweeps every lane, mana retuned so a three-hit combo pays one heavy spell; with the knock-ons and carried launches of #63 that need no effects. Damage stays plain move data that today happens to kill the first level's plain small fry with a heavy spell: a number, not a rule (Ben's correction on #95, 2026-10-18; stronger mobs and character stats come later). Built on `code/95-spells-clear` on 2026-10-18 (`docs/design/2026-10-18-spells-that-clear.md`, proposed): the heavy fireball pierces its lane, the heavy blast shoves through shields, the super flies in every lane, every heavy launches the Captain, all heavies cost 30 and the combo pays 30, and a launched small fry bowls over the ones it flies into, credited to the player's combo. Ben played it on 2026-10-18: "pretty nice"; after a fix to the blasts' timing (the light's ring lingers, the heavy comes out quicker) they feel right. Merged as pull request #101 on 2026-10-18.
3. **Spells on buttons** (#96), motions kept as the alternative. Built on 2026-12-20 as one Special button where the stick picks the light spell (`docs/design/2026-12-20-spells-on-special.md`, proposed; see the section above) and merged as pull request #115 the same day, before Ben played it. It touches the button layout the team agreed on (two attacks plus guard; Ben and T agree in writing, E to confirm), so it goes to the meeting with the build to play.
4. **Throwers** (#97): back off less, within the knight's reach. Numbers only.

Only #97 is left, numbers only; the review suggests looking at more than the numbers, which is Ben's call. For the meeting, not the plan: every character must work solo, so the knight's crowd control or the caster next (#98, with #33); the spell economy after step 2; the boss's strength after #90.

What is known to be missing or pending: Ben's play of the nine changes of 2026-12-20; the generated effects for the crowd feel pass wired in (#63); the real sounds (E, #87); any play by T or E since the first proof of concept; the weekly meeting with its agenda below.

## What runs today

| What | Where | How |
|---|---|---|
| The game: the menu and the stage | `scenes/main/` (the menu), `scenes/levels/poc_stage/` (the stage), `scenes/levels/` (levels, arenas, waves), `systems/camera/`, `systems/enemies/` (the crowd director, kinds, brains, the boss), `scenes/props/`, `systems/audio/`, `systems/input/lobby.gd` (joining) | `scripts/run.sh`, or F5 in the editor. The menu offers the **boss fight**, the **melee** (the first level, "The camp") and a **sandbox** (the melee's stage, free; add enemies and barrels one by one, standing still until told). In the melee and the sandbox any button on a second or third pad joins. In a fight, Tab lists every key |
| The crowd stress test | `scenes/stress_test/` | `scripts/run.sh res://scenes/stress_test/stress_test.tscn` (add `-- --benchmark` for the timed table) |
| The move preview tool | `scenes/tools/move_preview/` | `scripts/run.sh res://scenes/tools/move_preview/move_preview.tscn`. Steps through a move frame by frame and reloads it when its file is saved |
| The tests, twenty-four scripts | `tests/*_test.gd`, `scripts/test.sh` | `scripts/test.sh` imports the project, runs every script and prints a line for each; GitHub runs it on every pull request and every push to `main`. One script alone: `godot --headless --path . -s tests/<name>.gd --quit-after 8000` prints `all passed` (`carries_linear` needs `--quit-after 20000`). `poc_player`, `move_preview`, `hits`, `crowd`, `camera`, `coop`, `mana`, `guard_bar`, `enemies`, `level`, `props`, `sounds`, `boss`, `way_out` (the sandbox pile, run headless, with the numbers for the hop, the dash and the blast), `spells_clear` (the heavy spells, the super, the carries), and since 2026-12-20 `blocked_swing`, `motion_in_hitstop`, `spells_on_special`, `death_in_hitstun`, `crowd_linear`, `carries_linear`, `replay`, `tick_step`, `crowd_renderer`. After adding a `class_name`, run `godot --headless --path . --import` first |
| Replays | `systems/replay/`, `scripts/replay.sh`, `tests/replays/` | F10 in a fight saves the session so far to the game's own data folder. `scripts/replay.sh <file>` plays it back in a window; `--check` says whether the fight still matches the recording; `--bless` accepts a change made on purpose |
| The crowd's logic cost | `scenes/stress_test/crowd_director_bench.gd` | `godot --headless --path . -s scenes/stress_test/crowd_director_bench.gd --quit-after 100000 -- 48 100 200 300 500` prints milliseconds per tick and a state hash for each crowd size |
| The crowd's drawing cost | `scenes/stress_test/crowd_draw_bench.gd` | `godot --path . -s scenes/stress_test/crowd_draw_bench.gd -- 48 100 200 500` opens a window, plays the real director one tick a frame with vertical sync off, and prints frames a second, milliseconds a frame and draw calls for each crowd size. `--figures` draws the plain figures instead of the sheets |
| The placeholder sounds | `tools/audio/make_placeholders.py` | `python3 tools/audio/make_placeholders.py` remakes `assets/sfx/` and `assets/music/` (needs `oggenc` or ffmpeg) |
| The art pipeline | `tools/art/`, `docs/art.md` | `python3 tools/art/pixellab.py balance` and `python3 tools/art/budget.py` report from this repository (Ben's key, in his keychain). `gen.py plan art/jobs/probe_sizes.json` lists the sprite-size probe |
| Windows x64 and Linux x64 builds | `scripts/build.sh` | Zips land in `builds/`. Add `--skin <folder>` for a playtest build with a skin beside the executable: its zips are named `-private` and must not be published |

The controls are in `README.md`. The specs, all proposed, are in `docs/design/`: the combat core (decided) and the setup (2026-10-03); hits, the dummy, air attacks, cancels, guard, dodge and the crowd (2026-10-04, `hits-landing`); the proof of concept and the skin format (`poc-1080p-player`); the camera and arenas, co-op, mana, the guard bar and taunt, the crowd walls and flanks, enemy kinds, the combat feel (2026-10-17); levels and results, props and pickups, placeholder sound, the boss camera, the boss (2026-10-18). The sounds and music the game needs are listed for E in `docs/audio.md`; the art guide is `docs/art.md`; character frames follow `docs/skins.md`.

## Showing someone around

For a Claude whose person asks what there is to see or try, or says "show me around", and for the review above. Go one step at a time, run the commands yourself, and wait for their reaction before the next step. The same tour, written for a person, is in `README.md` under "Try it".

1. **Check the setup.** `source scripts/godot.sh && "$GODOT_BIN" --version` must print 4.7.2. If Godot is missing or another version, stop and help them install 4.7.2 (see `SETUP.md`). Pull `main` first.
2. **Run the game:** `scripts/run.sh`. The menu: pick **Melee**. Tell them what they will see: the knight (a plain blue figure unless a skin is present; a build Ben sent may show a drawn character, which is private and not in the repository), a camp with hills and a castle behind, and a wave of small fry walking in from the right.
3. **The basics:** walk (A, D), the three lanes (Q and E), a light (J), a heavy (L), the combo J, J, L, hold W as the L lands, then J and L in the air. **The new feel (#80):** after a hit lands, hop (Q or E) or dash (Shift) straight out of the swing; hold Shift with a direction to run and press J or L for the lunge. Lights step forward on their own.
4. **The guard and the taunt (#72):** hold K as a wave arrives. The white bar drains, the crowd converges on your lane and piles on your side (the knight is a tank), and it breaks into a launch at zero. Let go and hit back to refill it. F8 makes the bar three times bigger.
5. **Mana and spells (#60, #50, #96):** the blue bar fills as hits land. The light spells are on Special (I, the left trigger): alone the fireball, with forward or back a missile, with down the blast, all free. The motions still work. The fireball (down, down-forward, forward, J) is free; with L it costs 30 (one three-hit combo) and falls back to the light one with a red flash when short; missiles (forward, down-forward), the blast (down twice) and the super (the fireball motion twice, L) likewise. Since #95 the heavies launch and clear: the heavy fireball through a lane, the heavy blast the pile around you, the super every lane; a launched small fry bowls the ones it flies into.
6. **The kinds (#61):** the footsoldiers with an axe and a shield are two kinds that look alike for now (#132): the plain small fry, and the shielded one, who blocks from the front until two heavies break his shield and winds up a bash under a red mark that breaks your guard (dodge it). The yellow slim figure is fast and weak, the green one keeps back and throws rocks; those two have no art yet. Barrels (#64) break in two hits and drop a potion.
7. **Through the level (#62, #58):** beat both arenas, walk on at GO, read the results. R goes again. With a second pad, any button joins player 2 (#59).
8. **The boss fight (#67, #66):** from the menu. The Captain: strings, a red mark before its heavies, its grab and its shot, a second phase at half health, the camera zooming on the two of you. K.O. ends it either way.
9. **The sandbox:** 1 to 6 place a small fry, a big dummy, a fast one, a shielded one, a thrower or a barrel in front of you; F5 sets them going; F6 adds a wave. F1 shows the boxes, F2 cycles the lane presets, F3 shades the back lanes, F7 refills mana, F9 mutes. P freezes the fight, N plays one tick, H shows the input history, F10 saves a replay.
10. **The move preview tool:** `scripts/run.sh res://scenes/tools/move_preview/move_preview.tscn`. The red and green rows of the timeline: when the move can hit, and when it can be cancelled. Have them change a number in the inspector ("Tuning a move without code" in `README.md`); that is the check that closes #8. Keep the change through an issue and a branch, or throw it away with `git checkout -- data/moves/poc`.
11. **The stress test on their machine:** `scripts/run.sh res://scenes/stress_test/stress_test.tscn -- --benchmark`. Post the table, with their processor and graphics card, on issue #3.
12. **Collect their reactions.** Ask what felt good and what felt off, then offer to post their words as comments on the matching issue. Show them the comment before posting it.

| What they talk about | Issue |
|---|---|
| The feel of a swing: cancels, the dash, the step | #80 |
| Hits: hitstop, knockback, launchers, juggles, the shake | #9 |
| The guard, the guard bar, the taunt, the tank | #72, #41 |
| Mana, spells, the super | #60, #50 |
| The crowd: how it gangs up, walls, flanking | #75, #48, #49 |
| The kinds of small fry, the shield bash | #61 |
| The level, its waves and arenas, the results | #62, #58 |
| Barrels and potions | #64 |
| The boss, its strings and tells; the camera on the pair | #67, #66 |
| Co-op with pads | #59 |
| Sound | #65, #87 |
| Lanes, the controls, the screen and sprite size | #17 |
| Frame rate with a crowd | #3 |

Everything they react to is **proposed**. Don't defend it: their reaction is what the weekly meeting needs. Someone with no GitHub account yet can give their reactions to Ben, or write them in the "Game brainstorm" Google Doc.

## Decided, and still proposed

- **Decided** (see `docs/design/2026-10-03-combat-core.md`): 60 ticks a second with every duration in ticks, the game slows down and never skips ticks, moves are `.tres` data played by one move player, two kinds of body (full fighters and a light crowd body) with one set of hit rules, hits resolved once per tick in a fixed order. Godot 4.7.2.
- **Proposed, Ben's positions, for the meeting:** 3 lanes with thickness, motion inputs, two attacks (light and heavy) plus guard with spells and later commands on their own pad buttons (Ben and T agree in writing, 2026-10-11; E to confirm; built on 2026-12-20 as one Special button, #96), block and dodge, fully unique move lists, damage numbers on every hit, no friendly fire. E has agreed to motion inputs in round three.
- **Proposed, Ben's directions of 2026-10-17 and 2026-10-18, built and for the meeting:** the combat feel (a landed hit frees you, a dash with a running attack, lights that step; `docs/design/2026-10-17-combat-feel.md`); classes through the bars, the knight a tank whose guard taunts; boss fights asymmetric, the boss much stronger and all three characters needed (how is Open, #90).
- **Proposed and being explored:** a 1920 by 1080 screen with large sprites, see the next section.
- **Open:** the three characters and who the bosses are (#33), how the three take part in a boss fight (#90), the licence (MIT or GPL), the store, the title.

## The direction being explored: 1080p with large sprites

This is not decided, and it pulls against two things the game bible has as decided: pixel art made with PixelLab, and huge crowds.

- Ben compared sprite sizes from 38 to 278 pixels tall in mock-ups and preferred large sprites at 1080p native. The project's viewport was changed to 1920 by 1080 for the proof of concept, marked proposed.
- A hand-drawn sprite for the player is expected. Until then the repository draws a plain figure in code.
- PixelLab's character creator caps at a 256 by 256 canvas. A knight generated there (about 227 pixels tall) kept its look across a 9-frame idle. Walks and attacks at that size are untested.
- At this size the screen holds about 30 to 50 enemies with three lanes, against 100 or more with small sprites.
- The 1080p stress run held 1,000 large animated enemies at about 4% of a tick on a MacBook Air M4. **That number is the stand-in simulation of `scenes/stress_test/crowd_sim.gd`, not the game's crowd.** The real director and combat, measured headless on 2026-12-20 on an Apple M4, took 114% of a tick at 500 bodies and 425% at 1,000 before #107 and #116, and take about 16% and 41% since. Drawn from the footsoldier's sheet (#132, the same machine, `crowd_draw_bench.gd`), a tick played and drawn takes 3 ms at 48 bodies and 10 ms at 500, in 8 draw calls at any size, where each body drawing its own rectangles took 21 ms and 1,001 draw calls at 500. That is the crowd alone, on strong graphics hardware: weaker hardware is still unmeasured, and still the risk.

## Issues

**Built, merged, proposed, waiting on the team's play.** Each has a spec in `docs/design/` and is done when the team has played it and agrees.

| Issue | What is there |
|---|---|
| #9 Hits, #23 Air attacks, #8 Cancels and the move preview tool, #41 Guard, #43 Dodge, #45 The first enemy that attacks | The proof of concept's fighter: hitstop, hitstun, knockback, launchers, juggles, knockdown and get-up, shake, a combo counter; air moves; cancel windows as data; a guard; a dash with invincible ticks; a dummy with a brain. #8 closes when someone who doesn't code has changed a move with the tool. |
| #48 The crowd, #49 Smart following, #50 Spells that scale | Pooled small fry with a director (tokens, spacing, lane following); the fireball, missiles, the blast and the super in light and heavy versions, all move data. |
| #58 Camera and stage, #59 Co-op, #62 Level and results | A camera that follows with a look-ahead; a stage three screens wide with a parallax backdrop; arenas that lock the camera; three pads joining, the camera framing everyone, the crowd fighting them all; the melee as a `Level` of waves of kinds, with the time, hits taken and best combo at the end. |
| #60 Mana, #72 Guard bar and taunt | Hits pay, heavy spells cost and fall back to light when short; a guard bar drained by blocked hits, refilled by hits landed, breaking into a launch at zero, a tank preset on F8; the knight's guard taunts the crowd into its lane, converging with stragglers, lingering after. |
| #75 Crowd walls and flanks, #61 Enemy kinds | Players are walls in their lane; the crowd goes round through the side lanes, a couple at a time; four kinds as data (plain, fast, shielded with a telegraphed guard-breaking bash, thrower). |
| #80 Combat feel | A landed hit frees you into anything, a whiff commits you; Shift held runs, with a running light and heavy; lights step forward, eased. Ben: "much better"; his quirks are not listed yet. |
| #64 Barrels and potions, #65 Placeholder sound | Barrels in three states that drop a potion; ten synthesized cues and a loop through one pool, F9 mutes. |
| #66 The boss camera, #67 The boss | Zoom and pan on the pair, pulling out as they separate; the Captain with strings by name, tells, a grab that holds then throws, two phases, a named bar, an intro and K.O. |
| #54 Sandbox menu, #17 1080p proof of concept | The menu's three scenes and the pause menu; the depth presets (F2) and shading (F3), played by all three. |

**Open questions and the rest.**

| Issue | State |
|---|---|
| #94 A way out of the pile | Done: pull request #100 merged on 2026-10-18. Ben gets out every time with one input; the melee no longer frustrates when the crowd closes in. |
| #95 Spells that clear | Done: pull request #101 merged on 2026-10-18. Ben played it; the spells clear a pile and the blasts feel right after a timing fix. The spell economy (#60) goes to the meeting with the new numbers. |
| #96 Spells on buttons | Built and merged on 2026-12-20 (pull request #115) as one Special button. Not played by Ben yet; the fourth button goes to the meeting. |
| #97 Throwers | The last step of the core-loop feel pass. Not started. |
| #105, #106, #107, #108, #113, #116, #120, #122 | From the review of 2026-12-20, all merged that day: see "nine changes from a review of the game" above. Not played by Ben yet. |
| #112 Ground combos have no limit | For the meeting: a light loop is infinite at a wall. Nothing built. |
| #132 The small fry drawn from a sheet | Built on 2026-12-20: one renderer per lane, the shielded and the plain small fry as the footsoldier, the benchmark's tables on the issue. Not played by Ben yet. |
| #104 Jeanne, the paladin | The pipeline, the rules, the skin select screen and the thrust's streak are in `main` (pull request #125). Open until Ben picks a version and says how it plays. |
| #98 Every character must work solo | For the meeting with #33: the knight's crowd control, or the caster next. |
| #92 Find the fun | Done on 2026-10-18: Ben's reactions are on the issues, the plan is `docs/plans/2026-10-18-core-loop-feel-pass.md`. |
| #2 The combat core | Sections 1, 3, 4 and 7 are decided. Sections 2, 5 and 9 wait for the meeting. |
| #90 Boss fights: tag team, 3v1 or something else? | For the meeting, with #33 (characters appear as bosses, then unlock). |
| #63 Crowd feel pass | Its knock-ons and carried launches are in main since #95. **Jeanne's first effects** were generated with PixelLab's effects artist from 2026-10-25 (`docs/design/2026-10-25-jeanne-effects.md`, proposed), and the ten Ben picked are in `assets/vfx/` since pull request #125: the sun, the sword of flame, the super's sword, the light dart, light and fire impacts, the taunt's aura, a blood hit, a block hit and a blood death. The wiring into the game is the next step. |
| #87 Sound effects and music | E's, from `docs/audio.md`. |
| #3 Crowd stress test | Measured on Ben's Mac. Needs numbers from E, T and Ben's Windows PC. |
| #11 Port the PixelLab art pipeline | In review. The tools report the balance from here; `docs/art.md` is the guide; the size probe of 2026-10-11 found `create-character-v3` at 256 matches Ben's knight (`art/refs/`). Done when the meeting has picked the look and size. |
| #4 Placeholder art | Rewritten on 2026-12-20 as generated enemies: the footsoldier warrior has his sheet in `assets/sprites/footsoldier/axe/` and is drawn in the game since #132 (see above). The plain kind (no shield), the fast one and the thrower have no look yet. |
| #5 Placeholder stage | Rewritten on 2026-12-20 as generated art for the camp: the road, the rut, the far layer, the tents and the village's smoke are in `assets/tiles/camp/` and `assets/backgrounds/camp/` (see above), not wired. Road D, Ben's other pick, has no loop yet. |
| #10 Milestone 1 build | Not started. The build script exists. |
| #68 Rounds | Scrapped by Ben on 2026-10-18 for the asymmetric boss fight. |

## Waiting on people

- **T** (GitHub `pipochao`, invited to the repository and the board on 2026-10-11): accept the invitations, install Godot 4.7.2, take the tour. T's round three is in: three lanes with a small perspective effect, 30 to 40 enemies at most, two attack buttons plus guard plus a spell button, block and dodge, combo counter only, no friendly fire.
- **E** (GitHub `T13nou`): finish round three, take the tour, run the stress test and post its table on #3; the sound effects and music from `docs/audio.md` (#87).
- **Ben:** play the nine changes of 2026-12-20, the Special button first (#96), and say what feels off; play the melee against the footsoldiers (#132) and say whether the plain one may carry a shield; pick a version of Jeanne (#104); turn on the tests as a required check if he wants it; list the quirks from the combat-feel spike on #80; play co-op with real pads; run the Windows build; answer the five newest round-three questions; write up what T and E said about the hits and the combos on #9 and #8.
- **All three:** a weekly meeting. Its agenda: sections 2, 5 and 9 of the architecture (lanes and depth, the 50-pixel preset; the resolution, where the probe says 1080p native with characters about 240 pixels tall in the look of Ben's knight; the button layout, where Ben and T agree on two attacks plus guard and E has to confirm; what guard and dodge should stop); the combat feel of #80; classes through the bars and who the three characters are; the shape of boss fights (#90) and bosses that unlock (#33); every character working solo, the knight's crowd control or the caster next (#98); spells on a Special button, built (#96); a limit on ground combos (#112); the spell economy (#60) after #95; the enemy's feel.

## Working in this repository

- Follow `CLAUDE.md`: an issue, a branch named `<type>/<issue>-<name>`, a pull request. `main` is protected, for admins too. Ben merges, or asks his Claude to, one request each.
- "Who does what" in `CLAUDE.md` (2026-10-11): code changes come from Ben or from issues Ben assigned; T's and E's sessions run, test, QA, try assets and propose values, in this repository and never a fork.
- Ben's way of working on 2026-10-17 and 18: a step is built on a branch with a proposed spec and tests, Ben plays it on that branch and says what feels off, the fix goes on the same pull request, then he asks for the merge. A spike on a throwaway branch came first for the combat feel.
- New issues are not always added to the board automatically. Check, and add them by hand.
- The tests run on GitHub for every pull request and every push to `main` (`scripts/test.sh`). Run it before opening a pull request.
- A pull request stacked on another's branch is pointed at `main` (`gh pr edit <number> --base main`) once the one below is merged, and before that branch is deleted: deleting the base closes it.
- `builds/` and `local/` are git-ignored. `local/` holds private placeholder art that must never be committed or shipped, and the export presets leave both folders out of builds. A built game therefore shows the plain figure, unless a skin sits in `skins/player/` beside its executable (see `scripts/build.sh --skin`). That lookup has not been tried on a real Windows or Linux machine yet.
- The "Game brainstorm" Google Doc opens with a "Where we are" recap. The `meeting-notes` skill refreshes it after a meeting. It was last written on 2026-10-03 and does not mention the proof of concept yet.

## Things that have bitten us

- macOS ships Bash 3.2: a heredoc inside `"$(...)"` breaks on apostrophes. BSD `sed` has no `\b`.
- Godot exits with code 0 even when a scene fails to load. Check its output for `ERROR` lines.
- A script run with `godot -s` that hits an error never quits. Add `--quit-after <frames>` as a safety.
- In a `Node` script, don't name a variable `_input`: it shadows the engine's callback.
- `draw_texture_rect_region` with a negative width mirrors the image in place. Don't also move the rectangle.
- A `SceneTree` script's `_physics_process` quits the game if it returns anything but false, and a function that uses `await` returns something. Put the `await` in a helper.
- Godot's movie writer records at a fixed frame rate, so a recording never shows real performance.
- A new `class_name` script is unknown to a headless test run until `godot --headless --path . --import` rebuilds the class cache. The first run after adding one fails to parse with "Could not find type".
- To capture the running stage, a `SceneTree` script run with a window (not headless) can `change_scene_to_file`, await some `physics_frame`s and save `root.get_viewport().get_texture().get_image()`. Drive the player with an `InputSource.Held`.
- Headless Godot's dummy audio driver reports every stream that was ever played as "still in use at exit" (and leaked ObjectDB instances), however it was stopped or freed. In a window the same run reports nothing. Ignore those lines in test output; a test fails only on `failed`.
- A scene added to `root` inside a `SceneTree` script's `_initialize` gets no `_ready` yet: `await process_frame` in a helper first, then add it (`tests/coop_test.gd` does).
- `draw_circle` (and any polygon) is a draw call each, however many share a node: 500 shadows drawn as circles took 14 ms of a frame. Many of the same shape are drawn as rectangles from one shared texture, which Godot batches (`CrowdRenderer.shadow_texture`).
- A built game has no PNG files, only their imported textures, so art in the project is loaded with `load()` (`FighterSkin.load_texture`); a `skin.json` is packed as it is, since Godot counts JSON files as resources.
- Fighters in tests have no mana or guard bar unless given one (`max_mana`, `max_guard` of 0 mean free spells and an unbreakable guard), and a move list in the order the fighter tries them: a move with a motion goes before the plain button.

## Suggested next steps

1. **Ben plays `main`:** the Special button (#96), the two fixes (#105, #113), a replay saved and played back. What feels off goes on each issue and is fixed first.
2. **Jeanne (#104):** Ben picks a version; it moves to `assets/sprites/jeanne/`.
3. **Wire the art in:** the footsoldier is drawn on the small fry (#132, for Ben to play); still to do, the camp's layers in the stage (#5's note says where each goes); Jeanne's effects (#63).
4. **The throwers** (#97), the last step of the core-loop feel pass.
5. **Hold the meeting** with the agenda under "Waiting on people". Then mark sections 2, 5 and 9 of `docs/architecture.md` and update the game bible.
6. **T and E take the tour**, post their reactions on the issues, tune a move with the preview tool (closes #8), and put their stress-test numbers on #3.
7. **After the meeting:** the knight's solo tool or the next character (#98), the crowd's effects (#63) when Ben's arrive, the boss fight's shape (#90), the characters through the workflow in `docs/art.md`, and #4 and #5 rewritten for the chosen size.
