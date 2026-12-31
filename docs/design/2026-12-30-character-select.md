# A character select: six portraits, Jeanne's lit

**Date:** 2026-12-30. **Issue:** #175. **Status: proposed.** Written by Ben's Claude from Ben's request. Built the same day: see "As built" at the end. Who the three characters are is **open** in the game bible; this decides nothing about them.

## Why

Ben, 2026-12-30: "let's remove the debug character select, it's useless right now, let's replace with a selector grid of portraits where only Jeanne's portrait isn't blacked out (start with 6 portraits)".

Today the menu goes to a debug screen that lists every skin folder on the machine (issue #104), then to the level. A player sees a list of folder names.

## Goals

- Between the menu and the level, a screen that looks like a game's character select: six portraits, one of them playable.
- The first place the game shows who Jeanne is, by her face and her name.

**Not in this change:** a second character; a pick per player in co-op; a choice of skin or weapon; names or silhouettes that tell who the other five are.

**Would make it a failure:** a player who cannot tell which portrait can be picked; a grid that suggests the enemies are playable.

## Approaches

1. **A new screen in the game's path, the debug screen kept as a tool (picked by Claude: Ben handed over the how).** The skin screen is still how Jeanne's versions are compared (#104), so it stays, run by hand, off the menu's path.
2. **Rebuild the debug screen into the grid.** One screen fewer, but the comparing of skins goes with it.
3. **The grid inside the menu.** No new screen, but the menu's three choices and six portraits crowd each other.

## The design

```
                     CHOOSE YOUR FIGHTER

        +--------+   +--------+   +--------+
        | Jeanne |   | ██████ |   | ██████ |
        | (lit)  |   | ██████ |   | ██████ |
        +--------+   +--------+   +--------+
        +--------+   +--------+   +--------+
        | ██████ |   | ██████ |   | ██████ |
        | ██████ |   | ██████ |   | ██████ |
        +--------+   +--------+   +--------+

                          Jeanne
          Enter or J: fight        Esc: back to the menu
```

- **The path:** menu, then the grid, then the level. Always, whatever skins the machine has.
- **The grid:** three by two. Each cell is a 256 by 256 portrait in a frame, at the sprites' own pixel size (nothing is scaled). The cursor's cell has a bright frame.
- **Jeanne** is the first cell, lit, with her name under the grid when the cursor is on her.
- **The other five** are the same black bust on a dark panel, with no name: "???" under the grid. The cursor moves onto them; confirming there does nothing but a short shake of the cell.
- **Keys**, read as the menu reads its own: arrows or WASD move, Enter, Space or J confirm, Esc goes back to the menu. Like the menu, it does not read a pad yet: that is one fault for both, noted, not fixed here.
- **Co-op:** player 1 picks. Players 2 and 3 still join in the level as Jeanne, tinted, as today.
- **A character is data:** `data/characters/<id>.tres` (a `CharacterData`: id, name, portrait, the skin's folder, whether it can be played). The grid shows the playable ones first and fills the six cells with the black bust. The dialogue (#176) uses the same data for who speaks.
- **The debug skin screen** leaves the menu's path. It still runs by hand (`scripts/run.sh res://scenes/tools/skin_select/skin_select.tscn`) and still starts a fight in the skin it shows. A build with a skin beside the game still uses it.

## Art

- **Jeanne's portrait:** head and shoulders, three-quarter view facing right, 256 by 256, generated with PixelLab and styled on her still so it matches the auburn version. Two candidates, about 10 generations each; Ben picks.
- **The black bust** is made by the team (a script fills a plain head-and-shoulders shape): no generation.
- Files: `assets/ui/portraits/jeanne_portrait.png`, `assets/ui/portraits/unknown_portrait.png`.

## Tests, written first

- The menu's start goes to the grid, whether or not skins are found.
- Six cells; the first is Jeanne's, lit; the other five are not.
- The cursor moves through all six and wraps; confirming on Jeanne starts the level in her skin; confirming on a black cell starts nothing.
- Esc goes back to the menu.
- A run started through the grid is still logged (#172).

## Left to the builder

The frame's look, the shake, the scene's layout numbers.

## As built (2026-12-30)

- `scenes/main/character_select/` is the screen, `systems/characters/character_data.gd` the data's class, `data/characters/jeanne.tres` the one fighter. The grid's fighters are the screen's `ROSTER` list, in the order of their cells.
- Picking Jeanne sets the skin every player wears (`PocStage.skin_choice`) and says the level tells its story (`PocStage.story`, issue #176).
- The black bust is drawn by `tools/art/unknown_portrait.py`, with a thin lighter rim so it reads on the dark panel.
- **Jeanne's portrait took four rounds** (Ben, 2026-12-30). Of the first two candidates (`jeanne_a_edit`, an edit of her still, and `jeanne_b_styled`, a new picture styled on the approved reference) he liked A's face and B's armour: "We need a mix of both ideally." The generator edits one picture at a time (two images are refused), so `tools/art/portrait_mix.py` sets A's head on B's armour pixel for pixel; he found that the head and neck did not line up, and one more edit repaired the join (`jeanne_f_e_neck_repaired`). He picked that one, F. Eight Jeanne candidates in `art/jobs/portraits.json`, six generated at 10 generations each (one call refused, not charged).
- The menu always goes to the grid. The debug skin screen is run by hand, `scripts/run.sh res://scenes/tools/skin_select/skin_select.tscn`, and starts **the level** in the skin it shows, without its dialogue. That is the one way left to play the level in another skin from source: the grid always sets Jeanne's, so `--skin=` through the menu no longer has an effect. A built game still uses a skin beside it.
- The boss fight and the sandbox pass through the grid too, as they passed through the skin screen.
- Tests: `tests/character_select_test.gd`.
- Not tried: Windows and Linux.
- **A pad drives the grid since 2026-12-31** (issue #181, proposed; from a first playtest on Windows, "Main menu doesn't support controllers, it only works in game"). The grid and the main menu read their keys through `MenuInput` (`systems/input/menu_input.gd`), which reads a pad's press as the key that does the same thing: the d-pad or the left stick as the arrows, A or Start as Enter, B as Esc. The stick presses once when it reaches an end (0.6), and again only after it came back to rest (0.3) or was thrown straight to the other end; a screen opened with the stick still pushed starts from where the stick is, so letting it go presses nothing. Any pad counts: a menu has no player yet, and player 1 still picks for everyone. Around a fight the stage reads two more buttons, on any pad: Start is the pause menu's Tab, or R on an end screen, and Back is M. Each screen names the pad's button beside its key. `tests/pad_in_menus_test.gd` checks it with made-up pad events; nobody has held a real pad on it yet.
