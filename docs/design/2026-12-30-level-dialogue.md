# An intro dialogue and a victory line in the level

**Date:** 2026-12-30. **Issue:** #176. **Status: proposed.** Written by Ben's Claude from Ben's request and his picks. Nothing is built. It puts story text in the slice, which the plan of 2026-12-30 (#149) left out, and the bible has "story written by the team" as decided: the lines below are **drafts**, for the team to rewrite.

## Why

Ben, 2026-12-30: "let's add a quick intro scene with dialogues and portraits in the vertical slice (player portraits go left of their text box, while npcs go right) just a short setting dialogue between Jeanne and a few random enemies for now, and a victory line teasing the next stage".

## Goals

- The level opens with a reason to fight: where this is, who she is, who they are.
- The clear points at what comes next.
- The team can rewrite every line without touching code.

**Not in this change:** choices, branching, a voice, text that types itself out, dialogue in the middle of a fight, the boss fight or the sandbox.

**Would make it a failure:** a dialogue that cannot be skipped; a fight that plays differently because of it (a replay that no longer matches); having to sit through it again after every R.

## Approaches

Two were put to Ben; he picked the first.

1. **Over the level (picked).** The level opens on the camp with Jeanne and a few enemies standing there; the boxes show over it.
2. **Its own screen** between the select and the level. Simpler to build, but the level then starts cold.

## The design

```
 (the camp: Jeanne on the left, three soldiers standing a few steps away)

 +----------+----------------------------------------------+
 | Jeanne's | JEANNE                                       |
 | portrait | Jeanne. Of Domrémy. You are camped on my     |
 |          | father's field.                    J: next   |
 +----------+----------------------------------------------+

 +----------------------------------------------+----------+
 | SERGEANT                                     | his      |
 | Halt. This camp is the King of England's.    | portrait |
 | Name yourself.                     J: next   |          |
 +----------------------------------------------+----------+
```

- **The box** sits at the bottom of the screen, one line at a time. A player's portrait is at the left of the box, an NPC's at the right, each 256 by 256, with the speaker's name over the text.
- **Next line:** any player's light or jump button (J, Space, the pad's buttons), or Enter. **Skip all:** Esc. The box says so.
- **The fight waits.** Nothing ticks while a box shows, as under the pause menu, so the dialogue is no part of the fight: a replay records and plays the same ticks with or without it, and a replay being played back shows no dialogue.
- **Three men stand there.** The level's data names who greets her: a shielded axe man, a plain footsoldier and a knife man, a few steps in front of Jeanne. They are real enemies of the level from its first tick, in every run, and fight when the dialogue ends as the first wave walks in. That makes the level 46 enemies, not 43 (Claude's call; the other way is to take them out of the first wave).
- **Shown once.** The intro plays when the level is entered from the select. After R the three men are there and nobody speaks.
- **The victory line** shows on the clear, over LEVEL CLEAR; the results come when it is dismissed.
- **Only the level** has dialogue. The boss fight and the sandbox have none.

### The data

- `data/dialogues/<id>.tres`, a `Dialogue`: two lists side by side, who speaks and what they say, as a wave's kinds and counts are. A writer changes the text in that file, or in Godot's inspector.
- A speaker is a character (`CharacterData`, from #175): Jeanne, and three that cannot be played (name, portrait, and the kind of enemy that stands there).
- The level's data says which dialogue opens it and which closes it.

### The lines: a draft, by Claude at Ben's request

Tone 3 to 5 of 10, as decided. They say nothing of Rouen or of how she got here: the bible's story (proposed) has Jeanne a prisoner there, and that is the team's to settle.

Intro, `data/dialogues/camp_intro.tres`:

1. **Sergeant:** Halt. This camp is the King of England's. Name yourself.
2. **Jeanne:** Jeanne. Of Domrémy. You are camped on my father's field.
3. **Knife man:** A girl in plate. Whose tent did you rob for it?
4. **Jeanne:** I asked for it nicely. I will ask you the same way: leave.
5. **Soldier:** There are forty of us, lass.
6. **Jeanne:** Then I will be home late.

Victory, `data/dialogues/camp_clear.tres`:

1. **Jeanne:** That smoke is rising from the village. Domrémy first, then.

The speakers' names (Sergeant, Soldier, Knife man) are drafts too.

## Art

Three portraits, head and shoulders, 256 by 256, facing **left** (they are drawn on the right and nothing is mirrored), generated with PixelLab and styled on each man's still: the axe man, the brown hood, the knife man. Two candidates each, about 10 generations a picture; Ben picks. With Jeanne's (#175) that is about 80 generations of the 10,338 left, inside the 60 to 100 Ben agreed to. Files in `assets/ui/portraits/`.

## Tests, written first

- A level with an intro holds the fight while a box shows, and the first tick comes when the last line is dismissed; Esc dismisses them all.
- A player's line has its portrait on the left, an NPC's on the right.
- The three men stand where the level's data says, from the first tick, with and without the dialogue shown.
- R shows no dialogue. The boss fight and the sandbox show none.
- The victory line shows on the clear, and the results after it.
- A run recorded with the dialogue shown plays back to the same state.
- The level's tests and the run log's count the three men (46 enemies; the first wave is still 8 plain and 2 fast).

## Left to the builder

The box's look and numbers; where exactly the three men stand; how the stage holds the fight, as long as nothing ticks.
