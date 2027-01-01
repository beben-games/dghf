class_name MotionPrompt
extends Control
## How to spend the mana a player has (issue #201): a word, the motion of the dearest spell they
## can pay for drawn as arrows, then the Special button. Shown under the player's bars from a
## heavy spell's price up; the stage calls `show_for` each tick.

const ARROW: float = 22.0
const GAP: float = 6.0
const FONT_SIZE: int = 18
const HEIGHT: float = 28.0
const INK: Color = Color(1.0, 0.95, 0.7)
const OUTLINE: Color = Color(0.0, 0.0, 0.0, 0.9)
const TWICE: String = "x2"

## Where each direction of numpad notation points, on a screen whose y grows downwards.
const WAYS: Dictionary = {
	1: Vector2(-1, 1), 2: Vector2(0, 1), 3: Vector2(1, 1), 4: Vector2(-1, 0),
	6: Vector2(1, 0), 7: Vector2(-1, -1), 8: Vector2(0, -1), 9: Vector2(1, -1),
}

var word: String = ""
var motion: PackedInt32Array = PackedInt32Array()
## What is drawn of it: a motion that is one half done twice (the super's) is drawn once,
## with "x2" after it, so the line stays short.
var drawn: PackedInt32Array = PackedInt32Array()
var twice: bool = false
var button: String = "+ I or (LT)"
## The way its player faces: a motion is written facing right, and mirrored when she faces left.
var facing: int = 1
## The right edge it is drawn up to: it grows leftwards from there.
var right_edge: float = 0.0


## The move to show for a fighter with `mana` of `max_mana`: the dearest one with a price and a
## motion that they can pay for, the first in their list at that price. Null when there is none.
static func pick(moves: Array[Move], mana: int, max_mana: int) -> Move:
	var best: Move = null
	if max_mana <= 0:
		return null
	for candidate in moves:
		if candidate.mana_cost <= 0 or candidate.motion.is_empty() or candidate.mana_cost > mana:
			continue
		if best == null or candidate.mana_cost > best.mana_cost:
			best = candidate
	return best


func show_for(fighter: Fighter) -> void:
	var move: Move = pick(fighter.moves, fighter.mana, fighter.max_mana)
	if move == null:
		if visible:
			visible = false
		return
	var new_word: String = "Super" if move.mana_cost >= fighter.max_mana else "Spell"
	if visible and move.motion == motion and new_word == word and fighter.facing == facing:
		return
	word = new_word
	motion = move.motion
	var half: int = motion.size() / 2
	twice = motion.size() >= 2 and motion.size() % 2 == 0 and motion.slice(0, half) == motion.slice(half)
	drawn = motion.slice(0, half) if twice else motion
	facing = fighter.facing
	visible = true
	size = Vector2(_width(), HEIGHT)
	position.x = right_edge - size.x
	queue_redraw()


func _font() -> Font:
	return ThemeDB.fallback_font


func _width() -> float:
	var font: Font = _font()
	var text: float = font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x + font.get_string_size(button, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
	return text + GAP * 2.0 + drawn.size() * ARROW + _twice_width()


func _twice_width() -> float:
	return _font().get_string_size(TWICE, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x + GAP if twice else 0.0


func _draw() -> void:
	var font: Font = _font()
	var baseline: float = HEIGHT / 2.0 + FONT_SIZE * 0.35
	var at: float = 0.0
	draw_string_outline(font, Vector2(at, baseline), word, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, 6, OUTLINE)
	draw_string(font, Vector2(at, baseline), word, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, INK)
	at += font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x + GAP
	for step in drawn:
		var way: Vector2 = WAYS.get(step, Vector2.ZERO)
		way.x *= facing
		_arrow(Vector2(at + ARROW / 2.0, HEIGHT / 2.0), way.normalized())
		at += ARROW
	if twice:
		draw_string_outline(font, Vector2(at + GAP * 0.5, baseline), TWICE, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, 6, OUTLINE)
		draw_string(font, Vector2(at + GAP * 0.5, baseline), TWICE, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, INK)
		at += _twice_width()
	at += GAP
	draw_string_outline(font, Vector2(at, baseline), button, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, 6, OUTLINE)
	draw_string(font, Vector2(at, baseline), button, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, INK)


## One arrow centred on `centre`, pointing along `way`: dark underneath, then the ink.
func _arrow(centre: Vector2, way: Vector2) -> void:
	if way == Vector2.ZERO:
		return
	var half: float = ARROW * 0.38
	var tail: Vector2 = centre - way * half
	var tip: Vector2 = centre + way * half
	var side: Vector2 = way.orthogonal() * half * 0.55
	var neck: Vector2 = tip - way * half * 0.8
	for pass_ in 2:
		var color: Color = OUTLINE if pass_ == 0 else INK
		var width: float = 8.0 if pass_ == 0 else 4.0
		var grow: float = 2.5 if pass_ == 0 else 0.0
		draw_line(tail - way * grow * 0.5, neck, color, width)
		draw_colored_polygon(PackedVector2Array([tip + way * grow, neck + side + side.normalized() * grow - way * grow * 0.5, neck - side - side.normalized() * grow - way * grow * 0.5]), color)
