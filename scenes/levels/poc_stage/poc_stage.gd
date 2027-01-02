class_name PocStage
extends Node2D
## The sandbox stage (issues #17, #9, #48, #54, #58, #59): one to three
## players on a 1080p stage with three lanes, against the big dummy (the boss
## fight) or waves of small fry in arenas along a stage several screens wide
## (the melee), under a camera that follows them all. It tests positions that
## are still proposed. Nothing here is a decision.
##
## The Player node is in the scene, so its values can be tuned in the editor's
## inspector; players 2 and 3 are made from the same script when their pad
## joins (docs/design/2026-10-17-local-coop.md, proposed).
##
## This scene owns the clock: everything is ticked from _physics_process, in a
## fixed order, 60 times a second. A test calls tick() itself.

enum Mode { BOSS_FIGHT, MELEE, SANDBOX }

## Which fight the menu picked. The menu sets it before changing scene.
static var mode: Mode = Mode.BOSS_FIGHT
## The skin the debug select screen picked (issue #104): a folder, NO_SKIN for
## the plain figure, or "" when nothing was picked and the usual skin is used.
static var skin_choice: String = ""
const NO_SKIN: String = "none"
## Whether a run writes its log and is added to the profile (issue #172): the menu says so
## when it starts one. A stage that a test, a capture or a bench starts writes nothing, and
## neither does a replay being played back.
static var log_runs: bool = false
## Where the logs and the profile go: the player's folder, or a test's own.
static var log_folder: String = RunLog.folder()
static var profile_path: String = Profile.PATH
## A level entered from the character select has its story (issue #176): its intro before the
## first tick, its victory line at the clear. A stage made any other way says nothing.
static var story: bool = false
## A game started from the menu's Solo (issue #261): one player, and nobody joins the fight.
## A stage made any other way, and a co-op game, lets a device join as before (issue #236).
static var solo: bool = false

const SCREEN := Vector2(1920.0, 1080.0)
## The melee and the sandbox are this wide; the boss fight stays one screen
## (docs/design/2026-10-17-camera-and-scrolling-stage.md, proposed).
const STAGE_WIDTH: float = SCREEN.x * 3.0
## The melee is the first level (issue #62): arenas of waves as data.
const MELEE_LEVEL: Level = preload("res://data/levels/melee.tres")
## A wave comes in from this far past the view's edges.
const SPAWN_GAP: float = 100.0
## How many times its enemies a level's wave holds with one, two and three players in the
## fight, each kind rounded to the nearest whole (issue #241). Starting values.
const WAVE_FACTORS: Array[float] = [1.0, 1.5, 2.0]
## How much health a level's enemy has for one, two and three players in the fight, of its
## kind's own (issue #249). With the waves' sizes, each player has about a lone player's share
## of health to get through: 1, 0.94 and 1 times. Starting values.
const HEALTH_FACTORS: Array[float] = [1.0, 1.25, 1.5]
const MENU: String = "res://scenes/main/main.tscn"
## The kinds of small fry (issue #61) and how a wave mixes them: every sixth from the second is
## fast, every sixth from the fourth shielded, every eighth from the seventh a thrower.
const KIND_FAST: CrowdKind = preload("res://data/enemies/fast.tres")
const KIND_SHIELDED: CrowdKind = preload("res://data/enemies/shielded.tres")
const KIND_THROWER: CrowdKind = preload("res://data/enemies/thrower.tres")
## The lane lines of the plain ground. Over the road's art the ruts mark the lanes instead.
const LANE_LINE := Color(0.42, 0.385, 0.34)
## The front lane's screen y. The other two sit above it, `spacing` apart.
const FRONT_LANE_Y: float = 1000.0
## Ways of showing depth to try, cycled with F2 (issue #17: T and E asked for a lower camera and
## more overlap between lanes, and Ben for fighters that get smaller further back rather than higher).
## `spacing` is the distance between lanes in pixels; `scales` is the size of a fighter in each lane,
## back to front, with the middle lane at full size.
const PRESETS: Array[Dictionary] = [
	{"spacing": 120.0, "scales": [1.0, 1.0, 1.0]},
	{"spacing": 70.0, "scales": [0.88, 1.0, 1.12]},
	{"spacing": 50.0, "scales": [0.8, 1.0, 1.2]},
	{"spacing": 35.0, "scales": [0.72, 1.0, 1.28]},
]
const MARGIN: float = 120.0
## What is written over a player hit out of a spell before it left her hand.
const SPELL_CUT: String = "Interrupted"
## The prompt over a player's head: how far over her feet it sits at full size, how much
## higher when she wears a tag (the tag's letters reach 344 over her feet), and its layer,
## over every body and effect.
const HEAD_PROMPT_OVER: float = 262.0
const HEAD_PROMPT_TAG: float = 92.0
const HEAD_PROMPT_Z: int = 20
## The effect of a guard that taunts (issue #63), in assets/vfx: a pull of light into her
## shield, drawn in front of her, and a fleur-de-lys over each enemy the taunt has caught.
## Ben, 2026-12-31, of his two picks for the pull: "Let's do P1 with the lys flowers on the
## enemies".
const TAUNT_EFFECT: StringName = &"jeanne_taunt_pull"
const TAUNT_MARK: StringName = &"jeanne_taunt_mark"
## Where her shield is in her guard, from her feet, facing right: the effect's anchor goes
## there. It belongs in the skin's data once a second character guards.
const TAUNT_AT: Vector2 = Vector2(110.0, -146.0)
## Co-op (issue #59): how many may play, their colours, and where they stand.
const MAX_PLAYERS: int = 3
const PLAYER_COLORS: Array[Color] = [Color(0.35, 0.55, 0.85), Color(0.35, 0.75, 0.4), Color(0.9, 0.75, 0.3)]
## How far a skin is tinted toward the player's colour. Player 1's skin is left as drawn.
const SKIN_TINT: float = 0.45
## A joining player appears this far behind the first living player.
const JOIN_GAP: float = 160.0
## After R, the players stand this far apart around the middle of the screen.
const START_GAP: float = 220.0
## The mana bar's colours (issue #60): filling, full, and just short of a heavy spell.
const MANA_COLOR := Color(0.3, 0.55, 1.0)
const MANA_FULL_COLOR := Color(0.7, 0.85, 1.0)
const MANA_SHORT_COLOR := Color(0.9, 0.35, 0.3)
## The guard bar (issue #72): its size, the tank preset's (F8), and its colours above and below the floor.
const GUARD_BAR: int = 100
const TANK_GUARD: int = 300
const GUARD_COLOR := Color(0.92, 0.9, 0.82)
const GUARD_LOW_COLOR := Color(0.9, 0.4, 0.3)
## The player's skin when nothing else is picked: Jeanne with the auburn ponytail, the
## fleur-de-lys spear and its steel streak (Ben, 2026-12-20, issue #104). It is in the
## game's assets, so a built game has it too.
const DEFAULT_SKIN: String = "res://assets/sprites/jeanne/auburn_lys"
## A built game looks for a skin in this folder beside its executable before the default,
## so other art can be tried in a build without being packed into it.
const BUILD_SKIN: String = "skins/player"
const HELP: String = "Tab or (Start): pause menu, with every control and key"
const JOIN_HELP: String = "        Any button on another pad, or on the keyboard, joins, up to 3 players"
const PAUSE_HELP: String = """PAUSED        Tab, Esc or (Start): back to the fight        M or (Back): main menu

Move: A, D or the stick       Jump: W, Space or (A); a direction held steers it       Crouch: S         Change lane: Q, E or the shoulders
Light attack: J or (X)          Heavy attack, a launcher: L or (Y)          Both work in a jump
Guard: hold K or (B)            Dash: Shift or the right trigger with a direction, held to keep running; alone, a step back
A landed hit frees you: after a swing connects, anything can follow at once. A miss commits you to the swing.
J or L while dashing is a running attack, and a jump out of a run keeps its speed.
Strings: light, light, light ends in a strike behind you and in front that floors both sides; only a dash, a hop, a jump or a spell follows it.
Light, light, heavy launches. A direction held since before a hit does not walk you off a string: press it after the hit to walk away.
Spells, light and free, on Special (the I key, or the left trigger): alone the fireball, with forward or back the missiles, with down the blast around you
The heavy version, bigger, harder, launching and clearing, 30 mana: the spell's motion, then Special or L. With J the motion gives the light one
Fireball: down, down-forward, forward        Missiles, homing across lanes: forward, then down-forward        Blast around you, your lane and the lanes beside it: tap down twice
Super fireball: the fireball motion twice, then Special or L: huge, sweeps every lane in front of you, goes through everyone
Mana: hits fill the blue bar; light, light, heavy pays one heavy spell. Light specials are free; heavy ones cost 30 and the super all of it.
A heavy you can't pay for comes out as its light version, and the bar flashes red. The level starts empty.
Guard: blocking drains the white bar by the hit's damage; hits you land refill it, and a quiet moment too, slowly.
At zero the guard breaks: the hit launches you. Below a quarter the guard can't be raised.
The knight is a tank: holding the guard taunts, and small fry nearby converge on your lane, a few dawdling, and pile on from their side.
Combo: J, J, L, then hold W to jump after the launch, then J and L in the air

F1: hitboxes and hurtboxes      F2: lane spacing and depth      F3: shade the back lanes      F12: the test readout
F4: the big dummies guard       F5: every enemy fights back, or stands still       F6: ten more small fry      R: start over
F7: refill mana      F8: a tank's guard bar for player 1, three times bigger      F9: mute      F10: save a replay of this session
O: open the folder of this game's logs. A run from the menu writes one: what happened in the fight, the frame rate, and this
machine's system, processor and graphics card. No name and nothing typed. It stays on this machine until you send it.
P: freeze the fight, or let it go      N: play one tick, with what you hold      H: show what the game read from each player, and for how many ticks
1: a small fry in front of you          2: a big dummy          3: a fast one          4: a shielded one          5: a thrower          6: a barrel
Barrels break in two hits and drop a bowl of gruel that heals 25: walk over it. The level's arenas have a few.
Small fry: the fast one is weak and quick. The shielded one blocks from the front until the shield breaks (two heavies),
and winds up a shield bash with a red mark over its head that breaks your guard: dodge it. Without his shield he blocks nothing,
and his overhead chop has no mark: guard it. The thrower keeps back and throws rocks."""
## The pause menu's last line, left out of a solo game (issue #261), where nobody joins.
const COOP_PAUSE_HELP: String = "\nCo-op (the level and the sandbox): any button on a second or third pad joins. The screen's edges hold the players together."

## The players in the fight, player 1 first, and a view each. Everyone is team 1.
var players: Array[Fighter] = []
## Who each player is, in the players' order (issue #237).
var characters: Array[CharacterData] = []
var views: Array[FighterView] = []
## The same players as bodies, shared with the crowd's director and the dummies' brains as their targets.
var _party: Array[Body] = []
## Where pads 2 and 3 wait to join. Ticked outside the boss fight.
var lobby: Lobby = Lobby.new()
## The device of each player, in the players' order, as the select left them (issue #236).
## Read once when the stage is made, then emptied. Empty: player 1 holds the keyboard and the
## first pad together, as every stage did before, and as a tool or a test still gets.
static var seat_devices: PackedInt32Array = PackedInt32Array()
## The character of each of those players (issue #237), beside their devices: the select's
## picks. Read once with them. A player it does not name is Jeanne.
static var seat_characters: Array[CharacterData] = []
## For a test: the devices there are and what each gives, in place of the real ones.
var device_sources: Dictionary[int, InputSource] = {}
## Which player holds each device, and the devices seen at rest since they were last free: one
## already held down or leaning when it is first seen joins nobody until it has come to rest.
var _device_player: Dictionary[int, int] = {}
var _device_rested: Dictionary[int, bool] = {}
## Each player's place: what reads their device, so another device can take it over. And the
## players whose only device is gone (a pad unplugged, a guest dropped by Parsec), lowest
## first: the next device that presses is theirs, before anyone new joins.
var _places: Dictionary[int, InputSource.Seat] = {}
var _lost: Array[int] = []
## The devices seen among those there are: only one that was there and no longer is, is gone.
var _was_present: Dictionary[int, bool] = {}
var _watched: Dictionary[int, InputSource] = {}
## The big dummies: full fighters of team 2, as many as the sandbox adds (one in the boss fight).
var _dummies: Array[Fighter] = []
var _dummy_views: Array[FighterView] = []
var _projectiles: Projectiles
var _sparks: HitSparks
## The one-shot effects, drawn over every fighter: the skins' own (issue #104) and the hits' impacts (issue #63).
var _effects: Effects
var _combat: Combat = Combat.new()
var camera: StageCamera
var _arenas: Arenas = Arenas.new()
var _label: Label
var _combo_label: Label
var _go_label: Label
var _shake: float = 0.0
var _tick: int = 0
## A replay for the next stage to play in place of the players (issue #120): set it before the
## scene starts, as the menu sets `mode`. The stage takes it and clears it. With `bless`, its
## checks are rewritten from the run.
static var replay: Replay
static var bless: bool = false
static var _args_read: bool = false
## This stage's session: recorded as it goes, or played back. F10 saves it.
var session: ReplaySession
## The fight stopped on a tick without the pause menu over it (issue #122): P freezes and
## lets go, N plays one tick. Not part of a recording: a tick stepped is a tick like the others.
var frozen: bool = false
## The input history, hidden until H shows it.
var strip: InputStrip
## The stage's own random stream, seeded by the session so a replay draws the same.
var _rng := RandomNumberGenerator.new()
## The debug keys that change the fight. They are recorded with the session, and a replay
## presses them itself; the others only change what is shown.
const FIGHT_KEYS: Array[Key] = [KEY_F2, KEY_F4, KEY_F5, KEY_F6, KEY_F7, KEY_F8, KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_R]
## The preset the stage starts in: lanes 50 pixels apart with depth (Ben's pick, 2026-10-11). F2 cycles.
var _preset: int = 2  # index into PRESETS
var _shading: bool = false
## Whether the enemies, big and small alike, fight back or stand still (F5).
var _fighting: bool = false
## Whether the big dummies hold their guard (F4).
var _dummy_guards: bool = false
var crowd: CrowdDirector
## The camp drawn under the fight (issue #139).
var art: CampArt
## Barrels and potions (issue #64).
var props: Props
## The boss of the boss fight (issue #67), one of the big dummies, and its bar.
const BOSS: BossKind = preload("res://data/bosses/captain.tres")
var boss: Fighter
var _boss_bar: ColorRect
var _boss_back: ColorRect
var _boss_name: Label
var _boss_phase: ColorRect
## Ticks left of the intro banner at the start of a boss fight.
var _intro_ticks: int = 0
const INTRO_TICKS: int = 120
## A player's bars, full: what is left of each is this wide times its share.
const BAR_WIDTH: float = 396.0
## Where the first player's frame sits, under the line of help, and the step to the next player's.
const BARS_AT: Vector2 = Vector2(24.0, 60.0)
const BARS_STEP: float = 440.0
## A dark frame per player in the top corner (issue #62), holding its three bars: health, the
## tall one in the player's colour, then mana, then the guard. The tag is inside the health bar.
var bar_frames: Array[ColorRect] = []
var health_bars: Array[ColorRect] = []
var mana_bars: Array[ColorRect] = []
## Under each player's frame, how to spend the mana they have (issue #201).
var mana_prompts: Array[MotionPrompt] = []
## The same prompt over each player's head, in the world, until that player has cast that
## kind of spell once in this level: `_spells_cast` holds the words ("Spell", "Super") done.
var head_prompts: Array[MotionPrompt] = []
var _spells_cast: Array[Dictionary] = []
## The lessons over a head (issue #223): what the level teaches besides the spells, each until
## its player has done it once, or has been shown it for `LESSON_TICKS`. Done ones are kept in
## `_spells_cast` under their names; `_lessons` counts, for each player, the ticks each was
## shown and the ticks the guard has been held in one go.
const LESSON_GUARD: String = "Guard"
const LESSON_RUN: String = "Run"
const LESSONS: Array[String] = [LESSON_GUARD, LESSON_RUN]
## Ten seconds of a lesson on the screen, and it gives way: the spell's prompt shares its place.
const LESSON_TICKS: int = 600
## The guard held this long is the guard learnt: a third of a second, a press meant.
const GUARD_LEARNT_TICKS: int = 20
const GUARD_HELD: String = "held"
const THROWER: StringName = &"thrower"
## The finish (issue #224): the blow that fells an arena's last enemy is played slowly, one
## tick every `FINISH_EVERY` frames for `FINISH_FRAMES` frames (longer for the level's last),
## and shakes the screen harder. The ticks are the same ticks, played later: the fight, its
## hash and a replay do not know of it.
const FINISH_EVERY: int = 3
const FINISH_FRAMES: int = 54
const LEVEL_FINISH_FRAMES: int = 90
const FINISH_SHAKE: float = 22.0
## Whether a finish slows the game. Not in a headless run: a test steps the stage a call a tick.
var finish_slows: bool = DisplayServer.get_name() != "headless"
## The finishes seen since the level started.
var finishes: int = 0
var _finish_frames: int = 0
var _finish_shake: float = 0.0
## The warning at low health (issue #225): at or under three tenths of their health, a living
## player's bar and body pulse towards red, and a cue sounds as they drop under the line.
const LOW_HEALTH_TENTHS: int = 3
const LOW_HEALTH_COLOR := Color(1.0, 0.22, 0.18)
const LOW_HEALTH_CUE: StringName = &"low_health"
## How far the bar and the body go towards the red at the top of a pulse.
const LOW_HEALTH_BAR: float = 0.85
const LOW_HEALTH_BODY: float = 0.4
## Raising the downed (issue #240, proposed): a living ally within `RAISE_REACH` pixels in the
## same lane who holds the guard for `RAISE_TICKS` ticks in one go gets a downed player up with
## `RAISE_HEALTH_TENTHS` tenths of their health. The clear of an arena does the same for
## everyone who is down. Nobody is raised once the fight is over. The reach was 90 pixels as
## first written: a blocked hit pushes the blocker back, so an ally guarding with the downed
## between them and the crowd slid out of it (1 raise in 12 tries; 9 in 12 at 150, as many
## as with the downed behind them).
const RAISE_REACH: float = 150.0
const RAISE_TICKS: int = 120
const RAISE_HEALTH_TENTHS: int = 3
## What is said over a downed player while an ally stands in reach without holding the guard.
const RAISE_PROMPT: String = "Hold guard"
## The ticks each downed player's raise has been held for, by the player's number. Only the
## holds under way are kept: with none, the fight's state is what it was before there were any.
var _raise_ticks: Dictionary[int, int] = {}
## Each player's own colours, to pulse from, and whether they were low a tick ago.
var _bar_colors: Array[Color] = []
var _view_tints: Array[Color] = []
var _was_low: Array[bool] = []
var _lessons: Array[Dictionary] = []
## The way each player's running-attack lesson points: towards the thrower it is about.
var _lesson_way: Array[int] = []
var guard_bars: Array[ColorRect] = []
## Whether player 1 has the tank's guard bar (F8).
var _tank: bool = false
var _health_tags: Array[Label] = []
## The test readout: the first player's state, move, lane and position, the frame rate and what
## the enemies are told to do. Hidden in a level and the boss fight, shown in the sandbox; F12.
var readout_shown: bool = false
var _readout: Label
## The level's wave count, under the bars, while an arena is locked.
var _wave_label: Label
var _layer: CanvasLayer
## The big line in the middle: DOWN, or LEVEL CLEAR, and the results under it.
var _message: Label
var _results: Label
## The level's clock and the best combo seen, for the results (issue #62).
var _level_ticks: int = 0
var _best_combo: int = 0
var _pause_label: Label
## The log of the run being played, or null: nobody asked for one, or it could not be written.
var run_log: RunLog
var _log_told: bool = false
## What the log has been told of the level so far: the arena that locked, the arenas cleared,
## and for each player the move they were in and its frame, to see a new one start.
var _logged_arena: int = -1
var _logged_cleared: int = 0
var _moves_seen: Dictionary[Fighter, Array] = {}
## The folder the players' skin came from, for the log.
var _skin_folder: String = ""
var _pause_back: ColorRect
var _paused: bool = false
## The box the level's dialogue is read in. While it shows, nothing ticks.
var dialogue_box: DialogueBox
var _outro_told: bool = false
## After the last line, the fight waits for the button that dismissed it to be let go, so
## the first tick does not read it as an attack or a jump. The same for the key that confirmed
## on the character select. RELEASE_WAIT frames at most: a button that never comes up (a pad's,
## stuck) must not hold the fight for ever.
var _await_release: bool = false
var _awaited: int = 0
const RELEASE_WAIT: int = 30
## The run's log starts when the intro ends: a game left during the intro is no run.
var _run_waits: bool = false
## The buttons that give a dialogue's next line: any player's, read where a debug key is.
const DIALOGUE_BUTTONS: Array[int] = [Buttons.LIGHT, Buttons.JUMP]

## Player 1, the node in the scene. The readout and the debug keys speak of it.
@onready var _fighter: Fighter = $Player
## The moves of every character a player can be (issue #237: each character's own are in its
## file, tried in its order), for what the stage reads ahead of a fight.
func _roster_moves() -> Array[Move]:
	var moves: Array[Move] = []
	for character in Roster.ALL:
		for move in character.moves:
			if not moves.has(move):
				moves.append(move)
	return moves


var _skin: FighterSkin


func _ready() -> void:
	camera = StageCamera.new()
	add_child(camera)
	camera.make_current()
	art = CampArt.new()
	add_child(art)

	_projectiles = Projectiles.new()
	_projectiles.bounds = Vector2(0.0, SCREEN.x)
	_projectiles.z_index = 3
	add_child(_projectiles)
	# First of the stage's children: what it lays on the ground (issue #227) is at the height of
	# the stage's own ground and of the back lane, and so must come before every body, the
	# player of the scene included, to be drawn under them. The rest of it is drawn at 3, over all.
	move_child(_projectiles, 0)

	_sparks = HitSparks.new()
	_sparks.z_index = 3
	add_child(_sparks)

	_effects = Effects.new()
	_effects.z_index = 3
	add_child(_effects)

	_layer = CanvasLayer.new()
	add_child(_layer)

	_skin = _find_skin()
	# Player 1 is always in, on the device the select gave, or on the keyboard and the first
	# pad. The other players wait in the lobby for a device to press (issue #236).
	strip = InputStrip.new()
	strip.position = Vector2(24.0, 276.0)
	strip.visible = false
	_layer.add_child(strip)
	_begin_session()
	for device in Devices.connected():
		InputSource.Device.register(device)
	# Who is in from the first tick: the select's seats, or what a replay recorded; else one.
	var devices: PackedInt32Array = seat_devices
	var picks: Array[CharacterData] = seat_characters
	seat_devices = PackedInt32Array()
	seat_characters = []
	var seated: int = 1
	if session.playing:
		seated = session.replay.seated
	elif mode != Mode.BOSS_FIGHT:
		seated = clampi(devices.size(), 1, MAX_PLAYERS)
	session.replay.seated = seated
	for index in range(1, MAX_PLAYERS + 1):
		if index > seated:
			var place := InputSource.Seat.new()
			_places[index] = place
			lobby.add(index, session.source(index, place), place)
			continue
		var live := InputSource.Seat.new()
		live.sit(devices[index - 1] if index <= devices.size() else Devices.NONE, _seated_source(index, devices))
		_places[index] = live
		var character: CharacterData = picks[index - 1] if index <= picks.size() and picks[index - 1] != null else Roster.JEANNE
		# From the middle back: whoever stands in front is where a lone player stands, no
		# nearer to the men who wait at the level's start.
		var at_x: float = SCREEN.x / 2.0 - START_GAP * (seated - index)
		_add_player(PlayerInput.new(index, session.source(index, live)), _fighter if index == 1 else null, index, at_x, _start_lane(), character)

	props = Props.new()
	props.setup(lanes(), scales())
	add_child(props)

	add_child(Sounds.new())
	Sounds.music(true)

	crowd = CrowdDirector.new()
	crowd.projectiles = _projectiles
	crowd.setup(lanes(), scales(), _fighter.bounds)
	crowd.targets = _party
	crowd.taunt_mark = Vfx.sheet(TAUNT_MARK)  # over each body a taunt has caught (issue #63)
	add_child(crowd)
	_combat.fighters = [_fighter]
	_apply_mode()
	_combat.projectiles = _projectiles
	_combat.on_heal_downed = _heal_raises
	_combat.sparks = _sparks
	_combat.impacts = _effects  # a hit's art (issue #63); the sparks stay for what has none
	# Read now, not at the first cast: a large sheet alone takes longer than a frame to read.
	# The small fry's own moves name art too: the thrower's rock.
	var crowd_moves: Array[Move] = []
	for kind: CrowdKind in [KIND_FAST, KIND_SHIELDED, KIND_THROWER]:
		for move: Move in [kind.attack, kind.special]:
			if move != null:
				crowd_moves.append(move)
	Vfx.warm(Vfx.names_of(_roster_moves()) + Vfx.names_of(crowd_moves) + ([Combat.HIT_ART, Combat.BLOCK_ART, Combat.DEATH_ART, TAUNT_EFFECT, TAUNT_MARK] as Array[StringName]))

	var layer: CanvasLayer = _layer
	_label = Label.new()
	_label.position = Vector2(24.0, 16.0)
	_label.add_theme_font_size_override("font_size", 26)
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.add_theme_constant_override("outline_size", 8)
	layer.add_child(_label)
	_wave_label = Label.new()
	_wave_label.position = Vector2(BARS_AT.x, 124.0)
	_wave_label.add_theme_font_size_override("font_size", 26)
	_wave_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_wave_label.add_theme_constant_override("outline_size", 8)
	_wave_label.visible = false
	layer.add_child(_wave_label)
	_readout = Label.new()
	_readout.position = Vector2(BARS_AT.x, 164.0)
	_readout.add_theme_font_size_override("font_size", 26)
	_readout.add_theme_color_override("font_outline_color", Color.BLACK)
	_readout.add_theme_constant_override("outline_size", 8)
	readout_shown = mode == Mode.SANDBOX
	_readout.visible = readout_shown
	layer.add_child(_readout)
	_combo_label = Label.new()
	_combo_label.position = Vector2(SCREEN.x - 520.0, 180.0)
	_combo_label.add_theme_font_size_override("font_size", 96)
	_combo_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3))
	_combo_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_combo_label.add_theme_constant_override("outline_size", 16)
	layer.add_child(_combo_label)
	_message = Label.new()
	_message.position = Vector2(0.0, 400.0)
	_message.size.x = SCREEN.x
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message.add_theme_font_size_override("font_size", 72)
	_message.add_theme_color_override("font_outline_color", Color.BLACK)
	_message.add_theme_constant_override("outline_size", 14)
	_message.visible = false
	layer.add_child(_message)
	_results = Label.new()
	_results.position = Vector2(0.0, 500.0)
	_results.size.x = SCREEN.x
	_results.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_results.add_theme_font_size_override("font_size", 40)
	_results.add_theme_color_override("font_outline_color", Color.BLACK)
	_results.add_theme_constant_override("outline_size", 10)
	_results.visible = false
	layer.add_child(_results)
	_go_label = Label.new()
	_go_label.position = Vector2(SCREEN.x - 420.0, 440.0)
	_go_label.add_theme_font_size_override("font_size", 96)
	_go_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3))
	_go_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_go_label.add_theme_constant_override("outline_size", 16)
	_go_label.text = "GO  >>"
	_go_label.visible = false
	layer.add_child(_go_label)
	# The boss's bar, top centre, with its name and the second phase's mark (issue #67).
	_boss_back = ColorRect.new()
	_boss_back.position = Vector2(SCREEN.x / 2.0 - 400.0, 158.0)
	_boss_back.size = Vector2(800.0, 26.0)
	_boss_back.color = Color(0.1, 0.1, 0.12, 0.8)
	_boss_back.visible = false
	layer.add_child(_boss_back)
	_boss_bar = ColorRect.new()
	_boss_bar.position = Vector2(SCREEN.x / 2.0 - 398.0, 160.0)
	_boss_bar.size = Vector2(796.0, 22.0)
	_boss_bar.color = Color(0.8, 0.25, 0.25)
	_boss_bar.visible = false
	layer.add_child(_boss_bar)
	_boss_phase = ColorRect.new()
	_boss_phase.position = Vector2(SCREEN.x / 2.0 - 400.0 + 800.0 * BOSS.phase_two_at - 2.0, 154.0)
	_boss_phase.size = Vector2(4.0, 34.0)
	_boss_phase.color = Color(1.0, 0.9, 0.6)
	_boss_phase.visible = false
	layer.add_child(_boss_phase)
	_boss_name = Label.new()
	_boss_name.position = Vector2(SCREEN.x / 2.0 - 400.0, 116.0)
	_boss_name.size.x = 800.0
	_boss_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_name.add_theme_font_size_override("font_size", 32)
	_boss_name.add_theme_color_override("font_outline_color", Color.BLACK)
	_boss_name.add_theme_constant_override("outline_size", 10)
	_boss_name.visible = false
	layer.add_child(_boss_name)
	_pause_back = ColorRect.new()
	_pause_back.position = Vector2(80.0, 150.0)
	_pause_back.color = Color(0.05, 0.05, 0.07, 0.88)
	_pause_back.visible = false
	layer.add_child(_pause_back)
	_pause_label = Label.new()
	_pause_label.position = Vector2(120.0, 170.0)
	# Small enough for every line of the help to fit the screen (it had outgrown it), and the
	# backdrop takes the text's size, so a line added to the help is a line added to both.
	_pause_label.add_theme_font_size_override("font_size", 22)
	_pause_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_pause_label.add_theme_constant_override("outline_size", 8)
	_pause_label.text = PAUSE_HELP + ("" if solo else COOP_PAUSE_HELP)
	_pause_label.visible = false
	layer.add_child(_pause_label)
	_pause_back.size = Vector2(SCREEN.x - 160.0, _pause_label.get_minimum_size().y + 40.0)
	_combat.settled.connect(_log_hit)
	_combat.settled.connect(_mark_finish)
	props.picked_up.connect(_log_pickup)
	# Over everything else on the screen, the bars included.
	var talk_layer := CanvasLayer.new()
	talk_layer.layer = 5
	add_child(talk_layer)
	dialogue_box = DialogueBox.new()
	talk_layer.add_child(dialogue_box)
	dialogue_box.finished.connect(_dialogue_over)
	# Entered from the select, whose confirming key may still be down.
	_await_release = story and not session.playing
	if _has_story():
		dialogue_box.start(MELEE_LEVEL.intro)
	_run_waits = talking()
	if not _run_waits:
		_begin_run()


## A fighter for player `index`, driven by `input`, on `start_lane` at `start_x`:
## team 1 with full health and its character's moves and numbers (issue #237), a view in the
## player's colour, and a health bar. `fighter` is the scene's node for player 1, or null to
## make one. While a replay plays, the character is the one it recorded.
func _add_player(input: PlayerInput, fighter: Fighter, index: int, start_x: float, start_lane: int, character: CharacterData = null) -> Fighter:
	if fighter == null:
		fighter = Fighter.new()
		add_child(fighter)
	if session.playing:
		character = Roster.by_id(StringName(session.replay.characters.get(index, String(Roster.JEANNE.id))))
	elif character == null:
		character = Roster.JEANNE
	if not session.playing and character != Roster.JEANNE:
		session.replay.characters[index] = String(character.id)
	var color: Color = PLAYER_COLORS[(index - 1) % PLAYER_COLORS.size()]
	fighter.team = 1
	fighter.bounds = camera.player_bounds(MARGIN)
	character.apply(fighter)  # Jeanne is a tank (Ben, 2026-10-17): only her guard taunts
	if _tank and fighter == _fighter:
		fighter.max_guard = TANK_GUARD
	fighter.projectiles = _projectiles
	characters.append(character)
	fighter.setup(input, lanes(), start_lane, start_x)
	fighter.mana = _starting_mana(fighter, character)
	fighter.set_lanes(lanes(), scales())
	var view := FighterView.new()
	view.skin = _skin_of(character)
	view.effects = _effects
	if fighter.taunts:
		view.taunt_effect = Vfx.sheet(TAUNT_EFFECT)
		view.taunt_at = TAUNT_AT
	view.body_color = _figure_color(character, color)
	view.tag_color = color
	view.tint = Color.WHITE if index == 1 else Color.WHITE.lerp(color, SKIN_TINT)
	view.show_boxes = views[0].show_boxes if not views.is_empty() else false
	fighter.add_child(view)
	players.append(fighter)
	views.append(view)
	_bar_colors.append(color)
	_view_tints.append(view.tint)
	_was_low.append(false)
	_party.append(fighter)
	_add_health_bar(players.size() - 1, color)
	# With company, everyone wears a tag.
	for i in views.size():
		views[i].tag = "P%d" % players[i].input.player if players.size() > 1 else ""
	if run_log != null:
		_log_player(fighter)
	return fighter


## The plain figure's colour for `character` played by the player of `color`: the character's
## own, leaning to the player's when someone already plays the same one; the player's for a
## character that names none.
func _figure_color(character: CharacterData, color: Color) -> Color:
	if character.figure_color.a <= 0.0:
		return color
	var shared: bool = characters.count(character) > 1
	return character.figure_color.lerp(color, SKIN_TINT) if shared else character.figure_color


## Where the bar starts (issue #60, proposed): empty in the melee, since hits
## fill it; full in the boss fight and the sandbox, so motions can be tried at once. A
## character whose bar fills by itself starts full everywhere (issue #237).
func _starting_mana(fighter: Fighter, character: CharacterData) -> int:
	if character.starts_full:
		return fighter.max_mana
	return 0 if mode == Mode.MELEE else fighter.max_mana


## Player `slot`'s health bar (0 first), side by side at the top left, in `color`, with its tag,
## and its mana bar below.
func _add_health_bar(slot: int, color: Color) -> void:
	var left: float = BARS_AT.x + BARS_STEP * slot
	var top: float = BARS_AT.y
	var frame := ColorRect.new()
	frame.position = Vector2(left, top)
	frame.size = Vector2(BAR_WIDTH + 4.0, 60.0)
	frame.color = Color(0.1, 0.1, 0.12, 0.8)
	_layer.add_child(frame)
	bar_frames.append(frame)
	var bar := ColorRect.new()
	bar.position = Vector2(left + 2.0, top + 2.0)
	bar.size = Vector2(BAR_WIDTH, 24.0)
	bar.color = color
	_layer.add_child(bar)
	health_bars.append(bar)
	var mana_bar := ColorRect.new()
	mana_bar.position = Vector2(left + 2.0, top + 30.0)
	mana_bar.size = Vector2(BAR_WIDTH, 12.0)
	mana_bar.color = MANA_COLOR
	_layer.add_child(mana_bar)
	mana_bars.append(mana_bar)
	var guard_bar := ColorRect.new()
	guard_bar.position = Vector2(left + 2.0, top + 46.0)
	guard_bar.size = Vector2(BAR_WIDTH, 12.0)
	guard_bar.color = GUARD_COLOR
	_layer.add_child(guard_bar)
	guard_bars.append(guard_bar)
	var prompt := MotionPrompt.new()
	prompt.right_edge = left + BAR_WIDTH + 4.0
	prompt.position = Vector2(left, top + 64.0)
	prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prompt.visible = false
	_layer.add_child(prompt)
	mana_prompts.append(prompt)
	var head := MotionPrompt.over_head()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.visible = false
	head.z_index = HEAD_PROMPT_Z
	add_child(head)
	head_prompts.append(head)
	_spells_cast.append({})
	_lessons.append({})
	_lesson_way.append(1)
	# The tag, over the health bar's left end: only when there is more than one player.
	var tag := Label.new()
	tag.position = Vector2(left + 8.0, top + 2.0)
	tag.text = "P%d" % players[slot].input.player
	tag.add_theme_font_size_override("font_size", 16)
	tag.add_theme_color_override("font_color", Color.WHITE)
	tag.add_theme_color_override("font_outline_color", Color.BLACK)
	tag.add_theme_constant_override("outline_size", 6)
	tag.visible = players.size() > 1
	_layer.add_child(tag)
	_health_tags.append(tag)
	for t in _health_tags:
		t.visible = players.size() > 1


## What a player seated from the first tick reads: the device the select gave them, or, for
## player 1 with none given, the keyboard and the first pad together. Those devices are held
## from now on, and join nobody else.
func _seated_source(player: int, given: PackedInt32Array) -> InputSource:
	if mode == Mode.BOSS_FIGHT and player == 1 and player <= given.size() and given[0] != Devices.NONE:
		# The boss fight is one player's: they hold the keyboard and a pad, the one they sat
		# with or the first, as before the select seated anyone (issue #237).
		var pad: int = given[0] if given[0] >= 0 else 0
		_device_player[Devices.KEYBOARD] = 1
		_device_player[pad] = 1
		return InputSource.Merged.new([_device_source(Devices.KEYBOARD), _device_source(pad)] as Array[InputSource])
	if player > given.size() or given[player - 1] == Devices.NONE:
		if player > 1:
			return InputSource.new()
		_device_player[Devices.KEYBOARD] = 1
		_device_player[0] = 1
		return InputSource.Merged.new([InputSource.Device.new(Devices.KEYBOARD), InputSource.Device.new(0)] as Array[InputSource])
	_device_player[given[player - 1]] = player
	return _device_source(given[player - 1])


## Who player `player` is: Jeanne for a player who is not in the fight.
func character_of(player: int) -> CharacterData:
	for i in players.size():
		if players[i].input.player == player:
			return characters[i]
	return Roster.JEANNE


## The device player `player` holds: Devices.NONE for a player who holds several, and while a
## replay plays, when nobody holds anything.
## What a player is shown of a button (issue #236): its key for the keyboard's player, the
## pad's button for a pad's, and both for a player who holds the pair, or in a replay.
func shows_of(player: int) -> int:
	var device: int = device_of(player)
	if device == Devices.KEYBOARD:
		return MotionPrompt.Shows.KEYS
	return MotionPrompt.Shows.PAD if device >= 0 else MotionPrompt.Shows.BOTH


func device_of(player: int) -> int:
	var found: int = Devices.NONE
	for device: int in _device_player:
		if _device_player[device] == player:
			if found != Devices.NONE:
				return Devices.NONE
			found = device
	return found


## The devices there are now, lowest first: a test's, or the keyboard and the connected pads.
func _devices() -> Array[int]:
	if device_sources.is_empty():
		return Devices.connected()
	var given: Array[int] = []
	given.assign(device_sources.keys())
	given.sort()
	return given


func _device_source(device: int) -> InputSource:
	if device_sources.has(device):
		return device_sources[device]
	if not _watched.has(device):
		_watched[device] = InputSource.Device.new(device)
	return _watched[device]


## Whether a device nobody holds may join this fight: not in a solo game (issue #261). A
## replay plays the joins it recorded, whatever the menu last asked for.
func _joining() -> bool:
	return not solo or session.playing


## Once a tick, before the lobby: a device nobody holds that presses a button, after having
## been seen at rest, sits on the lowest free player (issue #236). Lowest device first, so two
## that press on one tick each get their own seat. In a solo game it sits only on a player
## whose device is gone, never on a new one.
func _seat_devices() -> void:
	var present: Array[int] = _devices()
	_drop_lost_devices(present)
	for device in present:
		if _device_player.has(device):
			continue
		var mask: int = _device_source(device).sample(0)
		if mask == 0:
			_device_rested[device] = true
			continue
		if not _device_rested.get(device, false):
			continue
		var player: int = 0
		if not _lost.is_empty():
			# A player whose device is gone comes first: this is most likely their pad, back
			# under another number. The press is theirs, as any press of a held device is.
			player = _lost.pop_front()
			_places[player].sit(device, _device_source(device), mask)
			if run_log != null:
				run_log.used(player, Devices.label(device))
		elif not _joining():
			continue
		else:
			player = lobby.seat(device, _device_source(device), mask)
		if player == 0:
			continue
		_device_player[device] = player
		_device_rested.erase(device)


## A held device that is no longer there (issue #236) leaves its player without one: the
## fighter stands, and the next device that presses takes it over. A player who holds another
## device too loses nothing: player 1's keyboard with a first pad that was never plugged in.
## Nor is a device gone that was never seen there: one a tool made up, which is held all the same.
func _drop_lost_devices(present: Array[int]) -> void:
	for device in present:
		_was_present[device] = true
	for device: int in _device_player.keys():
		if present.has(device) or not _was_present.has(device):
			continue
		_was_present.erase(device)
		var player: int = _device_player[device]
		if device_of(player) == Devices.NONE:
			continue
		_device_player.erase(device)
		_device_rested.erase(device)
		if _places.has(player) and not _lost.has(player):
			_lost.append(player)
			_lost.sort()


## A player joins with `input`, a step behind the first living player, in its
## lane, facing its way. The lobby hands the input over with the joining press
## already swallowed; a test may call this directly.
func join(input: PlayerInput, character: CharacterData = null) -> Fighter:
	var leader: Fighter = _leader()
	var at_x: float = clampf(leader.x - leader.facing * JOIN_GAP, leader.bounds.x, leader.bounds.y)
	# Who joins in the middle of a fight is the first character nobody plays (issue #237).
	if character == null:
		character = Roster.first_free(characters)
	var fighter: Fighter = _add_player(input, null, input.player, at_x, leader.lane, character)
	fighter.facing = leader.facing
	if run_log != null and device_of(input.player) != Devices.NONE:
		run_log.used(input.player, Devices.label(device_of(input.player)))
	return fighter


## Where a fight starts: the front lane for the boss fight (Ben, 2026-10-17), the middle one otherwise.
func _start_lane() -> int:
	return 2 if mode == Mode.BOSS_FIGHT else 1


## The first living player, or player 1 when everyone is down.
func _leader() -> Fighter:
	for player in players:
		if player.state != Fighter.State.DEAD:
			return player
	return _fighter


## The fight has ended: the level is cleared, everyone is down, or the boss is.
func fight_over() -> bool:
	return _arenas.done or not _anyone_alive() or (boss != null and boss.state == Fighter.State.DEAD)


## Whether M goes to the menu now: under the pause menu, so that a stray press in a fight
## does not quit it, and on an end screen, where there is no fight to lose (issue #155).
func menu_key_leaves() -> bool:
	return _paused or fight_over()


func _anyone_alive() -> bool:
	for player in players:
		if player.state != Fighter.State.DEAD:
			return true
	return false


## The skin a character wears (issue #255): its own folder's. The skin the game was given
## (`_find_skin`: the debug select's pick, `--skin=`, a folder beside a built game) stands in
## for the default one only, which is Jeanne's, the character it is there to try looks on.
## A character with no folder is the plain figure, whatever skin the game was given, and so
## is everyone when the plain figure was picked.
func _skin_of(character: CharacterData) -> FighterSkin:
	if character.skin == "" or _skin == null:
		return null
	return _skin if character.skin == DEFAULT_SKIN else FighterSkin.shared(character.skin)


## The folder's name of the skin a character wears, for the run's log; "" for the plain figure.
func _skin_name_of(character: CharacterData) -> String:
	if _skin_of(character) == null:
		return ""
	return (_skin_folder if character.skin == DEFAULT_SKIN else character.skin).get_file()


## Jeanne's skin, or null for the plain figure: the default one (issue #104)
## unless another is asked for. Run from the project, that is the debug select
## screen's pick, then the folder named on the command line:
## `scripts/run.sh -- --skin=art/work/skins/jeanne/black_lys` tries a baked skin,
## `--skin=local/skins/player` the private placeholder. A built game looks beside
## its executable first, so art can be tried in a build without being packed into it.
func _find_skin() -> FighterSkin:
	if OS.has_feature("template"):
		var beside: FighterSkin = FighterSkin.load_from(OS.get_executable_path().get_base_dir().path_join(BUILD_SKIN))
		_skin_folder = BUILD_SKIN if beside != null else DEFAULT_SKIN
		return beside if beside != null else FighterSkin.shared(DEFAULT_SKIN)
	_skin_folder = ""
	if skin_choice == NO_SKIN:
		return null
	var asked: String = skin_choice if skin_choice != "" else skin_folder(OS.get_cmdline_user_args())
	if asked != "":
		var skin: FighterSkin = FighterSkin.load_from(asked)
		if skin == null:
			push_warning("No skin in %s: the default one is used." % asked)
		else:
			_skin_folder = asked
			return skin
	_skin_folder = DEFAULT_SKIN
	return FighterSkin.shared(DEFAULT_SKIN)


## The folder a `--skin=<folder>` argument names, or "" for none. A path that
## is not absolute is inside the project.
static func skin_folder(args: PackedStringArray) -> String:
	for arg in args:
		if arg.begins_with("--skin="):
			var folder: String = arg.trim_prefix("--skin=")
			if folder == "":
				return ""
			return folder if folder.is_absolute_path() else "res://".path_join(folder)
	return ""


## The boss fight: one screen, the dummy fights back and the lanes are closest (the camera "closer").
## The melee: the level's own stage and arenas of waves (`MELEE_LEVEL`). The sandbox: a stage three screens wide, free.
func _apply_mode() -> void:
	_clear_dummies()
	var width: float = SCREEN.x if mode == Mode.BOSS_FIGHT else STAGE_WIDTH
	if mode == Mode.MELEE:
		_arenas.setup_level(MELEE_LEVEL)
		width = _arenas.stage_width
	else:
		_arenas.setup(width, [])
	_level_ticks = 0
	_best_combo = 0
	props.clear()
	if mode == Mode.MELEE:
		for arena in MELEE_LEVEL.arenas:
			for spot in arena.props:
				props.spawn(Prop.Kind.BARREL, int(spot.y), spot.x)
	camera.reset_view()
	camera.set_limits(0.0, width)
	camera.snap(SCREEN.x / 2.0)
	_update_bounds()
	boss = null
	if mode == Mode.BOSS_FIGHT:
		_preset = 3
		boss = _add_boss(BOSS, _start_lane(), SCREEN.x * 0.7)
		_intro_ticks = INTRO_TICKS
	else:
		_preset = 2
	_set_fighting(mode != Mode.SANDBOX)
	_dummy_guards = false
	for player in players:
		player.set_lanes(lanes(), scales())
	for dummy in _dummies:
		dummy.set_lanes(lanes(), scales())
	crowd.set_lanes(lanes(), scales())
	props.set_lanes(lanes(), scales())
	_give_projectiles_the_lanes()
	art.setup(width, lanes())
	art.follow(camera.x, _tick)
	if mode == Mode.MELEE:
		# Whoever the level's intro finds standing there: real enemies from the first tick, in
		# every run, with or without the dialogue shown (issue #176).
		for i in mini(MELEE_LEVEL.greeters.size(), MELEE_LEVEL.greeters_at.size()):
			var spot: Vector2 = MELEE_LEVEL.greeters_at[i]
			crowd.spawn(int(spot.y), spot.x, -1, MELEE_LEVEL.greeters[i].stands_as, health_factor())
	queue_redraw()


## Everyone fights back, or everyone stands still: the small fry through the
## director, the big dummies through a brain each.
func _set_fighting(on: bool) -> void:
	_fighting = on
	crowd.passive = not on
	for dummy in _dummies:
		dummy.input.source = _brain(dummy) if on else InputSource.new()


## The boss (issue #67): a big dummy of `kind`'s size, health and moves, driven by a BossBrain
## when the enemies fight back.
func _add_boss(kind: BossKind, boss_lane: int, at_x: float) -> Fighter:
	var fighter: Fighter = _add_dummy(boss_lane, at_x, -1)
	fighter.max_health = kind.max_health
	fighter.health = kind.max_health
	fighter.size = kind.size
	fighter.walk_speed = kind.walk_speed
	fighter.launch_resist = kind.launch_resist
	fighter.moves = kind.moves
	fighter.set_lanes(lanes(), scales())
	_dummy_views[_dummies.find(fighter)].body_color = kind.body_color
	if _fighting:
		fighter.input.source = _brain(fighter)
	return fighter


## A big dummy on `dummy_lane` at `at_x`, facing `face`, standing still.
func _add_dummy(dummy_lane: int, at_x: float, face: int) -> Fighter:
	var dummy := Fighter.new()
	dummy.team = 2
	# The whole stage: a dummy left behind walks back on its own.
	dummy.bounds = Vector2(MARGIN, _arenas.stage_width - MARGIN)
	# Its moves, for when it fights back: the two attacks, no specials, no air moves.
	dummy.moves = [
		preload("res://data/moves/poc/light_2.tres"),
		preload("res://data/moves/poc/light.tres"),
		preload("res://data/moves/poc/heavy.tres"),
	]
	add_child(dummy)
	dummy.setup(PlayerInput.new(0, InputSource.new()), lanes(), dummy_lane, at_x)
	dummy.set_lanes(lanes(), scales())
	dummy.facing = face
	var view := FighterView.new()
	view.body_color = Color(0.75, 0.4, 0.3)
	view.show_boxes = views[0].show_boxes
	dummy.add_child(view)
	_dummies.append(dummy)
	_dummy_views.append(view)
	if _fighting:
		dummy.input.source = _brain(dummy)
	return dummy


func _clear_dummies() -> void:
	for dummy in _dummies:
		dummy.queue_free()
	_dummies.clear()
	_dummy_views.clear()


func _physics_process(_delta: float) -> void:
	if _paused or frozen or talking():
		return
	if _await_release:
		_awaited += 1
		if _dialogue_button_held() and _awaited <= RELEASE_WAIT:
			return
		_await_release = false
	if _finish_frames > 0:
		# A finish: most frames play no tick.
		_finish_frames -= 1
		if _finish_frames % FINISH_EVERY != 0:
			return
	_step()


## One tick, and what follows it without being part of the fight: the victory line at the
## clear, said between two ticks. Also what N plays.
func _step() -> void:
	tick()
	if _has_story() and not _outro_told and _arenas.done and _anyone_alive():
		_outro_told = true
		dialogue_box.start(MELEE_LEVEL.outro)
		_results.visible = not talking()


## A dialogue's last line is dismissed.
func _dialogue_over() -> void:
	_await_release = true
	_awaited = 0
	if _run_waits:
		_run_waits = false
		_begin_run()


## A box of dialogue is showing, and the fight waits.
func talking() -> bool:
	return dialogue_box != null and dialogue_box.showing


## This stage tells its level's story: the level, entered from the character select, played
## by someone. A replay being played back shows no dialogue.
func _has_story() -> bool:
	return story and mode == Mode.MELEE and not session.playing


## What a press does while a box shows: a player's light or jump button, or Enter, gives the
## next line; Esc, or a pad's Start, dismisses them all. Nothing else is read.
func _dialogue_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var key: InputEventKey = event
		if not key.pressed or key.echo:
			return
		if key.keycode == KEY_ESCAPE:
			dialogue_box.skip()
			return
		if key.keycode == KEY_ENTER or key.keycode == KEY_KP_ENTER:
			dialogue_box.advance()
			return
	if event is InputEventJoypadButton and event.pressed and (event as InputEventJoypadButton).button_index == JOY_BUTTON_START:
		dialogue_box.skip()
		return
	for action in _dialogue_actions():
		if event.is_action_pressed(action):
			dialogue_box.advance()
			return


## Any device's (issue #236): whoever holds a pad or the keyboard can read on.
func _dialogue_actions() -> PackedStringArray:
	var actions: PackedStringArray = []
	# A pad that connected since the stage was made (a guest arriving) is read too.
	for device in Devices.connected():
		InputSource.Device.register(device)
	for device in range(Devices.KEYBOARD, Devices.MAX_PADS):
		for button in DIALOGUE_BUTTONS:
			var action: String = Devices.action(device, button)
			if InputMap.has_action(action):
				actions.append(action)
	return actions


func _dialogue_button_held() -> bool:
	if Input.is_key_pressed(KEY_ENTER) or Input.is_key_pressed(KEY_KP_ENTER):
		return true
	for action in _dialogue_actions():
		if Input.is_action_pressed(action):
			return true
	return false


## A frame drawn while the fight runs, for the log's frame rate.
func _process(delta: float) -> void:
	if run_log != null and not _paused and not frozen:
		run_log.frame(delta)


## The window is closed, or the stage is left: the run ends there.
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		end_run("quit")


func _exit_tree() -> void:
	end_run("quit")


## One tick of the fight, in a fixed order: pads join, everyone moves, hits
## land, the camera follows and the arenas lock it or let it go.
func tick() -> void:
	session.before_tick(_tick)
	_tick += 1
	if mode != Mode.BOSS_FIGHT:
		# Nobody joins a fight that is over (issue #236): a press after everyone was down used
		# to put a new player in and start the fight again, after its log had ended.
		var open: bool = not fight_over()
		if open and not session.playing:
			_seat_devices()
		for input in lobby.tick(open and _joining()):
			if players.size() < MAX_PLAYERS:
				join(input)
	for player in players:
		player.tick()
	if run_log != null:
		_log_moves()
	for dummy in _dummies:
		dummy.tick()
	crowd.tick()
	props.tick(players)
	var bodies: Array[Body] = []
	bodies.append_array(players)
	bodies.append_array(_dummies)
	bodies.append_array(crowd.alive())
	bodies.append_array(props.alive())
	_combat.fighters = bodies
	_projectiles.tick(bodies)
	_sparks.tick()
	_effects.tick()
	_combat.resolve()
	# The camera follows the players, the arenas lock it or let it go, and the bounds follow the view.
	# In the boss fight it frames the two fighters instead (issue #66).
	if mode == Mode.BOSS_FIGHT:
		camera.frame_fight(_fighting_bodies())
	else:
		camera.follow(players, MARGIN)
	var cleared_before: int = _arenas.cleared
	if _anyone_alive():
		if not _arenas.done:
			_level_ticks += 1
		_arenas.tick(_tick, camera.left(), camera.right(), crowd.count(), _spawn_level_wave)
	_raise_the_downed(_arenas.cleared > cleared_before)
	var limits: Vector2 = _arenas.limits()
	camera.set_limits(limits.x, limits.y)
	art.follow(camera.x, _tick)
	_update_bounds()
	_update_shake()
	_update_combo()
	session.after_tick(_tick)
	if run_log != null:
		_log_level()
	strip.tick(players)
	_update_readout()


## How long player `player`'s raise has been held, in ticks (issue #240): 0 for a player
## nobody is raising.
func raise_progress(player: int) -> int:
	return _raise_ticks.get(player, 0)


## Once a tick, after the hits have landed and the arenas have looked (issue #240). Each downed
## player's hold grows by a tick while an ally raises them, and is lost on a tick nobody does;
## at `RAISE_TICKS` they get up. On the tick an arena is cleared, everyone still down gets up
## as well: the camera follows the living and the next arena's walls shut the way back, so a
## player left down could never be reached again. A fight that is over raises nobody.
func _raise_the_downed(arena_cleared: bool) -> void:
	if fight_over():
		_raise_ticks.clear()
		return
	for downed in players:
		var number: int = downed.input.player
		if downed.state != Fighter.State.DEAD:
			_raise_ticks.erase(number)
			continue
		var raiser: Fighter = _raiser_of(downed)
		var held: int = raise_progress(number) + 1 if raiser != null else 0
		@warning_ignore("integer_division")
		var health: int = downed.max_health * RAISE_HEALTH_TENTHS / 10
		if held >= RAISE_TICKS:
			raise_player(downed, health, raiser.input.player, "guard")
		elif arena_cleared:
			raise_player(downed, health, 0, "arena")
		elif held > 0:
			_raise_ticks[number] = held
		else:
			_raise_ticks.erase(number)


## Gets the downed player `downed` up with `health`, and tells the log: raised by player `by`
## (0 for nobody), and `how`, one of RunLog.raise's.
func raise_player(downed: Fighter, health: int, by: int, how: String) -> void:
	if downed.state != Fighter.State.DEAD:
		return
	_raise_ticks.erase(downed.input.player)
	downed.raise_up(health)
	if run_log != null:
		run_log.raise(_tick, downed.input.player, by, how)


## A heal that touches a downed player raises them with the heal's amount (issue #240): set
## as the combat's `on_heal_downed`. Nobody is raised once the fight is over.
func _heal_raises(target: Body, amount: int, by: Body) -> void:
	var downed: Fighter = target as Fighter
	if downed == null or not players.has(downed) or fight_over():
		return
	var healer: Fighter = by as Fighter
	raise_player(downed, amount, healer.input.player if healer != null and players.has(healer) else 0, "heal")


## The ally raising `downed` on this tick, or null: the first player in reach who is holding
## the guard. Asked after the hits have landed, and a hit that lands takes its target out of
## the guard, so an ally hit on this tick is not holding it: only a blocked hit leaves the hold.
func _raiser_of(downed: Fighter) -> Fighter:
	for ally in players:
		if ally.state == Fighter.State.BLOCK and _in_raise_reach(ally, downed):
			return ally
	return null


## Whether `ally` is a living player close enough to raise `downed`: in their lane, within
## `RAISE_REACH` pixels along it.
func _in_raise_reach(ally: Fighter, downed: Fighter) -> bool:
	if ally == downed or ally.state == Fighter.State.DEAD or ally.is_dying():
		return false
	return ally.lane == downed.lane and absf(ally.x - downed.x) <= RAISE_REACH


## The living players and the big dummies: what the fighting-game camera frames.
func _fighting_bodies() -> Array:
	var bodies: Array = []
	for player in players:
		if player.state != Fighter.State.DEAD:
			bodies.append(player)
	for dummy in _dummies:
		if dummy.state != Fighter.State.DEAD:
			bodies.append(dummy)
	return bodies


## Where everyone may stand: the living players inside the view, the crowd and
## the big dummies anywhere on the stage (a wave walks in from off screen, and
## one left behind follows), projectiles a little past the view.
func _update_bounds() -> void:
	for player in players:
		if player.state != Fighter.State.DEAD:
			player.bounds = camera.player_bounds(MARGIN)
			player.keep_in_bounds()
	if mode == Mode.BOSS_FIGHT:
		# The boss is held in by the edges too: a cornered fighter is a cornered fighter.
		for dummy in _dummies:
			dummy.bounds = camera.player_bounds(MARGIN)
			dummy.keep_in_bounds()
	crowd.set_bounds(Vector2(0.0, _arenas.stage_width))
	_projectiles.bounds = Vector2(camera.left() - 400.0, camera.right() + 400.0)


func _unhandled_input(event: InputEvent) -> void:
	_note_device(event)
	if talking():
		_dialogue_input(event)
		return
	# A debug key, read directly on purpose: it is not a player's input.
	if event is InputEventKey and event.pressed and not event.echo:
		debug_key(event.keycode)
	elif event is InputEventJoypadButton and event.pressed:
		var key: Key = pad_key((event as InputEventJoypadButton).button_index)
		if key != KEY_NONE:
			debug_key(key)


## The key a pad's button stands for around a fight (issue #181), on any pad: Start is the
## pause menu's Tab, or R on an end screen, where there is nothing to pause (a pause menu the
## keyboard opened there, it still closes); Back is M, which only leaves from the pause menu
## or an end screen. Neither is one of a fighter's buttons.
func pad_key(button: JoyButton) -> Key:
	match button:
		JOY_BUTTON_START:
			return KEY_R if fight_over() and not _paused else KEY_TAB
		JOY_BUTTON_BACK:
			return KEY_M
	return KEY_NONE


## What a debug key does. One that changes the fight is recorded with the session; while a
## replay plays, only the replay presses those (`replayed`), and the keyboard's are ignored.
func debug_key(keycode: Key, replayed: bool = false) -> void:
	if FIGHT_KEYS.has(keycode):
		if session.playing and not replayed:
			return
		if keycode == KEY_R:
			# Before the key is recorded: the run's replay ends here, and plays back to here.
			end_run("again")
		elif run_log != null:
			run_log.key(_tick, OS.get_keycode_string(keycode))
		session.key(_tick, keycode)
	match keycode:
		KEY_F10:
			if not session.playing:
				save_replay()
		KEY_P:
			frozen = not frozen
			_update_readout()
		KEY_N:
			# One tick, and the fight stays on it. Under the pause menu nothing moves.
			frozen = true
			if not _paused:
				_step()
		KEY_H:
			strip.visible = not strip.visible
			strip.queue_redraw()
		KEY_F12:
			readout_shown = not readout_shown
			_update_readout()
		KEY_TAB:
			_paused = not _paused
			_pause_label.visible = _paused
			_pause_back.visible = _paused
		KEY_ESCAPE:
			_paused = false
			_pause_label.visible = false
			_pause_back.visible = false
		KEY_M:
			if menu_key_leaves():
				end_run("menu")
				get_tree().change_scene_to_file(MENU)
		KEY_O:
			var where: String = logs_folder_to_open()
			if where != "" and DisplayServer.get_name() != "headless":
				DirAccess.make_dir_recursive_absolute(where)
				OS.shell_show_in_file_manager(where, true)
		KEY_F1:
			var on: bool = not views[0].show_boxes
			for view in views:
				view.show_boxes = on
			for view in _dummy_views:
				view.show_boxes = on
		KEY_F2:
			_preset = (_preset + 1) % PRESETS.size()
			for fighter in _combat.fighters:
				fighter.set_lanes(lanes(), scales())
			crowd.set_lanes(lanes(), scales())
			props.set_lanes(lanes(), scales())
			art.set_lanes(lanes())
			_give_projectiles_the_lanes()
			queue_redraw()
		KEY_F3:
			_shading = not _shading
		KEY_F4:
			_dummy_guards = not _dummy_guards
			if _dummy_guards:
				_fighting = false
				crowd.passive = true
			for dummy in _dummies:
				dummy.input.source = InputSource.Held.new(Buttons.GUARD) if _dummy_guards else InputSource.new()
		KEY_F5:
			_dummy_guards = false
			_set_fighting(not _fighting)
		KEY_F6:
			spawn_wave(10)
		KEY_F7:
			for player in players:
				player.mana = player.max_mana
		KEY_F9:
			var sounds: Sounds = Sounds.instance()
			if sounds != null:
				sounds.muted = not sounds.muted
		KEY_F8:
			_tank = not _tank
			_fighter.max_guard = TANK_GUARD if _tank else character_of(1).max_guard
			_fighter.guard = _fighter.max_guard
		KEY_1:
			crowd.spawn(_rng.randi_range(0, 2), _in_front(), -_leader().facing)
		KEY_2:
			_add_dummy(_leader().lane, _in_front(), -_leader().facing)
		KEY_3:
			crowd.spawn(_leader().lane, _in_front(), -_leader().facing, KIND_FAST)
		KEY_4:
			crowd.spawn(_leader().lane, _in_front(), -_leader().facing, KIND_SHIELDED)
		KEY_5:
			crowd.spawn(_leader().lane, _in_front(), -_leader().facing, KIND_THROWER)
		KEY_6:
			props.spawn(Prop.Kind.BARREL, _leader().lane, _in_front())
		KEY_R:
			_start_over()
			_begin_run()


## How far the left stick leans to count as held, for the log.
const STICK_HELD: float = 0.5


## Tells the run's log what a player holds (issue #185): the keyboard or a pad, when the
## player who holds that device (issue #236) presses one of a fighter's buttons. Only what is
## held is noted, never which button: the fight's inputs are the replay's.
func _note_device(event: InputEvent) -> void:
	if run_log == null or run_log.ended:
		return
	var which: int = Devices.of_event(event)
	if not _device_player.has(which):
		return
	var player: int = _device_player[which]
	var device: String = Devices.label(which)
	# The left stick is asked directly: it need not be among the actions (issue #182).
	var stick: InputEventJoypadMotion = event as InputEventJoypadMotion
	if stick != null and stick.axis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y] and absf(stick.axis_value) >= STICK_HELD:
		run_log.used(player, device)
		return
	for bit: int in Buttons.NAMES:
		var action: String = Devices.action(which, bit)
		if InputMap.has_action(action) and event.is_action_pressed(action):
			run_log.used(player, device)
			return


## The folder O opens: the logs', under the pause menu; "" in a fight, where O does nothing.
func logs_folder_to_open() -> String:
	return ProjectSettings.globalize_path(log_folder) if _paused else ""


## Starts the log of a run, if one was asked for (issue #172). Called when the stage is ready
## and after R.
func _begin_run() -> void:
	_outro_told = false
	run_log = null
	if not log_runs or session.playing:
		return
	var stamp: String = Time.get_datetime_string_from_system().replace(":", "-").replace("T", "_")
	run_log = RunLog.start(log_folder, stamp, _tick, {
		"mode": Replay.MODES[mode], "level": _level_key(), "title": _level_title(), "seed": session.replay.random_seed,
		"build": RunLog.build(), "engine": Engine.get_version_info()["string"], "system": RunLog.system(),
	})
	if run_log == null:
		if not _log_told:
			_log_told = true
			session.say("This run's log could not be written", _tick)
		return
	_logged_arena = -1
	_logged_cleared = 0
	_moves_seen.clear()
	for player in players:
		_log_player(player)
	if _tank:
		# The one thing a test key changes that R does not put back: this run has it from its start.
		run_log.key(_tick, OS.get_keycode_string(KEY_F8))


## Ends the run being logged: `how` is clear, down, again, menu or quit. The session's replay
## goes beside the log, and the run is added to the profile. Nothing happens twice.
func end_run(how: String) -> void:
	if run_log == null or run_log.ended:
		return
	var r: Dictionary = results()
	var summary: Dictionary = run_log.finish(_tick, how, {"ticks": r["ticks"], "hits_taken": Array(r["hits_taken"]), "best_combo": r["best_combo"]}, _player_states())
	recorded().save(run_log.replay_path())
	summary["file"] = run_log.path.get_file()
	summary["mode"] = Replay.MODES[mode]
	summary["level"] = _level_key()
	summary["build"] = RunLog.build()
	Profile.record(profile_path, summary, Time.get_datetime_string_from_system())


## What a level is known by in the logs: its data file, which a new title does not change.
func _level_key() -> String:
	match mode:
		Mode.MELEE:
			return MELEE_LEVEL.resource_path
		Mode.BOSS_FIGHT:
			return BOSS.resource_path
	return Replay.MODES[mode]


func _level_title() -> String:
	match mode:
		Mode.MELEE:
			return MELEE_LEVEL.title
		Mode.BOSS_FIGHT:
			return BOSS.title
	return "Sandbox"


## A player's number, or 0 for anybody else.
func _player_number(body: Body) -> int:
	return (body as Fighter).input.player if body is Fighter and players.has(body) else 0


## What a body is called in the log: an enemy by the kind it arrived as, the boss by its file.
func _kind_name(body: Body) -> String:
	if body == null:
		return ""
	if body is CrowdBody:
		var crowd_body: CrowdBody = body
		var kind: CrowdKind = crowd_body.arrived_as if crowd_body.arrived_as != null else crowd_body.kind
		return String(kind.id) if kind != null else ""
	if body == boss:
		return BOSS.resource_path.get_file().get_basename()
	if _player_number(body) > 0:
		return "player"
	return "dummy" if _dummies.has(body) else ""


## Where each player stands now, for the end of a stretch.
func _player_states() -> Array[Dictionary]:
	var states: Array[Dictionary] = []
	for player in players:
		states.append({"player": player.input.player, "health": player.health, "mana": player.mana, "guard": player.guard})
	return states


func _log_player(fighter: Fighter) -> void:
	var number: int = fighter.input.player
	var device: int = device_of(number)
	var held: String = Devices.label(device) if device != Devices.NONE else ("keyboard or pad 1" if number == 1 else "pad")
	var who: CharacterData = character_of(number)
	run_log.player(_tick, number, held, _skin_name_of(who), String(who.id))


## A player in a move that is not the one seen a tick ago, or the same one from an earlier
## frame, has started one.
func _log_moves() -> void:
	for player in players:
		var seen: Array = _moves_seen.get(player, [null, 0])
		var move: Move = player.move if player.is_attacking() else null
		if move != null and (move != seen[0] or player.move_frame < int(seen[1])):
			run_log.started(player.input.player, String(move.id))
		_moves_seen[player] = [move, player.move_frame]


## What the tick did to the level: an arena locked or cleared, and the run's end.
func _log_level() -> void:
	_log_arena()
	if _arenas.cleared > _logged_cleared:
		_logged_cleared = _arenas.cleared
		run_log.arena_clear(_tick, _arenas.cleared, _player_states())
	# In the screen's order: everyone down is DOWN, even on the tick the boss falls.
	if not _anyone_alive():
		end_run("down")
	elif _arenas.done or (boss != null and boss.state == Fighter.State.DEAD):
		end_run("clear")


func _log_arena() -> void:
	if _arenas.locked and _arenas.index != _logged_arena:
		_logged_arena = _arenas.index
		run_log.arena(_tick, _arenas.index + 1, _arenas.arenas.size())


## A wave is about to arrive: its number in the level, its enemies by kind, who still stands.
func _log_wave(what: Variant) -> void:
	_log_arena()
	var number: int = _arenas.waves_sent + 1
	var total: int = 0
	for i in _arenas.arenas.size():
		var waves: int = (_arenas.arenas[i]["waves"] as Array).size()
		if i < _arenas.index:
			number += waves
		total += waves
	var kinds: Dictionary = {}
	if what is WaveData:
		var wave: WaveData = what
		for i in wave.kinds.size():
			kinds[String(wave.kinds[i].id)] = wave.counts[i]
	else:
		kinds[String(crowd.default_kind.id)] = int(what)
	run_log.wave(_tick, number, total, kinds, crowd.count(), _player_states())


## A hit was settled (Combat.settled): counted, and a line for what it broke or killed.
func _log_hit(target: Body, attacker: Body, cause: StringName, landed: bool, damage: int, killed: bool, broke: bool) -> void:
	if run_log == null or run_log.ended:
		return
	var by: int = _player_number(attacker)
	var on: int = _player_number(target)
	if target is Prop:
		if landed and (target as Prop).broken():
			run_log.barrel(_tick, by)
		return
	run_log.hit(by if target.fights() else 0, on, landed, damage, _kind_name(attacker), String(cause))
	if not landed:
		return
	if broke:
		if on > 0:
			run_log.guard_broken(_tick, on, _kind_name(attacker), String(cause))
		else:
			run_log.shield_broken(_tick, _kind_name(target), String(cause), by)
	if killed:
		if on > 0:
			run_log.down(_tick, on, _kind_name(attacker), String(cause), target.x, target.lane)
		else:
			run_log.kill(_tick, _kind_name(target), String(cause), target.is_burning(), by)


## A hit was settled (Combat.settled): the one that fells an arena's last enemy is its finish
## (issue #224). Nothing here is read by the fight.
func _mark_finish(target: Body, _attacker: Body, _cause: StringName, landed: bool, _damage: int, killed: bool, _broke: bool) -> void:
	if not landed or not killed or not target is CrowdBody or not _is_arena_last(target as CrowdBody):
		return
	finishes += 1
	_finish_shake = FINISH_SHAKE
	if finish_slows:
		_finish_frames = LEVEL_FINISH_FRAMES if _arenas.index == _arenas.arenas.size() - 1 else FINISH_FRAMES


## Whether `fallen`, just killed, was the last enemy standing of the locked arena: its waves are
## all sent, and everyone else is already falling.
func _is_arena_last(fallen: CrowdBody) -> bool:
	if not _arenas.locked or _arenas.waves_sent < _arenas.wave_count():
		return false
	for body in crowd.alive():
		if body != fallen and not body.is_dying():
			return false
	return true


func _log_pickup(player: Fighter, before: int, after: int) -> void:
	if run_log != null:
		run_log.pickup(_tick, _player_number(player), before, after)


## The session so far as a replay, as F10 saves it. The session goes on.
func recorded() -> Replay:
	return session.so_far(_tick)


## Saves the session so far in `folder`, named for the moment and the mode, and returns the
## file's path ("" if it could not be written). It says so on screen and in the log.
func save_replay(folder: String = Replay.FOLDER) -> String:
	var path: String = folder.path_join("%s_%s.json" % [Time.get_datetime_string_from_system().replace(":", "-").replace("T", "_"), Replay.MODES[mode]])
	var failed: Error = recorded().save(path)
	if failed != OK:
		session.say("The replay could not be saved (%s)" % error_string(failed), _tick)
		return ""
	var where: String = ProjectSettings.globalize_path(path)
	session.say("Replay saved: %s" % where, _tick)
	print("Replay saved: %s" % where)
	return path


## What the fight looks like now, as one number (StateHash): every body, the projectiles,
## and where the level stands.
func state_hash() -> int:
	var bodies: Array[Body] = []
	bodies.append_array(players)
	bodies.append_array(_dummies)
	bodies.append_array(crowd.alive())
	bodies.append_array(props.alive())
	var more: Array = [
		_tick, mode, _preset, _fighting, _dummy_guards, _tank, _level_ticks, _best_combo,
		_arenas.index, _arenas.locked, _arenas.waves_sent, _arenas.cleared, _arenas.done,
	]
	if not _raise_ticks.is_empty():
		# A raise under way (issue #240), in the players' order. Only then: a fight nobody is
		# being raised in hashes as it did before, and the kept replays need no blessing.
		var raises: Array[int] = []
		for player in players:
			raises.append(raise_progress(player.input.player))
		more.append(raises)
	return StateHash.of(bodies, _projectiles, more)


## Starts the session: playing the replay the stage was given, or the one named on the
## command line (`-- --replay=<file>`, once), or else recording.
func _begin_session() -> void:
	var given: Replay = replay
	replay = null
	if given == null and not _args_read:
		_args_read = true
		var path: String = Replay.path_in(OS.get_cmdline_user_args())
		if path != "":
			var why: Array = []
			given = Replay.load_from(path, why)
			if given == null:
				push_warning("No replay is played: %s" % [why])
	if given != null:
		mode = given.mode as Mode
		session = ReplaySession.playback(given, bless)
	else:
		session = ReplaySession.recording(mode, randi())
	bless = false
	session.state = state_hash
	session.press = debug_key.bind(true)
	_rng.seed = session.replay.random_seed


## A spot 320 pixels in front of the first living player, kept on screen.
func _in_front() -> float:
	var leader: Fighter = _leader()
	return clampf(leader.x + leader.facing * 320.0, leader.bounds.x, leader.bounds.y)


## How much a level's wave grows for the players in the fight (issue #241): counted when the
## wave is sent, so a player who joins later counts from the next one. A player who is down
## still counts.
func wave_factor() -> float:
	return WAVE_FACTORS[clampi(players.size(), 1, WAVE_FACTORS.size()) - 1]


## How much health a level's enemy has for the players in the fight (issue #249): counted as
## it appears, so one already up keeps what it has when a player joins. A player who is down
## still counts.
func health_factor() -> float:
	return HEALTH_FACTORS[clampi(players.size(), 1, HEALTH_FACTORS.size()) - 1]


## What the arenas send: a level's wave, grown for the players in the fight before it is logged
## and sent (issue #241), its enemies with their health for that many (issue #249), or a plain
## count of small fry, as it is.
func _spawn_level_wave(what: Variant) -> void:
	if what is WaveData:
		what = (what as WaveData).grown(wave_factor())
	if run_log != null:
		_log_wave(what)
	if what is WaveData:
		spawn_wave((what as WaveData).total(), what, health_factor())
	else:
		spawn_wave(int(what))


## A wave of small fry from just off screen on both sides, spread over the
## lanes, facing in. A side at the stage's end sends its share from the other
## side; with no room on either side (a one-screen stage) they stand at the edges.
## `wave` says which kinds; without it, the sandbox's mix. Never more than the crowd's pool
## has free (issue #241): the rest of a wave too big for it is not sent. `health` times each
## kind's health, which only a level's wave says (issue #249).
func spawn_wave(how_many: int, wave: WaveData = null, health: float = 1.0) -> void:
	how_many = mini(how_many, crowd.free_count())
	var open_left: bool = camera.left() - SPAWN_GAP > 0.0
	var open_right: bool = camera.right() + SPAWN_GAP < _arenas.stage_width
	for i in how_many:
		var from_left: bool = i % 2 == 0
		if open_left != open_right:
			from_left = open_left
		@warning_ignore("integer_division")
		var step: float = 40.0 * (i / 2)
		var at_x: float
		if from_left:
			at_x = camera.left() - SPAWN_GAP - step if open_left else camera.left() + MARGIN + step
		else:
			at_x = camera.right() + SPAWN_GAP + step if open_right else camera.right() - MARGIN - step
		crowd.spawn(i % 3, at_x, 1 if from_left else -1, wave.kind_at(i) if wave != null else wave_kind(i), health)


## The results of the level so far (issue #62): ticks on the clock, hits taken per player, the best combo.
func results() -> Dictionary:
	var taken: PackedInt32Array = PackedInt32Array()
	for player in players:
		taken.append(player.hits_taken)
	return {"ticks": _level_ticks, "hits_taken": taken, "best_combo": _best_combo}


## The kind of the `i`th small fry of F6's wave: mostly plain, with a fast one, a shielded one and
## a thrower mixed in. A level's waves say their own kinds.
func wave_kind(i: int) -> CrowdKind:
	if i % 8 == 7:
		return KIND_THROWER
	if i % 6 == 4:
		return KIND_SHIELDED
	if i % 6 == 2:
		return KIND_FAST
	return null


## Everyone who joined back on their feet with full health, spread around the
## middle of the screen, the crowd gone, the dummy still.
func _start_over() -> void:
	crowd.clear()
	for cast in _spells_cast:
		cast.clear()  # the prompt over a head starts again with the level
	for lesson in _lessons:
		lesson.clear()
	finishes = 0
	_finish_frames = 0
	_finish_shake = 0.0
	_raise_ticks.clear()
	for i in players.size():
		var player: Fighter = players[i]
		player.setup(player.input, lanes(), _start_lane(), SCREEN.x / 2.0 + START_GAP * (i - (players.size() - 1) / 2.0))
		player.mana = _starting_mana(player, characters[i])
		player.spell_cut_ticks = 0
		player.mana_short_ticks = 0
		player.set_lanes(lanes(), scales())
		player.state = Fighter.State.IDLE
		player.move = null
		player.hitstop = 0
		player.height = 0.0
		player.facing = 1
	_apply_mode()


## A brain for a big dummy, fighting the nearest player: the boss's own for the boss.
func _brain(dummy: Fighter) -> InputSource:
	if dummy == boss:
		var boss_brain := BossBrain.new(_tick + 7)
		boss_brain.fighter = dummy
		boss_brain.kind = BOSS
		boss_brain.targets = _party
		return boss_brain
	var brain := FighterBrain.new(_tick + _dummies.size())
	brain.fighter = dummy
	brain.targets = _party
	return brain


## The projectiles draw what hits in every lane once on each (issue #63), so they are told
## the lanes whenever these change: a fight's own preset, and F2.
func _give_projectiles_the_lanes() -> void:
	_projectiles.lane_ys = lanes()
	_projectiles.lane_scales = scales()


## The three lanes' screen y, back to front, in the preset being tried.
func lanes() -> PackedFloat32Array:
	var spacing: float = PRESETS[_preset]["spacing"]
	return PackedFloat32Array([FRONT_LANE_Y - 2.0 * spacing, FRONT_LANE_Y - spacing, FRONT_LANE_Y])


## How large a fighter is in each lane, back to front, in the preset being tried.
func scales() -> PackedFloat32Array:
	return PackedFloat32Array(PRESETS[_preset]["scales"])


## Whether the stage draws a line on each lane. Not over the road's art, where the ruts mark the
## lanes (Ben, 2026-12-20: "Ruts only"); only on the plain ground.
func draws_lane_lines() -> bool:
	return not art.has_floor()


## The posts at the arenas' walls are grey-box marks too: plain dark bars, drawn under everyone.
## Over the camp's art they read as a fault (Ben, 2026-12-31: "weird black lines (poles)"), so
## they are drawn only where the road's art is missing. The camera's hold says where a wall is.
func draws_posts() -> bool:
	return not art.has_floor()


## What the stage draws itself where the camp's art (`art`: the road with its ruts, the tents
## and the sky) is missing: the plain ground, the whole stage long, its lane lines, and a post
## at each arena's wall. Over the art, nothing.
func _draw() -> void:
	# Drawn past the stage's ends, so a shake never shows an edge.
	var bleed: float = 64.0
	var width: float = _arenas.stage_width
	# The plain ground and the posts start a little above the back lane, so a lower camera also
	# lowers them. The road's art does not move: its horizon is CampArt.ROAD_TOP in every preset.
	var horizon: float = lanes()[0] - 120.0
	if not art.has_floor():
		draw_rect(Rect2(-bleed, horizon, width + bleed * 2.0, SCREEN.y - horizon + bleed), Color(0.305, 0.275, 0.243))
	if draws_lane_lines():
		for y in lanes():
			draw_line(Vector2(-bleed, y), Vector2(width + bleed, y), LANE_LINE, 3.0)
	for post in posts():
		draw_rect(post, Color(0.22, 0.19, 0.17))


## The posts the stage draws: one just inside each arena wall, so the player sees where the
## camera holds. None over the camp's art.
func posts() -> Array[Rect2]:
	var found: Array[Rect2] = []
	if not draws_posts():
		return found
	var horizon: float = lanes()[0] - 120.0
	for arena in _arenas.arenas:
		for wall in [[arena["left"], 1.0], [arena["right"], -1.0]]:
			var wall_x: float = wall[0]
			if wall_x > 0.0 and wall_x < _arenas.stage_width:
				found.append(Rect2(wall_x + wall[1] * 30.0 - 8.0, horizon - 60.0, 16.0, SCREEN.y - horizon + 60.0))
	return found


## Shakes the camera, side to side on alternate ticks, fading out. The
## readout is on its own layer and stays still.
func _update_shake() -> void:
	_shake = maxf(_shake * 0.8, maxf(_combat.shake, _finish_shake))
	_finish_shake = 0.0
	if _shake < 0.5:
		_shake = 0.0
	camera.shake(_shake, _tick)


## How long a bar is drawn for what is left of its maximum. A maximum of 0 is a fighter's
## "none" (no health to lose, spells for free, a block without a bar): an empty bar, where
## dividing by it gave a length the engine refuses with an error (issue #144).
func _bar_length(value: int, maximum: int, full: float) -> float:
	return full * float(value) / maximum if maximum > 0 else 0.0


## The prompt over a player's head (issue #201): shown while the one under the bars is, until
## the player has cast a spell of that word once. It follows the head, and stays on the screen.
func _update_head_prompt(i: int) -> void:
	var player: Fighter = players[i]
	var head: MotionPrompt = head_prompts[i]
	var casting: Move = player.move
	# Cast means the spell has left her hand: one she is knocked out of during its wind-up has
	# shown her nothing, so it has taught nothing.
	if casting != null and casting.mana_cost > 0 and not casting.motion.is_empty() and player.move_frame > casting.projectile_frame:
		_spells_cast[i][MotionPrompt.word_for(casting, player.max_mana)] = true
	var lesson: String = _lesson(i)
	# Down, in a fight that goes on (issue #240): a ring over the body that fills with the hold.
	var down: bool = player.state == Fighter.State.DEAD and not fight_over()
	views[i].raise_share = float(raise_progress(player.input.player)) / RAISE_TICKS if down else -1.0
	var helper: Fighter = _ally_in_raise_reach(player) if down else null
	# The line over a downed player is for the ally who can raise them: it shows their buttons.
	head.set_shows(shows_of((helper if helper != null else player).input.player))
	if helper != null and raise_progress(player.input.player) == 0:
		# An ally stands in reach and does not hold the guard: told what to do, over the one to raise.
		var raise_key: String = "%s %d" % [RAISE_PROMPT, head.shows]
		if not head.visible or head.line_key != raise_key:
			head.show_line(RAISE_PROMPT, raise_pieces(head.shows), raise_key)
	elif player.spell_cut_ticks > 0 and player.health > 0 and not player.is_dying() and not fight_over():
		# Hit out of a spell before it left: said where she is looking, for a moment.
		head.show_note(SPELL_CUT)
	elif lesson != "":
		# The pieces are built when the lesson or its arrow changes, not every tick.
		var key: String = "%s %d %d" % [lesson, _lesson_way[i], head.shows]
		if not head.visible or head.line_key != key:
			head.show_line(lesson, lesson_pieces(lesson, _lesson_way[i], head.shows), key)
	elif not mana_prompts[i].visible or _spells_cast[i].has(mana_prompts[i].word):
		head.visible = false
		return
	else:
		head.show_for(player)
	var centre: float = clampf(player.position.x, camera.left() + head.size.x / 2.0 + 8.0, camera.right() - head.size.x / 2.0 - 8.0)
	var top: float = player.position.y - HEAD_PROMPT_OVER * player.depth_scale - head.size.y
	if not views[i].tag.is_empty():
		top -= HEAD_PROMPT_TAG * player.depth_scale
	head.position = Vector2(centre - head.size.x / 2.0, top + sin(_tick * 0.1) * 4.0)


## The lesson to show over player `i`'s head this tick, or "" (issue #223). The level teaches
## the guard as its first wave walks in, and the running attack when a stone thrower is on the
## screen, one at a time and in that order, each until the player has done it or has been shown
## it long enough. Called once a tick: it also notes what the player has learnt.
func _lesson(i: int) -> String:
	var player: Fighter = players[i]
	var done: Dictionary = _spells_cast[i]
	var shown: Dictionary = _lessons[i]
	if player.state == Fighter.State.BLOCK:
		shown[GUARD_HELD] = int(shown.get(GUARD_HELD, 0)) + 1
		if int(shown[GUARD_HELD]) >= GUARD_LEARNT_TICKS:
			done[LESSON_GUARD] = true
	else:
		shown[GUARD_HELD] = 0  # held in one go: taps do not add up
	# A running attack is any move that starts from a run, whoever's it is (issue #239).
	if player.move != null and player.is_attacking() and player.move.from_dash:
		done[LESSON_RUN] = true
	if mode != Mode.MELEE or fight_over() or player.health <= 0 or player.is_dying():
		return ""
	for lesson in LESSONS:
		if done.has(lesson) or int(shown.get(lesson, 0)) >= LESSON_TICKS:
			continue
		if lesson == LESSON_RUN and not _runs_and_attacks(player):
			continue  # nothing to teach a character that has no running attack
		if not _lesson_due(lesson, i):
			continue
		shown[lesson] = int(shown.get(lesson, 0)) + 1
		return lesson
	return ""


## Whether a fighter has an attack that starts from a run.
func _runs_and_attacks(player: Fighter) -> bool:
	for move in player.moves:
		if move.from_dash:
			return true
	return false


## Whether there is something to try `lesson` on: enemies of a wave standing, for the guard; a
## stone thrower on the screen, for the running attack, which then points at the nearest one.
func _lesson_due(lesson: String, i: int) -> bool:
	if lesson == LESSON_GUARD:
		return _arenas.locked and _arenas.waves_sent >= 1 and crowd.count() > 0
	var player: Fighter = players[i]
	var nearest: float = INF
	for body in crowd.alive():
		if body.kind == null or body.kind.id != THROWER or body.is_dying():
			continue
		if body.x < camera.left() or body.x > camera.right():
			continue
		if absf(body.x - player.x) < nearest:
			nearest = absf(body.x - player.x)
			_lesson_way[i] = 1 if body.x >= player.x else -1
	return nearest < INF


## A lesson's line: its words, each key drawn as a key and each pad button as a button.
static func lesson_pieces(lesson: String, way: int = 1, shows: int = MotionPrompt.Shows.BOTH) -> Array:
	var p := MotionPrompt.Piece
	if lesson == LESSON_GUARD:
		return MotionPrompt.only([[p.WORDS, "Guard: hold"], [p.KEY, "K"], [p.WORDS, "or"], [p.PAD, "B"]], shows)
	return MotionPrompt.only([
		[p.WORDS, "Run:"], [p.KEY, "Shift"], [p.WORDS, "or"], [p.PAD, "RT"], [p.WORDS, "+"], [p.ARROW, way],
		[p.WORDS, "then"], [p.KEY, "J"], [p.WORDS, "or"], [p.PAD, "X"],
	], shows)


## The first living ally who stands close enough to `downed` to raise them, or null.
func _ally_in_raise_reach(downed: Fighter) -> Fighter:
	for ally in players:
		if _in_raise_reach(ally, downed):
			return ally
	return null


## The line over a downed player (issue #240), drawn as a lesson's is.
static func raise_pieces(shows: int = MotionPrompt.Shows.BOTH) -> Array:
	var p := MotionPrompt.Piece
	return MotionPrompt.only([[p.WORDS, RAISE_PROMPT + ":"], [p.KEY, "K"], [p.WORDS, "or"], [p.PAD, "B"]], shows)


## Whether a player is to be warned (issue #225): alive, in a fight that is not over, at or
## under three tenths of their health. A fighter with no health to lose is never low.
func low_health(player: Fighter) -> bool:
	if player.max_health <= 0 or player.health <= 0 or player.is_dying() or fight_over():
		return false
	return player.health * 10 <= player.max_health * LOW_HEALTH_TENTHS


## The pulse of the warning on this tick, 0 to 1: a beat a little under a second long.
func low_health_pulse() -> float:
	return 0.5 + 0.5 * sin(_tick * TAU / 50.0)


func _warn_low_health(i: int) -> void:
	var low: bool = low_health(players[i])
	var pulse: float = low_health_pulse() if low else 0.0
	health_bars[i].color = _bar_colors[i].lerp(LOW_HEALTH_COLOR, LOW_HEALTH_BAR * pulse)
	views[i].tint = _view_tints[i].lerp(LOW_HEALTH_COLOR, LOW_HEALTH_BODY * pulse)
	if low and not _was_low[i]:
		Sounds.play(LOW_HEALTH_CUE)
	_was_low[i] = low


## The counter shows the best combo going, in the colour of the player who has
## it, from the second hit. The health bars follow their players; the fight is
## over when the last player is down.
func _update_combo() -> void:
	var hits: int = 0
	var best: int = 0
	for i in players.size():
		health_bars[i].size.x = _bar_length(players[i].health, players[i].max_health, BAR_WIDTH)
		_warn_low_health(i)
		mana_bars[i].size.x = _bar_length(players[i].mana, players[i].max_mana, BAR_WIDTH)
		if players[i].mana_short_ticks > 0:
			mana_bars[i].color = MANA_SHORT_COLOR
		else:
			mana_bars[i].color = MANA_FULL_COLOR if players[i].mana >= players[i].max_mana else MANA_COLOR
		# No prompt for a player who is down, or once the fight is over: there is nothing to cast at.
		if players[i].health <= 0 or fight_over():
			mana_prompts[i].visible = false
		else:
			mana_prompts[i].set_shows(shows_of(players[i].input.player))
			mana_prompts[i].show_for(players[i])
		_update_head_prompt(i)
		guard_bars[i].size.x = _bar_length(players[i].guard, players[i].max_guard, BAR_WIDTH)
		guard_bars[i].color = GUARD_COLOR if players[i].can_guard() else GUARD_LOW_COLOR
		var combo: int = _combat.combo_of(players[i])
		if combo > hits:
			hits = combo
			best = i
	_best_combo = maxi(_best_combo, hits)
	_combo_label.visible = hits >= 2
	_combo_label.text = "%d HITS" % hits
	_combo_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3) if players.size() == 1 else PLAYER_COLORS[best].lightened(0.3))
	var all_down: bool = not _anyone_alive()
	var boss_down: bool = boss != null and boss.state == Fighter.State.DEAD
	_intro_ticks = maxi(_intro_ticks - 1, 0)
	if all_down:
		_message.text = "DOWN    R or (Start) to start over    M or (Back) for the menu"
	elif boss_down:
		_message.text = "K.O.    R or (Start) for a rematch    M or (Back) for the menu"
	elif _arenas.done:
		_message.text = "LEVEL CLEAR"
	elif _intro_ticks > 0:
		_message.text = BOSS.title.to_upper() if _intro_ticks > INTRO_TICKS / 3 else "FIGHT"
	_message.visible = all_down or boss_down or _arenas.done or _intro_ticks > 0
	_results.visible = _arenas.done and not all_down
	var show_boss: bool = boss != null and not boss_down
	_boss_back.visible = show_boss
	_boss_bar.visible = show_boss
	_boss_phase.visible = show_boss
	_boss_name.visible = show_boss
	if show_boss:
		_boss_bar.size.x = _bar_length(boss.health, boss.max_health, 796.0)
		_boss_name.text = BOSS.title
	if _results.visible:
		_results.text = _results_text()
	# Between arenas the arrow flashes until the next one locks.
	_go_label.visible = _arenas.between() and (_tick / 20) % 2 == 0


## The results screen's lines: the time, the hits each player took, the best combo, and the keys.
func _results_text() -> String:
	var r: Dictionary = results()
	var seconds: int = int(r["ticks"]) / 60
	var taken: String = ""
	var hits: PackedInt32Array = r["hits_taken"]
	for i in hits.size():
		taken += ("P%d %d" % [players[i].input.player, hits[i]]) if players.size() > 1 else str(hits[i])
		if i < hits.size() - 1:
			taken += ", "
	return "time %d:%02d        hits taken %s        best combo %d\n\nR or (Start) to go again        M or (Back) for the menu" % [seconds / 60, seconds % 60, taken, r["best_combo"]]


## The wave being fought, counted through the whole level: "Wave 3 of 4". Empty when no arena
## is locked, or before its first wave: between arenas GO points on, and the sandbox has no
## waves to count.
func wave_line() -> String:
	if not _arenas.locked or _arenas.waves_sent == 0:
		return ""
	var before: int = 0
	var total: int = 0
	for i in _arenas.arenas.size():
		var waves: int = (_arenas.arenas[i]["waves"] as Array).size()
		total += waves
		if i < _arenas.index:
			before += waves
	return "Wave %d of %d" % [before + _arenas.waves_sent, total]


func _update_readout() -> void:
	for body in _combat.fighters:
		# The back lane is darkest: a cheap depth cue that keeps pixel art sharp.
		var shade: float = 1.0 - 0.12 * (2 - body.lane) if _shading else 1.0
		if body is CrowdBody:
			(body as CrowdBody).set_shade(shade)
		elif body is Prop:
			body.modulate = Color(shade, shade, shade, body.modulate.a)
		elif players.has(body):
			views[players.find(body)].shade = shade
		else:
			_dummy_views[_dummies.find(body)].shade = shade
	# The top line is help, or a notice. The readout under the bars is for testing: what the
	# player is doing, who is on the stage, and the frame rate.
	var move_text: String = ""
	if _fighter.move != null:
		move_text = " %s %d/%d" % [_fighter.move.id, _fighter.move_frame, _fighter.move.total_frames]
	var where: String = "x %d" % int(_fighter.x)
	if _fighter.mana_short_ticks > 0:
		where = "no mana for the heavy   " + where
	if _arenas.locked:
		where += "   arena %d of %d" % [_arenas.index + 1, _arenas.arenas.size()]
	elif _arenas.between():
		where += "   walk on"
	var help: String = HELP + (JOIN_HELP if mode != Mode.BOSS_FIGHT and _joining() and players.size() < MAX_PLAYERS else "")
	if session.notice(_tick) != "":
		help = session.notice(_tick)
	if frozen:
		help = "FROZEN on tick %d        N: one tick        P: go on%s" % [_tick, "        " + session.notice(_tick) if session.playing else ""]
	_label.text = help
	_wave_label.text = wave_line()
	_wave_label.visible = _wave_label.text != ""
	_readout.visible = readout_shown
	_readout.text = "%s%s   lane %d   mana %d   guard %d/%d   %s   %d fps   enemies %s   players %d" % [
		Fighter.STATE_NAMES[_fighter.state], move_text, _fighter.lane + 1, _fighter.mana, _fighter.guard, _fighter.max_guard, where, Engine.get_frames_per_second(),
		"fighting back" if _fighting else "guarding" if _dummy_guards else "standing still", players.size(),
	]
