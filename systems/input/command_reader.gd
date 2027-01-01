class_name CommandReader
## Recognises motion commands in a player's input history.

const QUARTER_CIRCLE_FORWARD: PackedInt32Array = [2, 3, 6]
const DEFAULT_WINDOW: int = 24  # ticks the whole motion may take
## No motion is read over more ticks than this, whatever its move asks. It was 30, the length
## of the input history until #106, and cut the super's 40 to 30 without a word: Ben's double
## quarter circles on a keyboard took 30 to 36 ticks, and none of a dozen cast it (2026-12-31).
## Now the longest any move asks, and `tests/spells_on_special_test.gd` holds the two together.
const LONGEST_WINDOW: int = 40


## True if the stick went through `motion` (numpad directions, relative to
## `facing`) in order within the `window` ticks that end `press_age` ticks back:
## the tick the button went down, which is this tick unless the press waited in
## the buffer or through a freeze (issue #106). What the stick did after the
## press does not count. Other positions in between are allowed. The same
## direction twice in a row in the motion means two separate taps: the stick
## has to leave it in between, so holding down is not "down, down".
## With `fresh` the stick must also come to the motion's first direction inside
## the window: a direction held since before it starts nothing. The Special
## button asks for that (issue #96), so that walking forward and then pressing
## down with it is not "forward, down-forward".
static func matches(input: PlayerInput, motion: PackedInt32Array, facing: int, window: int = DEFAULT_WINDOW, press_age: int = 0, fresh: bool = false) -> bool:
	if motion.is_empty():
		return true
	var step: int = 0
	var left_it: bool = true  # whether the stick has left the previous step's direction
	var oldest: int = mini(press_age + mini(window, LONGEST_WINDOW), PlayerInput.HISTORY) - 1
	# A motion that has already started a move is used up (see PlayerInput.use_motion).
	oldest = mini(oldest, input.unused_back())
	for ago in range(oldest, press_age - 1, -1):
		var direction: int = input.direction(facing, ago)
		if step > 0 and direction != motion[step - 1]:
			left_it = true
		if step == 0 and fresh and ago + 1 < PlayerInput.HISTORY and input.direction(facing, ago + 1) == motion[0]:
			continue  # still the hold from before: not the start of a motion
		if direction == motion[step] and (step == 0 or motion[step] != motion[step - 1] or left_it):
			step += 1
			left_it = false
			if step == motion.size():
				return true
	return false
