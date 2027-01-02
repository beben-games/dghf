# Untitled beat 'em up

A 2D side-scrolling beat 'em up set in a Hundred Years' War with magic: huge crowds of enemies, spell combos, three playable characters, solo or local co-op. Made in Godot by Ben, T and E.

- `docs/STATUS.md`: where the project stands right now
- `docs/game-bible.md`: what the game is, and the decisions so far
- `docs/art.md`: how the team makes visual assets, and the pipeline tools in `tools/art/`
- `docs/meetings/`: notes from the weekly meetings
- `CLAUDE.md`: the rules every contributor's Claude follows

## Try it

What there is to play today, in about fifteen minutes. If you work with Claude, ask it to "show me around the game": it follows the same tour from `docs/STATUS.md` and runs the commands for you.

1. **Run the game:** `scripts/run.sh`. A menu opens on **Solo** and **Co-op** (issue #261): Solo is one player as Jeanne; Co-op is up to three, each as the character they pick, the caster and the fast one being prototypes, and one player may start it alone. The one you pick then offers its scenes, all three for Solo, the level and the sandbox for Co-op: **Boss fight** (the Captain, a placeholder boss with strings, telegraphed heavies, an unblockable grab and a second phase at half health, under a fighting-game camera that zooms on the two of you, with the lanes closer), **Melee** (the first level: three arenas of waves of mixed small fry along a stage nearly five screens wide; beat the waves, walk on, and see your time, hits taken and best combo at the end) and **Sandbox** (an empty stage that scrolls freely: 1 adds a small fry in front of you, 2 a big dummy, as many as you like, and they all stand still until F5 tells them to fight). Pick with up, down and Enter, or on a pad with the d-pad or the stick and A (issue #181). A character select comes next: six portraits, of which only Jeanne can be picked in Solo, and Jeanne, the caster and the fast one in Co-op; your first key or button sits you down, then press Enter again. Esc goes back, from a list of scenes to Solo and Co-op too. The level opens on a few lines of dialogue (J or Space for the next line, Esc to skip them all) and shows one more at its clear; these lines are drafts. Without a skin your character is a plain blue figure: that is expected. In a fight, Tab opens the pause menu, which lists every control and key below.
2. **Move around:** walk, jump, crouch, and change lane with Q and E. The controls are in the table below.
3. **Hit the dummy:** light (J), heavy (L), and a fireball from a distance. Press F1 to see the hitboxes.
4. **Do the combo:** stand next to the dummy and press J, J, L, each press after the hit before lands. As the L lands, hold W to jump after the dummy, then press J and L in the air. That is five hits.
5. **Look inside a move:** `scripts/run.sh res://scenes/tools/move_preview/move_preview.tscn`. Step through a move with the left and right arrows, and change move with up and down.
6. **Change a move yourself:** see "Tuning a move without code" below.
7. **Fight it:** press F5 and the dummy walks up, attacks and sometimes guards (F5 starts and stops every enemy on the stage, big and small). Guard (hold K) and dodge (Shift) against it.
8. **Fight a crowd:** press F6 a few times for ten small fry at a time (up to 48). They surround you and jab; you have a health bar now, and R starts over when you go down.
9. **Bring a friend:** on the character select, any button on a gamepad, or on the keyboard, takes the next seat (your first press sits you down, the next ones move and pick): each player moves their own cursor and picks their own fighter, and the fight starts when everyone seated has picked. In a fight, any button on a device nobody holds joins as the next player. Each has a health bar of their own; the screen's edges hold you together, and the crowd fights you all. Up to three. A player who goes down is raised by an ally who stands by them and holds the guard for two seconds.
10. **Say what you think:** which parts felt good and which felt off. Comment on the issue for that part (the list is in `docs/STATUS.md`), or tell Ben.
11. **Send your logs:** every run from the menu writes a small file of what happened in the fight (waves, kills, hits, the frame rate, your machine's system, processor and graphics card; no name, nothing typed). A built game keeps them in a `runs` folder beside the game (issue #185); run from the project, they are in the game's own data folder. Under the pause menu (Tab), O opens the folder. Attach the files in `runs/` to your comment, or send them to Ben. They stay on your machine until you do.

## Tuning a move without code

1. Start the move preview tool (step 5 above) and leave it running.
2. Open the project in the Godot editor. In the FileSystem panel, open `data/moves/poc/` and double-click a move, for example `light.tres`. Its values appear in the Inspector.
3. Change a number and press Ctrl+S (Cmd+S on a Mac). The preview tool shows the new version within half a second.
4. To play the change, close the game and run it again: the game reads the moves when it starts.

What the numbers mean:

- **Total Frames:** how long the move lasts. One frame is one sixtieth of a second.
- **Hit Boxes:** each has the frames it is out on (First Frame to Last Frame), its rectangle measured from the character's feet (up is negative), and what it does: Damage, Hitstun (how long the target is stuck), Hitstop (the freeze when it lands), Knockback (the push), Launch (above 0 sends the target into the air) and Shake (screen shake).
- **Cancels:** the frames during which the move can be cut short by another one, and by which. This is what makes combos.

Your changes stay on your machine until you commit them. To throw them away, run `git checkout -- data/moves/poc`. To keep them, work from an issue on a branch as usual.

## Running and building

- `scripts/run.sh` runs the game from the project, without opening the editor.
- `scripts/test.sh` runs the tests (see "Running the tests" below).
- `scripts/build.sh` builds Windows x64 and Linux x64 zips into `builds/`. It needs the Godot 4.7.2 export templates. With `--skin <folder>` it adds a character skin beside the executable, for playtesting art that is not in the repository: those zips are named `-private` and are not for publishing.

### Replays

The fight records itself as it goes (issue #120, being tried). **F10** in a fight saves the session so far as a small text file, in the game's own data folder, outside the repository; the screen and the log say where. The session goes on, so F10 can be pressed again.

- `scripts/replay.sh <file>` plays it back in a window. The players are driven by the file; the keyboard's debug keys that change the fight do nothing while it plays.
- `scripts/replay.sh --check <file> ...` plays it without a window, as fast as it goes, and says whether the fight still matches the recording: the file holds what the fight looked like every second, and the first second that differs is named. Attach the file to a bug report and anyone can see the bug happen.
- A replay copied into `tests/replays/` is played by `scripts/test.sh` from then on, with a line of its own: a play session becomes a test. When the fight is changed on purpose, such a replay differs by design; `scripts/replay.sh --bless <file>` rewrites its checks from the new game, once you have watched it and it still shows what it was kept for.

P, N and H work while a replay plays, so a recorded fight can be read tick by tick with its inputs beside it.

A replay holds each player's buttons tick by tick, the debug keys that change the fight, and the mode. It is only exact on the same version of the game.

To tune a move without code, run `scripts/run.sh res://scenes/tools/move_preview/move_preview.tscn`: it shows a move frame by frame with its hitboxes, and reloads it when you save the move file in the editor.

All three are Bash scripts (on Windows, use Git Bash) and need Godot 4.7.2 on the `PATH` as `godot`, or its path in `GODOT_BIN`.

### Running the tests

`scripts/test.sh` runs every test in `tests/` without a window, then plays every replay kept in `tests/replays/`, and prints one line for each, pass or fail, with the lines that failed it; `scripts/test.sh mana way_out` runs only those two tests. It ends with an error if a test or a replay fails. A replay that fails means the fight no longer plays out as recorded: `tests/replays/README.md` says what to do. Every pull request runs the same script on GitHub (`.github/workflows/tests.yml`), so run it before you push.

## Controls

The game is a sandbox for now: one character against the big dummy on one screen, or waves of small fry in arenas along a stage several screens wide, under a camera that follows. In the melee and the sandbox, up to two more players can join on their own gamepads. These controls are being tried out and are not final. Tab shows them all in the game.

| Action | Keyboard | Gamepad |
|---|---|---|
| Join as player 2 or 3 (melee and sandbox) | | Any button on a second or third pad |
| Walk | A, D or the left and right arrows | Stick or d-pad. The stick is read eight ways, a diagonal as wide as a straight direction (issue #182) |
| Jump | W, Space or the up arrow | Up, or A |
| Steer a jump | A or D held in the air; a jump out of a run keeps the run's speed | The stick or the d-pad held in the air |
| Crouch | S or the down arrow | Down |
| Change lane | Q (back), E (front) | Left and right shoulder |
| Light attack | J | X |
| Heavy attack (launches) | L | Y |
| Air attacks | J or L during a jump | X or Y during a jump |
| Guard | Hold K | Hold B |
| Dash | Shift with a direction: a dodge with invincible ticks, and a run for as long as it is held. Shift alone steps back | Right trigger |
| Running attack | J or L during the dash: a lunge, the heavy one a launcher | X or Y |
| A landed hit frees you | After a swing connects, anything can follow at once: the next attack, a special, a jump, a lane hop, the dash, or walking off. A miss commits you | |
| Light spells, on Special (being tried, issue #96) | I alone: the fireball. I with forward or back: one homing missile. I with down: the blast around you, the get-off-me move (out at once, invincible, launches everyone around you). All free | The left trigger |
| Heavy spells, 30 mana | The spell's motion below, then I or L | The same with the left trigger or Y |
| Fireball | Down, down-forward, forward, then J (light) or I or L (heavy: bigger, hits hard, launches and goes through everyone in the lane; needs a cleaner motion) | The same with X, or the left trigger or Y |
| Homing missiles, across lanes | Forward, then down-forward, then J (one) or I or L (three, bigger, launching) | The same |
| Blast around you, in your lane and the lanes beside it | Tap down twice, then J (the light one) or I or L (bigger, hits hard, launches everything around you through shields) | The same |
| Super fireball | The fireball motion twice, then I or L: huge, sweeps every lane in front of you and goes through everyone | The same |
| Mana | Hits fill the blue bar: a three-hit combo pays one heavy spell. Light specials are free; heavy ones cost 30, the super all of it, and a heavy you can't pay for comes out as its light version while the bar flashes red. The melee starts empty, the other scenes full | |
| Guard bar | Blocking drains the white bar by the hit's damage; hits you land refill it, a quiet moment slowly. At zero the guard breaks and the hit launches you; below a quarter it can't be raised | |
| Taunt | The knight is a tank: while you hold the guard, small fry within half a screen fight you, converge on your lane one after another (a few dawdle) and pile on from their side | |
| Combo | Light, light, heavy: each press after the hit before lands. Then hold up to jump after the target, and light, heavy in the air | The same |
| The menus and the character select | Arrows or W, A, S, D to move, Enter or Space to pick, Esc to go back. On the select, your first key sits you down | The d-pad or the left stick to move, A or Start to pick, B to go back, on any pad. On the select, your first press sits you down |
| Pause menu, with every control and key | Tab (Esc closes it) | Start (and Start again closes it) |
| Go again, on an end screen | R | Start |
| Back to the main menu, from the pause menu or an end screen | M | Back |
| Show hitboxes and hurtboxes | F1 | |
| Try another lane spacing and depth (fighters smaller further back) | F2 | |
| Shade the back lanes | F3 | |
| The big dummies guard | F4 | |
| Every enemy fights back, or stands still (big and small at once) | F5 | |
| Ten more small-fry enemies | F6 | |
| Refill everyone's mana | F7 | |
| A tank's guard bar for player 1, three times bigger | F8 | |
| Mute the placeholder sound and music | F9 | |
| Save a replay of the session so far (see "Replays" below) | F10 | |
| Freeze the fight without the pause menu, or let it go; play one tick, with whatever you hold on it | P; N | |
| Show each player's input history: the stick, the buttons and the ticks each was held, as the game read them | H | |
| A small fry in front of you in a random lane; a big dummy in front of you | 1; 2 | |
| A fast, a shielded or a throwing small fry in front of you | 3; 4; 5 | |
| A barrel in front of you | 6 | |
| Barrels and potions | A barrel breaks in two hits, from anyone, and drops a potion; walk over it to heal 25. The melee's arenas have a few | |
| Small fry kinds | The fast one is weak and quick. The shielded one blocks from the front until two heavies break its shield, and winds up a shield bash (a red mark over its head) that breaks your guard: dodge it. The thrower keeps back and throws rocks | |
| Start over with everyone who joined (after going down, or any time) | R | |

## Contributing

1. Pick an issue on the project board, or open one from a template.
2. Work on a branch named `<type>/<issue number>-<short-name>`.
3. Open a pull request that says `Closes #<issue number>`. Ben reviews and merges.

## Licence

Not chosen yet: the team is deciding between MIT and GPL. Until a `LICENSE` file is added, the code is public but not legally open source.
