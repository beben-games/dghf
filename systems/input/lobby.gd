class_name Lobby
extends RefCounted
## Where players join (issue #59): one PlayerInput per player index not yet in
## the fight, ticked every tick. A source that shows any button joins its player,
## and its PlayerInput is handed over with that press already swallowed, so the
## fighter that takes it does not swing on its first tick. Since issue #236 a
## player waits on a Seat, and the first device to press sits on the lowest free
## one: no device belongs to a player before that. A test gives Scripted sources.

var _waiting: Dictionary[int, PlayerInput] = {}
var _seats: Dictionary[int, InputSource.Seat] = {}


## Watches `source` for player `player`, until it joins. `open_seat` is the seat `source`
## reads, when a device may still sit there (`source` can be the seat itself, or a tape of it).
func add(player: int, source: InputSource, open_seat: InputSource.Seat = null) -> void:
	_waiting[player] = PlayerInput.new(player, source)
	if open_seat != null:
		_seats[player] = open_seat
	else:
		_seats.erase(player)


## Sits `device`, read through `source`, on the lowest waiting player whose seat is free, and
## returns that player; 0 when there is none. `first` is what the device shows this tick. The
## player joins on the next `tick`, as any source that shows a button does.
func seat(device: int, source: InputSource, first: int = -1) -> int:
	for player in waiting():
		var place: InputSource.Seat = _seats.get(player)
		if place != null and not place.taken():
			place.sit(device, source, first)
			return player
	return 0


## The player indices still waited for, lowest first.
func waiting() -> Array[int]:
	var players: Array[int] = []
	players.assign(_waiting.keys())
	players.sort()
	return players


## Once a tick. Returns the inputs of the players who joined this tick, lowest
## index first, and stops waiting for them. With `open` false every input is
## still read, so a replay's tape keeps its length, but nobody joins (a fight
## that is over).
func tick(open: bool = true) -> Array[PlayerInput]:
	var joined: Array[PlayerInput] = []
	for player in waiting():
		var input: PlayerInput = _waiting[player]
		input.tick()
		if input.mask() == 0 or not open:
			continue
		for bit: int in Buttons.NAMES:
			input.consume(bit)
		joined.append(input)
		_waiting.erase(player)
		_seats.erase(player)
	return joined
