class_name MotionPrompt
extends Control
## How to spend the mana a player has (issue #201): a word, the motion of the dearest spell they
## can pay for drawn as arrows, then the heavy button: its key drawn as a key, and the pad's drawn
## as a round button in its colour. Shown under the player's bars from a
## heavy spell's price up; the stage calls `show_for` each tick. A bigger one is shown over the
## player's head until they have cast that kind of spell once (Ben, 2026-12-31, after playing:
## "I did not see the prompt").

const GAP: float = 6.0
const INK: Color = Color(1.0, 0.95, 0.7)
const OUTLINE: Color = Color(0.0, 0.0, 0.0, 0.9)
const TWICE: String = "x2"
## Inside a key cap.
const CAP: Color = Color(0.12, 0.12, 0.16)

## Where each direction of numpad notation points, on a screen whose y grows downwards.
const WAYS: Dictionary = {
	1: Vector2(-1, 1), 2: Vector2(0, 1), 3: Vector2(1, 1), 4: Vector2(-1, 0),
	6: Vector2(1, 0), 7: Vector2(-1, -1), 8: Vector2(0, -1), 9: Vector2(1, -1),
}

## Sizes, in pixels: the ones under the bars. `over_head` sets the bigger ones.
var arrow: float = 22.0
var font_size: int = 18
var height: float = 28.0
var word: String = ""
## A few words shown in place of the prompt (a spell cut short), or empty for the prompt itself.
var note: String = ""
const NOTE_INK: Color = Color(1.0, 0.62, 0.5)
var motion: PackedInt32Array = PackedInt32Array()
## What is drawn of it: a motion that is one half done twice (the super's) is drawn once,
## with "x2" after it, so the line stays short.
var drawn: PackedInt32Array = PackedInt32Array()
var twice: bool = false
## The button that ends the motion: heavy, by its key and by its pad button. It was Special, "+ I
## or (LT)", until Ben's run of 2026-12-31: a capital I alone reads as a bar, and a dozen double
## motions of his ended on light. Heavy is the button he casts every heavy spell with; Special
## after the motion does the same. The key is drawn as a key cap, so a letter reads as a key.
var key: String = "L"
## The pad's button, by its letter: drawn as a round button, as the key is drawn as a key (Ben,
## 2026-12-31: "let's draw xbox controller buttons like we drew keyboard keys").
var pad: String = "Y"
const PLUS: String = "+"
const OR: String = "or"
## The four face buttons' colours, as most pads print them.
const PAD_INKS: Dictionary = {
	"A": Color(0.45, 0.82, 0.35), "B": Color(0.93, 0.33, 0.28),
	"X": Color(0.35, 0.62, 0.95), "Y": Color(0.98, 0.78, 0.22),
}
## The way its player faces: a motion is written facing right, and mirrored when she faces left.
var facing: int = 1
## The right edge it is drawn up to: it grows leftwards from there.
var right_edge: float = 0.0
## True for the one over a player's head: the stage places it, so `show_for` leaves its place.
var placed_by_stage: bool = false
## A dark plate behind the line, for the one over a head: it has the whole level behind it.
var plate: bool = false
const PLATE: Color = Color(0.05, 0.05, 0.08, 0.72)
const PLATE_PAD: float = 10.0
## A lesson's line (issue #223), in place of a spell's: what to press for something other than
## a spell, as pieces in a row. Each piece is [what, value]: a few words, a key drawn as a key,
## a pad's button drawn as a button, or an arrow (its value the way it points, 1 or -1).
enum Piece { WORDS, KEY, PAD, ARROW }
var line: Array = []
## Which of a button's two drawings a player is shown (issue #236): the key, the pad's button,
## or both with "or" between, for a player who holds the keyboard and a pad. Set before the
## prompt is shown; `set_shows` also makes the next show lay the prompt out again.
enum Shows { BOTH, KEYS, PAD }
var shows: int = Shows.BOTH
## What the line shown was asked as: the stage compares it before building the pieces again.
var line_key: String = ""


## Sets which drawings are shown. A change hides the prompt, so its next show lays it out anew.
func set_shows(which: int) -> void:
	if which == shows:
		return
	shows = which
	visible = false


## A lesson's pieces for a player shown one kind of drawing only: of each "key or button", the
## key or the button alone. Every other piece stays.
static func only(pieces: Array, which: int) -> Array:
	if which == Shows.BOTH:
		return pieces
	var kept: Array = []
	var i: int = 0
	while i < pieces.size():
		var piece: Array = pieces[i]
		var is_pair: bool = (int(piece[0]) == Piece.KEY and i + 2 < pieces.size()
			and int(pieces[i + 1][0]) == Piece.WORDS and str(pieces[i + 1][1]) == OR
			and int(pieces[i + 2][0]) == Piece.PAD)
		if is_pair:
			kept.append(piece if which == Shows.KEYS else pieces[i + 2])
			i += 3
		else:
			kept.append(piece)
			i += 1
	return kept


## The prompt shown over a player's head: half as big again, and placed by the stage.
static func over_head() -> MotionPrompt:
	var prompt := MotionPrompt.new()
	prompt.arrow = 32.0
	prompt.font_size = 26
	prompt.height = 40.0
	prompt.placed_by_stage = true
	prompt.plate = true
	return prompt


## The word for a priced spell: "Super" for one that takes the whole bar, "Spell" otherwise.
static func word_for(move: Move, max_mana: int) -> String:
	return "Super" if move.mana_cost >= max_mana else "Spell"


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
	var new_word: String = word_for(move, fighter.max_mana)
	if visible and note.is_empty() and move.motion == motion and new_word == word and fighter.facing == facing:
		return
	note = ""
	line = []
	line_key = ""
	word = new_word
	motion = move.motion
	var half: int = motion.size() / 2
	twice = motion.size() >= 2 and motion.size() % 2 == 0 and motion.slice(0, half) == motion.slice(half)
	drawn = motion.slice(0, half) if twice else motion
	facing = fighter.facing
	visible = true
	size = Vector2(_width(), height)
	if not placed_by_stage:
		position.x = right_edge - size.x
	queue_redraw()


## Shows `text` alone, in the prompt's place and on its plate, until `show_for` is called again.
func show_note(text: String) -> void:
	if visible and note == text:
		return
	note = text
	line = []
	line_key = ""
	word = ""
	motion = PackedInt32Array()
	drawn = PackedInt32Array()
	twice = false
	visible = true
	size = Vector2(_text_width(note), height)
	queue_redraw()


## Shows a lesson's `pieces` in the prompt's place, under the name `lesson`, until `show_for` or
## `show_note` is called again. The same pieces again change nothing.
func show_line(lesson: String, pieces: Array, key: String = "") -> void:
	if visible and word == lesson and line == pieces:
		return
	note = ""
	line_key = key
	word = lesson
	line = pieces.duplicate(true)
	motion = PackedInt32Array()
	drawn = PackedInt32Array()
	twice = false
	visible = true
	size = Vector2(_line_width(), height)
	queue_redraw()


## How wide a piece is drawn.
func piece_width(piece: Array) -> float:
	match int(piece[0]):
		Piece.KEY:
			return _cap_size_of(str(piece[1])).x
		Piece.PAD:
			return _button_width(str(piece[1]))
		Piece.ARROW:
			return arrow
	return _text_width(str(piece[1]))


func _line_width() -> float:
	var width: float = 0.0
	for piece: Array in line:
		width += piece_width(piece) + GAP
	return maxf(width - GAP, 0.0)


## A pad's button is round when its name is one letter (a face button), and a pill as tall
## when it is longer (a trigger).
func _button_width(text: String) -> float:
	var side: float = _cap_size().y
	return side if text.length() <= 1 else maxf(_text_width(text) + font_size * 0.7, side)


func _cap_size_of(text: String) -> Vector2:
	return Vector2(maxf(_text_width(text) + font_size * 0.7, font_size * 1.3), font_size * 1.3)


func _font() -> Font:
	return ThemeDB.fallback_font


func _width() -> float:
	return cap_rect().end.x if shows == Shows.KEYS else button_rect().end.x


## Where the "+" starts: after the word, the arrows and the "x2".
func _plus_at() -> float:
	return _text_width(word) + GAP + drawn.size() * arrow + _twice_width() + GAP


## Where the key's cap is drawn.
func cap_rect() -> Rect2:
	return Rect2(Vector2(_plus_at() + _text_width(PLUS) + GAP, (height - _cap_size().y) / 2.0), _cap_size())


## Where the pad's button is drawn: a round one as tall as the cap, after the "or"; in the
## cap's place for a player shown the pad's button only.
func button_rect() -> Rect2:
	var side: float = _cap_size().y
	var at: float = cap_rect().position.x if shows == Shows.PAD else cap_rect().end.x + GAP + _text_width(OR) + GAP
	return Rect2(Vector2(at, (height - side) / 2.0), Vector2(side, side))


func _text_width(text: String) -> float:
	return _font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x


## The key cap: a little wider than its letter, and as tall as a line of text.
func _cap_size() -> Vector2:
	return Vector2(maxf(_text_width(key) + font_size * 0.7, font_size * 1.3), font_size * 1.3)


func _twice_width() -> float:
	return _font().get_string_size(TWICE, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x + GAP if twice else 0.0


func _draw() -> void:
	var font: Font = _font()
	if plate:
		draw_rect(Rect2(Vector2(-PLATE_PAD, -3.0), size + Vector2(PLATE_PAD * 2.0, 6.0)), PLATE)
	var baseline: float = height / 2.0 + font_size * 0.35
	if not note.is_empty():
		draw_string_outline(font, Vector2(0.0, baseline), note, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 6, OUTLINE)
		draw_string(font, Vector2(0.0, baseline), note, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, NOTE_INK)
		return
	if not line.is_empty():
		_draw_line(baseline)
		return
	var at: float = 0.0
	draw_string_outline(font, Vector2(at, baseline), word, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 6, OUTLINE)
	draw_string(font, Vector2(at, baseline), word, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, INK)
	at += font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x + GAP
	for step in drawn:
		var way: Vector2 = WAYS.get(step, Vector2.ZERO)
		way.x *= facing
		_arrow(Vector2(at + arrow / 2.0, height / 2.0), way.normalized())
		at += arrow
	if twice:
		draw_string_outline(font, Vector2(at + GAP * 0.5, baseline), TWICE, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 6, OUTLINE)
		draw_string(font, Vector2(at + GAP * 0.5, baseline), TWICE, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, INK)
		at += _twice_width()
	_text(PLUS, _plus_at(), baseline)
	var cap: Rect2 = cap_rect()
	var edge: float = maxf(2.0, font_size / 9.0)
	if shows != Shows.PAD:
		draw_rect(cap.grow(edge), OUTLINE)
		draw_rect(cap, INK)
		draw_rect(cap.grow(-edge), CAP)
		_text(key, cap.position.x + (cap.size.x - _text_width(key)) / 2.0, baseline)
	if shows == Shows.BOTH:
		_text(OR, cap.end.x + GAP, baseline)
	if shows == Shows.KEYS:
		return
	var button: Rect2 = button_rect()
	var ink: Color = PAD_INKS.get(pad, INK)
	var radius: float = button.size.x / 2.0
	draw_circle(button.get_center(), radius + edge, OUTLINE)
	draw_circle(button.get_center(), radius, ink)
	draw_circle(button.get_center(), radius - edge, CAP)
	_text(pad, button.position.x + (button.size.x - _text_width(pad)) / 2.0, baseline, ink)


func _text(text: String, at: float, baseline: float, ink: Color = INK) -> void:
	draw_string_outline(_font(), Vector2(at, baseline), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 6, OUTLINE)
	draw_string(_font(), Vector2(at, baseline), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, ink)


## One arrow centred on `centre`, pointing along `way`: dark underneath, then the ink.
func _arrow(centre: Vector2, way: Vector2) -> void:
	if way == Vector2.ZERO:
		return
	var thick: float = arrow / 22.0
	var half: float = arrow * 0.38
	var tail: Vector2 = centre - way * half
	var tip: Vector2 = centre + way * half
	var side: Vector2 = way.orthogonal() * half * 0.55
	var neck: Vector2 = tip - way * half * 0.8
	for pass_ in 2:
		var color: Color = OUTLINE if pass_ == 0 else INK
		var width: float = (8.0 if pass_ == 0 else 4.0) * thick
		var grow: float = 2.5 * thick if pass_ == 0 else 0.0
		draw_line(tail - way * grow * 0.5, neck, color, width)
		draw_colored_polygon(PackedVector2Array([tip + way * grow, neck + side + side.normalized() * grow - way * grow * 0.5, neck - side - side.normalized() * grow - way * grow * 0.5]), color)


## A lesson's pieces, left to right.
func _draw_line(baseline: float) -> void:
	var at: float = 0.0
	var edge: float = maxf(2.0, font_size / 9.0)
	for piece: Array in line:
		var width: float = piece_width(piece)
		var text: String = str(piece[1])
		match int(piece[0]):
			Piece.KEY:
				var cap := Rect2(Vector2(at, (height - _cap_size().y) / 2.0), Vector2(width, _cap_size().y))
				draw_rect(cap.grow(edge), OUTLINE)
				draw_rect(cap, INK)
				draw_rect(cap.grow(-edge), CAP)
				_text(text, at + (width - _text_width(text)) / 2.0, baseline)
			Piece.PAD:
				var ink: Color = PAD_INKS.get(text, INK)
				var radius: float = _cap_size().y / 2.0
				var left := Vector2(at + radius, height / 2.0)
				var right := Vector2(at + width - radius, height / 2.0)
				# A round button, or two of them joined into a pill: dark, then its colour, then dark inside.
				for layer: Array in [[radius + edge, OUTLINE], [radius, ink], [radius - edge, CAP]]:
					var r: float = layer[0]
					draw_circle(left, r, layer[1])
					if right.x > left.x:
						draw_circle(right, r, layer[1])
						draw_rect(Rect2(left.x, left.y - r, right.x - left.x, r * 2.0), layer[1])
				_text(text, at + (width - _text_width(text)) / 2.0, baseline, ink)
			Piece.ARROW:
				_arrow(Vector2(at + arrow / 2.0, height / 2.0), Vector2(signf(float(piece[1])), 0.0))
			_:
				_text(text, at, baseline)
		at += width + GAP
