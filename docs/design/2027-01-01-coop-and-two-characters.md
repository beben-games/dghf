# Co-op for three over Parsec, with two prototype characters

**Date:** 2027-01-01. **Issues:** #236 to #241, one for each piece under "The pieces". Ben approved this note on 2027-01-01 as what to build for the weekend. **From:** a brainstorm with Ben on 2027-01-01 (the two characters in the morning, this note's scope at midday).

**Status: proposed.** Nothing here is decided. Who the three characters are is **Open** in the game bible (#33, #98) and the team's to decide; the two characters below are prototypes built so that Ben, T and E can play them and bring a view to the meeting. Every number is a starting point to tune by playing.

## Why

Ben, 2027-01-01: "Let's start on coop. Ideally we want it testable for this weekend, and with the two new characters." The weekend is the playtest of 2027-01-02 and 03. Asked how T and E will play: "all three of us, on parsec". So one machine runs the game (Ben's Windows PC, with the Windows zip), and T's and E's pads reach it through Parsec as extra controllers.

The trio as Ben described it that morning: Jeanne holds the pile; a caster blasts it; a fast third "picks off the other enemies on other lanes, or the enemy casters/throwers which may not be in range of the big aoe blasts". His yardstick: "Alone against 15, each character should be able to trivially wipe them. The trio synergies become necessary when the packs are bigger."

## Goals

- Three people on one machine, each on their own device, each as a different character, play the camp level to its results screen.
- The caster and the fast one each play differently enough from Jeanne that T and E can say whether the trio's roles work.
- Each of the three, alone in the sandbox against 15 mixed small fry, wins without trouble (Ben's yardstick, checked by playing).
- A player who goes down can come back without a restart.

## Not this weekend

- Art for the two characters, their names, designs or backstory. They are the plain figure in their own colour.
- Kinds of damage and resistances, stats and levels, life drain, enemy casters. All from the same brainstorm, all later.
- Co-op in the boss fight, which stays one player.
- Online play of our own. Parsec carries it.
- Changes to Jeanne's kit or to the level's numbers for one player.

## What would make it a failure

- A solo run that plays differently from today's: the three kept replays must match without being blessed.
- A prototype presented as the decided roster, in the game, the doc or the build notes.
- Private placeholder art in a build.
- A crowd that drops frames with three players and their spells on screen.

## Constraints

- The fight is deterministic and replays must hold: anything new that changes a fight is part of the state hash, and a replay records what it needs to play back (each player's character). The hash is one flat list, so a new value is added to it only when it differs from its default (a buff running, a raise under way, mana that refills): a solo run as Jeanne then hashes as today and the kept replays need no blessing. Claude's call.
- Moves are data played by one move player (decided, combat core). New abilities are fields on a move or a hit, not a script per character.
- Every input goes through a player index (`CLAUDE.md`).
- `main` must open and run after each piece; one issue and one pull request a piece.
- None of it can be tried over Parsec by Claude. Pads are simulated with made-up events in tests; the first real check is Ben's.

## Approaches

Ben handed the how to Claude; these are Claude's picks.

**How a device becomes a player.** Today pad n is player n + 1 and the keyboard is player 1 with pad 1 (`InputSource.Device._register`).

- *Picked: a source per device, seated in the order they press.* A `Device` source reads one device: the keyboard, or one pad by its id. The lobby watches every device nobody holds and gives the first that presses the lowest free player. Parsec's pad order stops mattering, and the keyboard is a seat of its own.
- *Keep the fixed map and move the keyboard to a seat of its own.* Less code, but a guest whose pad arrives as pad 1 still lands on a fixed seat, and a host with a pad of his own plugged in shifts everyone.
- *Rewrite the input map's devices when someone joins.* Works, but it is global state changed mid-game, and harder to test.

**What a character is.** Today the stage has one move list and one set of numbers for every player (`PocStage._player_moves`, `_add_player`).

- *Picked: a character is data.* `CharacterData` gains a move list and the fighter's numbers; the stage builds each fighter from its player's character. What the two kits need that no move can say today becomes a field on `Move`, `HitBox` or `Fighter`. It follows the decided combat core, and the move preview tool, which today lists only `data/moves/poc/` and builds a default fighter, is changed in piece 2 to list a character's moves and build its fighter from the character, so T and E can tune the new moves.
- *A script per character* (a `Caster` that extends `Fighter`). Quicker for one odd rule, but it goes against moves as data, and T and E could not tune it with the tool.

**Where a player picks.**

- *Picked: the select screen is the lobby.* A press there joins and gives a cursor; the fight starts when everyone who joined has picked. A press during a fight still joins, as the first character nobody plays.
- *A picker over the joiner's head in the fight.* Keeps everything drop-in, but it is a new piece of interface for a case the weekend does not have.

## Co-op

### Joining

- On the select screen, nobody is seated until they press, and the screen says "Press any button to join". Any button on a device, the keyboard or a pad, takes the next free seat (1, 2, then 3), with a cursor in its player's colour and its tag. The joining press only joins, the first seat's too: so someone who chose on the menu with the keyboard and plays on a pad is one player, and nobody's first press of A starts the fight before the others have sat. With more than one player, a line names each seat's device.
- Each player moves their own cursor and confirms. Two players may pick the same character. Back (Esc, or B) takes a confirmed pick back, then leaves the seat; when the last player leaves, the menu returns.
- The fight starts when every seated player has confirmed, so everyone sits before the last one picks: someone who presses after the fight has started joins it as below, not as their pick. In the boss fight only the first device is seated, and its player holds the keyboard too, with the pad they sat with or the first one.
- During a fight in the level or the sandbox, a press on a device nobody holds joins as before, a step behind the first living player. Its character is the first in the roster's order that nobody plays, or Jeanne when all are taken. Nobody joins once the fight is over (today a pad pressed after everyone is down joins and starts the fight again: a bug, fixed here).
- A stage started without the select (a tool, a test, a replay) seats player 1 as today, on the keyboard and the first pad together, as Jeanne, so nothing that exists changes.
- A pad that connects later is watched from then on. There is still no leaving a fight.
- A pad that is gone from the machine (unplugged, or a guest Parsec dropped) leaves its player without a device: the fighter stands, and the next device that presses takes that player over, before anyone new joins. Of two players without a device, the lower number is taken first, so two guests who come back in the other order swap fighters.
- Seated players start side by side from the middle of the screen back, so whoever stands in front is where a lone player stands.
- The run's log names each player's one device and character. The lessons and the spell prompt show a player the keys or the pad's buttons, whichever they hold; a player who holds both is shown both.

### A player who is down

Claude's proposal; Ben said yes to it as a starting point.

- A downed player lies where they fell. An ally standing within 150 pixels in the same lane (90 as first written: a blocked hit pushes the blocker back, and an ally guarding with the downed between them and the crowd slid out of reach before the hold was done) who holds guard for 120 ticks (2 seconds) raises them: they get up with 30% of their health, and nothing can hit them until they are on their feet.
- The hold starts over if the ally lets go, moves off, or is hit (a blocked hit does not count as being hit). So Jeanne, whose guard taunts, raises someone while holding the crowd; the others need a clear moment.
- The caster's heal raises any downed ally it reaches at once, with the heal's amount as their health.
- Shown: a ring that fills over the downed player, and "Hold guard" over them while a living ally stands in reach and is not holding it.
- When an arena is cleared, every downed player gets up where they lie, with 30% of their health. Without it a player left down in the first arena could never be reached again: the camera follows the living, and the next arena's wall shuts the way back. Claude's call, added after a read of the camera's code.
- The run ends when everyone is down, as today. The log has a line for each raise.

### Waves

- A wave holds 1.5 times its enemies when two players are in the fight and twice when three, each kind's count rounded to the nearest whole, counted when the wave is sent. Players who are down still count; a player who joins later counts from the next wave.
- With three players the largest wave is 40. With the four left from the wave before that is 44, under the pool of 48. A wave never asks for more than the pool has free.
- **Health too** (Ben, 2027-01-01, as the stack was merged: "We should have enemies hp and numbers scale up with number of players"; the factors are his Claude's, issue #249). A level's enemy, of a wave or waiting at its start, has 1.25 times its kind's health with two players in the fight and 1.5 times with three, rounded to the nearest whole, a half rounding up: the knife man 15, 19, 23; the stone thrower 20, 25, 30; the small fry 30, 38, 45; the shield man 40, 50, 60. Counted as the enemy appears, so one already up keeps what it has when a player joins. With the waves' sizes, the enemy health per player is 1, 0.94 and 1 times a lone player's; without it three players shared twice a lone player's, a third less each. The caster's blast (60) and the fast one's pierce (90) still kill every kind in one hit with three; the fast one's heavy (36) kills a small fry alone and no longer does with two. Not grown: the boss, the big dummies, the sandbox's own spawns, a wave that is a plain count.
- Attack tokens stay at three a player. Barrels and food do not change.
- One player: every wave and every enemy is as today.

## Characters

### What a character carries

`CharacterData` already has a name, a portrait, `playable` and a skin folder. It gains, directly or through a resource it names (the builder's call):

- its moves, in the order the fighter tries them;
- the fighter's numbers: health, mana, guard bar, whether its guard taunts, walk and run speed, the dash's numbers, ticks for a lane change, jump speed;
- the plain figure's colour, used when it has no skin.

Jeanne's file takes today's values, unchanged, and her moves stay in `data/moves/poc/`. The two new ones have theirs in `data/moves/caster/` and `data/moves/striker/`. "Caster" and "Striker" are working labels for the files and the select screen, not names.

Each player's fighter is built from their character. The figure is drawn in the character's colour, leaning to the player's colour when two players share a character; the tag and the bars stay in the player's colour. On the select the two show a plain bust in their colour with the working label, in the second and third cells. Only Jeanne's guard taunts from now on (today every player's does).

The level's intro is spoken by Jeanne whoever is picked. The lines are drafts and the weekend does not need more.

A replay records each player's character. The three kept replays name none and play as Jeanne.

### New things a move can say

Each is a field with a default that changes nothing for the moves that exist.

| What | Where | For |
|---|---|---|
| A hit that heals: it lands on its sender's own team, sender included, gives back its `damage` as health, stuns nobody, and raises the downed | `HitBox` | the heal |
| Mana that refills by itself, one point every so many ticks | `Fighter` | the caster |
| Several bursts from one move, each a step further along the lane than the last | `Move`, beside `projectile_count` and `projectile_interval` | the storm |
| A hit that lands on the nearest one, two or n targets only | `HitBox` | the fast one's strikes |
| A dash that passes: during its invincible ticks the fighter is no wall to the crowd, and each enemy crossed takes a hit once | `Fighter`, with the hit as a `HitBox` | the fast one's dash |
| A buff: for so many ticks the user's hits do more and the user walks, runs and dashes faster | `Move` starts it, `Fighter` keeps it | the fast one's super |

A spell cut out of its wind-up into another move already costs nothing (mana is taken as the spell leaves, #60), and a cancel window can already open on a whiff (`on_hit_only = false`), so the caster's way out of a cast needs no new rule.

### The caster

Ben's words: "Let's have the caster spells do much more damage than Jeanne"; slow and somewhat static; the heal "should be a separate spell, intentional", "a burst around the caster, reaches adjacent lanes so all lanes only when standing in the middle lane"; "the big blasts follow the heal's rule"; caught mid-cast, "a short-range blast that knocks them back". Unlike Jeanne's blast, the caster's spells reach enemies in the air. Everything else in the table is Claude's.

Numbers: health 70 (Jeanne 100), guard bar 60 (Jeanne 100), no taunt, walk 5.5 (Jeanne 7), run 9 (Jeanne 12), lane change 12 ticks (Jeanne 10), mana 100, refilling one point every 5 ticks (empty to full in about 8 seconds). Hits pay no mana. The caster starts a level with a full bar, where Jeanne starts at none: a bar that fills by itself would only make the caster wait 8 seconds (Claude's call).

| Input | Move | What it does |
|---|---|---|
| Light | bolt | A small shot along the lane: 8 damage, out on tick 9 of 26. Free. |
| Heavy | repel | A burst around the caster, out on tick 4 of 30: 6 damage and a hard push away, own lane and the lanes beside. Free. Starts out of the wind-up of any of the caster's spells, which drops that spell. |
| Special | blast | After 40 ticks, a burst centred 450 pixels ahead, a fifth wider than Jeanne's heavy blast: 60 damage (hers 30), launches, own lane and the lanes beside, in the air too. 35 mana. |
| Special + forward or back | storm | After 30 ticks, five bolts fall one every 8 ticks, the first 250 pixels ahead and each 170 further: 35 damage each, same lanes. 35 mana. |
| Special + down | heal | After 30 ticks, a burst around the caster, same lanes: 35 health to every ally it reaches and to the caster, and it raises the downed. 50 mana. |
| Fireball motion twice, then heavy | tempest | The super: twelve bolts across the width of the screen, 50 damage each, same lanes. 100 mana. |

No air attack and no running attack yet. The caster's spells are on Special only, with no motions but the super's.

### The fast one

Ben's words: "fast and nimble"; "would dash through packs and back, taking them off one by one while bouncing from one side to the other"; "a super that self-buffs and increases their damage and speed and maybe even giving them a life drain in higher levels, turning them into a boss killer with high physical melee damage"; "single target short range high damage spells too". The dash itself being the strike, the four-tick lane change and the rest of the table are Claude's.

Numbers: health 85, guard bar 80, no taunt, walk 9, run 15, lane change 4 ticks, a dash of 12 ticks (Jeanne 16), jump speed 34 (Jeanne 30), mana 100, paid by hits as Jeanne's is.

| Input | Move | What it does |
|---|---|---|
| Light, up to four times | string | Four quick short strikes, 7, 7, 7 and 12 damage, each hitting on tick 4 of 16. At most two targets each. |
| Heavy | strike | One hard blow on the nearest target: 36 damage, hitting on tick 9 of 26. A shield in front holds it. |
| Dash | pass | During the dash's invincible ticks the fast one goes through enemies, and each one crossed takes 12 damage and a short stun. A dash the other way can follow at once. |
| Dash, then light | running strike | One strike at the run's pace, 14 damage. |
| Light in the air | air strike | One strike down and forward, 12 damage. |
| Special | pierce | After 10 ticks, one blow on the nearest target in reach: 90 damage. It goes through a shield and breaks it. 30 mana. |
| Fireball motion twice, then heavy | frenzy | The super: for 480 ticks (8 seconds) hits do 1.6 times their damage and walking, running and dashing are 1.3 times as fast. The figure glows while it lasts. 100 mana. |

No Special with a direction yet.

Against a shield the game's rule is kept as it is: a shield (40) holds a hit from the front unless the hit does more damage than the shield has left, and then it breaks and the hit lands in full. So the string and the strike are held from the front and want a dash behind first, and the pierce is the fast one's shield breaker for 30 mana. Claude's call; a rule where a shield stops the pierce too would need a field of its own.

## The pieces

In this order, each cut from the one before, one issue and one pull request each. If Saturday runs short, the end of the list drops first.

1. **Any device joins as the next free player, and the keyboard is its own player** (#236). With the fix for joining after the fight is over.
2. **A character is its own moves and numbers, and each player picks on the select** (#237). No new character yet: the roster is Jeanne, and two players both pick her. The replay records characters. The move preview tool lists a character's moves.
3. **The caster prototype** (#238).
4. **The fast one prototype** (#239).
5. **A downed player can be raised** (#240).
6. **Waves grow with the number of players** (#241).

Then, on Ben's word: a seventh build in the shared folder, and lines in the Google Doc on how to join over Parsec and what to try with each character.

## Changed while building

Each is his Claude's call, made on 2027-01-01 from a test, a measure or the review of the whole; none is judged in play.

- **The raise reaches 150 pixels** (90 above, as first written): measured inside a crowd, 1 raise in 12 tries at 90 with the downed between the ally and the crowd, 9 in 12 at 150.
- **The select seats on the first press and picks on the next**, and **a lost device's player is taken over by the next device**: see Joining, rewritten.
- **The fast one's dash hits the crowd only.** The boss and the big dummies were never held at a player, and a hit with its stun on every pass never let the boss act. Its speed is 32 with invincible ticks to 9, so one dash crosses three small fry, about 300 pixels; the dash's hit does not freeze it and skips barrels.
- **The fast one's pierce comes out on Special wherever the stick is**, and also on the fireball motion with light, so the spell prompt shows it. **Its frenzy cannot be hit for its 20 ticks.** Its running and air strikes hit everyone in reach; only the string, the heavy and the pierce count their targets.
- **The caster's tempest marches forward from the caster**, twelve bolts 160 pixels apart from 80 ahead, not spread over the screen's width. The storm's and the tempest's bolts push little (3 and 6), so a bolt does not throw its target into the next one. Its bursts cannot be blocked, as Jeanne's blasts cannot; the bolt can. A heal also reaches an ally on the floor or in a dash, and saves one who is falling with no health left.
- **The run lesson** is learnt with any attack from a run and not shown to a character with none.
- **A wave's counts are rounded per kind**, so the level's six waves at 1.5 are 15, 19, 20, 23, 21 and 31.

## Solo and Co-op on the menu

Added on 2027-01-01, at night, after the two characters had sheets (issue #261). Ben: "Let's create a different menu for coop. I don't want solo testers to play something other than Jeanne, the other characters need more polishing." Proposed, like the rest.

- The menu opens on Solo and Co-op, and the one picked lists what it can start. Co-op lists the level and the sandbox: the boss fight seats one.
- **Solo** is one player as Jeanne. The select still shows, because it is where the player sits on the device they play with, with one seat and only Jeanne lit. Nobody joins the fight. A pad that is lost and comes back is still taken back.
- **Co-op** is everything under Joining above, unchanged.
- *Asked: should a co-op game need two seated players to start?* Ben: "One can start it". So a tester alone can still reach the caster and the fast one through Co-op, where the menu says they are prototypes; the split steers, it does not lock. It is also how Ben plays the two alone.
- His Claude's calls: Solo is the line selected when the game opens; back from a game the menu is on the party last played; a replay plays the joins it recorded whatever the menu last asked for; a stage started without the menu lets devices join as before.

## Left to the builder

- Names of fields and files, and whether a character's numbers sit on `CharacterData` or on a resource of their own.
- The two figure colours: neither one of the three player colours nor the red of an enemy's tell.
- Hit boxes, stun, knockback, recovery and cancel windows of every new move, starting from Jeanne's nearest move. The tables give what Ben or this note cares about; the rest is tuned in the move preview tool.
- How the ring, the buff's glow and the select's cursors are drawn.
- The tests for each piece, in the repository's way: a script in `tests/` per piece, pads as made-up events, the kept replays unblessed, and the stage's drawing bench with three players and 48 enemies before the caster is called done.

## To judge in play

- Whether each of the three, alone, clears 15 without trouble, and what the caster needs if not.
- Whether 2 seconds of held guard is a rescue or a death sentence for the one who tries it.
- Whether waves at 1.5 and 2 times, and health at 1.25 and 1.5 times, are enough for T and E, who are strong players, and whether a kill that takes one hit more feels worse than a bigger pack does.
- Whether one blast at 60 makes Jeanne's spells feel pointless beside the caster.
- Whether the pass through a pack reads on a plain figure.
- Whether the fast one should break shields from the front with the pierce, or always have to get behind.
- Whether getting up when an arena clears makes going down too cheap.

## For the meeting

- The trio's roles as played (#33, #98). This note proposes, and the prototypes are for reacting to.
- Co-op rules the team has not discussed: a raise by held guard, waves that grow, the same character twice.
- Solo and Co-op as two entries of the menu, a player alone as Jeanne only, and when the caster and the fast one are polished enough to be lit in Solo.
- The bible's Milestone 3 (three characters and co-op) is being started before the meeting has settled the characters.
