class_name Combat
extends RefCounted
## Resolves every hit, once per tick and in a fixed order: fighters in the order
## they were added, then projectiles (docs/architecture.md, section 7). Call
## resolve() after everything has moved this tick.

## A hit was settled, for a run's log (issue #172): who took it, whose it was (null for
## nobody), what it was (a move's id, a projectile's kind, a thrown body), whether it landed
## or was blocked, the health it cost, whether it killed, and whether it broke a guard or a
## shield. Emitted once the fight has dealt with the hit: nothing in the fight listens.
signal settled(target: Body, attacker: Body, cause: StringName, landed: bool, damage: int, killed: bool, broke: bool)
## What a hit of a projectile is called there, by Projectiles.Kind.
const PROJECTILE_CAUSES: Array[StringName] = [&"shot", &"burst", &"missile"]
const CARRY_CAUSE: StringName = &"thrown_body"
## And the hit of a dash that passes (issue #239).
const PASS_CAUSE: StringName = &"dash_pass"

var fighters: Array[Body] = []
var projectiles: Projectiles
var sparks: HitSparks
## Where a hit's art is played (issue #63): the stage's one-shot effects. Null, as in most
## tests, shows every hit as a drawn spark.
var impacts: Effects
## The art of a landed blow on a body that fights, of a blocked hit, and of the blow that kills.
## A hit that names its own (`HitBox.impact_art`) plays that in place of the first.
const HIT_ART: StringName = &"hit_blood"
const BLOCK_ART: StringName = &"hit_block"
const DEATH_ART: StringName = &"death_blood"
## The strongest shake asked for by this tick's hits, in pixels.
var shake: float = 0.0
## Ticks without landing a hit after which an attacker's combo count ends.
var combo_window: int = 90
## The shake a guard break gives (issue #72).
const BREAK_SHAKE: float = 12.0
## An impact on a weapon's point sits at least this far inside the target.
const IMPACT_DEPTH: float = 20.0
## What a launched body does to the small fry it flies into (issue #95, the knock-ons of #63):
## a jab's damage, a launch, and the flier's own speed as the push.
const CARRY: HitBox = preload("res://data/moves/crowd/carry.tres")
## A flier carries only when flying at least this fast along the lane: the heavy's uppercut
## sends a body up, not along, and bowls nobody.
var carry_min_speed: float = 6.0
## The share of the flier's speed the carried body flies off with. 1 means they fly together.
var carry_share: float = 1.0

## The carries' neighbour search (issue #116). Each lane is cut into cells this wide, in
## pixels, and a body is listed in every cell its hurt box touches.
const CARRY_CELL: float = 128.0
const CARRY_PER_PX: float = 1.0 / CARRY_CELL
## Lists are kept for this many cells along a lane and this many lanes. Cells and lanes
## past that share the lists of the first ones (cell 256 with cell 0, lane 8 with lane 0),
## which can only offer a flier a body it then fails to reach. Both are powers of two.
const CARRY_CELLS: int = 256
const CARRY_ROWS: int = 8
## A hurt box whose edges are further out than this, or are no number at all, has no cell.
const CARRY_FAR: float = 1.0e12

var _tick: int = 0
var _combo: Dictionary[Body, int] = {}
var _last_hit: Dictionary[Body, int] = {}
## Per lane and cell, the bodies listed there, as a linked list: the last entry made in
## the cell, then for each entry the one made before it in that cell (-1 ends a list) and
## the body it is for, as its number in `fighters`.
var _carry_head: PackedInt32Array = PackedInt32Array()
var _carry_next: PackedInt32Array = PackedInt32Array()
var _carry_who: PackedInt32Array = PackedInt32Array()
var _carry_entries: int = 0
## Bodies a carry left with a hurt box that has no cell: offered to every flier.
var _carry_loose: PackedInt32Array = PackedInt32Array()
## The bodies offered to the flier being looked at, lowest-numbered first.
var _carry_found: PackedInt32Array = PackedInt32Array()


## Called when a hit that heals touches a body that is down (issue #240), with the body, the
## heal's amount and who sent it: the stage sets it, to raise a downed player.
var on_heal_downed: Callable = Callable()


func resolve() -> void:
	_tick += 1
	shake = 0.0
	_resolve_moves()
	_resolve_healing_boxes()
	_resolve_passes()
	if projectiles != null:
		_resolve_projectiles()
	_resolve_carries()


## The push a projectile gives: away from a burst's centre, along a missile's or fireball's flight.
func _projectile_direction(i: int, target: Body) -> int:
	if projectiles.kind(i) == Projectiles.Kind.BURST:
		return 1 if target.x >= projectiles.rect(i).get_center().x else -1
	return projectiles.direction(i)


## A body in the air after a launch, flying along its lane, bowls over the small fry
## of its own team it flies into (issue #95): each takes the carry hit with the
## flier's speed as its push, so they fly on together and the next one is carried
## in turn. Credited to whoever launched the flier. Each body once per flight.
##
## The rule is the one of `_resolve_carries_pairwise` below: the fliers in the order of
## `fighters`, each against every body in that order. This lands the same carries in the
## same order without checking every flier against the whole crowd (issue #116). At the
## tick's first flier, before anything has been carried, every body is listed by lane in
## the cells its hurt box touches, where it is drawn (its `position`, which can be far
## from its `x`). A flier is then offered only the bodies listed in the cells its own box
## touches, lowest-numbered first: two boxes that overlap share a cell, so nobody it could
## carry is left out, and each body offered is put to the same checks as in the plain
## way, as the body is at that moment. The only thing that changes a body in here is the
## carry it takes, which turns it round and draws it at its `x`: so a carried body is
## listed again where the hit left it, for the fliers that come after.
func _resolve_carries() -> void:
	var indexed: bool = false
	for flier in fighters:
		if flier.state != Body.State.LAUNCHED or flier.hitstop > 0 or not flier.fights():
			continue
		var speed: float = flier.flight_speed()
		if absf(speed) < carry_min_speed:
			continue
		if not indexed:
			if not _index_carries():
				# A body with no cell: the plain way, which needs none. Nothing has been carried yet.
				_resolve_carries_pairwise()
				return
			indexed = true
		var direction: int = 1 if speed > 0.0 else -1
		var box: Rect2 = flier.hurt_rect()
		var launcher: Body = flier.hit_by if flier.hit_by != null and is_instance_valid(flier.hit_by) else null
		var last: int = -1
		for at in _find_carries(box, flier.lane):
			var number: int = _carry_found[at]
			if number == last:
				continue  # listed in two of the cells
			last = number
			var target: Body = fighters[number]
			if target == flier or target.team != flier.team or target.lane != flier.lane or not target.can_be_carried():
				continue
			if target.state == Body.State.LAUNCHED or not target.can_be_hit() or flier.carried.has(target):
				continue
			if (target.x - flier.x) * direction <= 0.0:
				continue  # behind the flier: it is the ones ahead that get bowled
			var hurt: Rect2 = target.hurt_rect()
			if not box.intersects(hurt):
				continue
			flier.carried.append(target)
			var hit: HitBox = CARRY.duplicate()
			hit.knockback = absf(speed) * carry_share
			target.hit_by = launcher
			var was_alive: bool = not target.is_dying()
			var health_before: int = target.health
			target.take_hit(hit, direction)
			settled.emit(target, launcher, CARRY_CAUSE, true, health_before - target.health, was_alive and target.is_dying(), false)
			flier.hitstop = maxi(flier.hitstop, hit.hitstop)
			shake = maxf(shake, hit.shake)
			_show_hit(target, hit, box.intersection(hurt).get_center(), was_alive and target.is_dying(), 24.0)
			Sounds.play(&"hit")
			if launcher != null and launcher.team != target.team:
				_count(launcher)
			# Where the hit left it, for the next fliers. With no cell there, they all get it.
			if not _list_carry(number, target):
				_carry_loose.append(number)


## Lists every body in the cells its hurt box touches (those that can't be carried too:
## asking each costs more than listing the few). False when one of them has no cell.
func _index_carries() -> bool:
	if _carry_head.size() != CARRY_ROWS * CARRY_CELLS:
		_carry_head.resize(CARRY_ROWS * CARRY_CELLS)
	_carry_head.fill(-1)
	_carry_entries = 0
	if not _carry_loose.is_empty():
		_carry_loose.clear()
	for number in fighters.size():
		if not _list_carry(number, fighters[number]):
			return false
	return true


## Lists `body`, number `number` of `fighters`, in the cells of its lane that its hurt box
## touches as it is drawn now. An earlier listing stays: a body offered where it no longer
## is fails the checks. False when the box has no cell.
func _list_carry(number: int, body: Body) -> bool:
	var hurt: Rect2 = body.hurt_rect()
	# The very edges `Rect2.intersects` compares, so the cells need no margin for rounding.
	var left: float = hurt.position.x
	var right: float = hurt.end.x
	if right < left:
		left = right
		right = hurt.position.x
	if not (left > -CARRY_FAR and right < CARRY_FAR):
		return false
	var first: int = floori(left * CARRY_PER_PX)
	var cells: int = mini(floori(right * CARRY_PER_PX) - first + 1, CARRY_CELLS)
	if _carry_entries + cells > _carry_next.size():
		_carry_next.resize((_carry_entries + cells) * 2)
		_carry_who.resize(_carry_next.size())
	var row: int = (body.lane & (CARRY_ROWS - 1)) * CARRY_CELLS
	for c in cells:
		var cell: int = row + ((first + c) & (CARRY_CELLS - 1))
		_carry_next[_carry_entries] = _carry_head[cell]
		_carry_who[_carry_entries] = number
		_carry_head[cell] = _carry_entries
		_carry_entries += 1
	return true


## Puts in `_carry_found` the bodies listed in the cells of `lane` that `box` touches, and
## the loose ones, lowest-numbered first; a body listed twice is there twice. Returns how
## many. A box with no cell is offered everybody, as in the plain way.
func _find_carries(box: Rect2, lane: int) -> int:
	var left: float = box.position.x
	var right: float = box.end.x
	if right < left:
		left = right
		right = box.position.x
	var found: int = 0
	if not (left > -CARRY_FAR and right < CARRY_FAR):
		found = fighters.size()
		if _carry_found.size() != found:
			_carry_found.resize(found)
		for number in found:
			_carry_found[number] = number
		return found
	var room: int = _carry_found.size()
	var first: int = floori(left * CARRY_PER_PX)
	var cells: int = mini(floori(right * CARRY_PER_PX) - first + 1, CARRY_CELLS)
	var row: int = (lane & (CARRY_ROWS - 1)) * CARRY_CELLS
	for c in cells:
		var entry: int = _carry_head[row + ((first + c) & (CARRY_CELLS - 1))]
		while entry >= 0:
			if found == room:
				room = room * 2 + 16
				_carry_found.resize(room)
			_carry_found[found] = _carry_who[entry]
			found += 1
			entry = _carry_next[entry]
	for number in _carry_loose:
		if found == room:
			room = room * 2 + 16
			_carry_found.resize(room)
		_carry_found[found] = number
		found += 1
	if found > 0:
		# Cut to what was found, so the sort puts exactly those in order.
		_carry_found.resize(found)
		_carry_found.sort()
	return found


## The carries, plainly: every flier against every body, in the order of `fighters`. What
## `_resolve_carries` must do, exactly. It costs the fliers times the crowd, so it only
## runs when a body's hurt box has no cell, and in the test that compares the two
## (tests/carries_linear_test.gd).
func _resolve_carries_pairwise() -> void:
	for flier in fighters:
		if flier.state != Body.State.LAUNCHED or flier.hitstop > 0 or not flier.fights():
			continue
		var speed: float = flier.flight_speed()
		if absf(speed) < carry_min_speed:
			continue
		var direction: int = 1 if speed > 0.0 else -1
		var box: Rect2 = flier.hurt_rect()
		var launcher: Body = flier.hit_by if flier.hit_by != null and is_instance_valid(flier.hit_by) else null
		for target in fighters:
			if target == flier or target.team != flier.team or target.lane != flier.lane or not target.can_be_carried():
				continue
			if target.state == Body.State.LAUNCHED or not target.can_be_hit() or flier.carried.has(target):
				continue
			if (target.x - flier.x) * direction <= 0.0:
				continue  # behind the flier: it is the ones ahead that get bowled
			var hurt: Rect2 = target.hurt_rect()
			if not box.intersects(hurt):
				continue
			flier.carried.append(target)
			var hit: HitBox = CARRY.duplicate()
			hit.knockback = absf(speed) * carry_share
			target.hit_by = launcher
			var was_alive: bool = not target.is_dying()
			var health_before: int = target.health
			target.take_hit(hit, direction)
			settled.emit(target, launcher, CARRY_CAUSE, true, health_before - target.health, was_alive and target.is_dying(), false)
			flier.hitstop = maxi(flier.hitstop, hit.hitstop)
			shake = maxf(shake, hit.shake)
			_show_hit(target, hit, box.intersection(hurt).get_center(), was_alive and target.is_dying(), 24.0)
			Sounds.play(&"hit")
			if launcher != null and launcher.team != target.team:
				_count(launcher)


func _resolve_moves() -> void:
	# Find every hit before applying any, so two fighters who hit each other
	# on the same tick both land.
	var attackers: Array[Body] = []
	var targets: Array[Body] = []
	var hits: Array[HitBox] = []
	var points: PackedVector2Array = PackedVector2Array()
	# The move each hit is of, kept now: a body hit first has no move by the time its own lands.
	var causes: Array[StringName] = []
	for attacker in fighters:
		if not attacker.is_attacking():
			continue
		var first: int = hits.size()
		var limited: bool = false
		for target in fighters:
			if not _can_hit(attacker.team, attacker.lane, target):
				continue
			var hurt: Rect2 = target.hurt_rect()
			for box in attacker.move.hit_boxes:
				if box.heals or attacker.has_hit(target, box.group) or (box.grounded_only and target.is_off_the_ground()):
					continue  # a box that heals is for its own side (`_resolve_healing_boxes`)
				if box.active_on(attacker.move_frame) and attacker.hit_rect(box).intersects(hurt):
					attackers.append(attacker)
					targets.append(target)
					hits.append(box)
					points.append(impact_point(attacker, box, hurt))
					causes.append(attacker.move.id)
					limited = limited or box.max_targets > 0
					break
		if limited:
			_keep_nearest(attacker, first, attackers, targets, hits, points, causes)
	# Under a buff (issue #239) a fighter's hits land as it deals them now.
	for i in hits.size():
		hits[i] = _dealt(attackers[i], hits[i])

	# The attacker freezes once per swing, for the longest hitstop it landed. A
	# blocked hit freezes for less.
	var freeze: Dictionary[Body, int] = {}
	for i in hits.size():
		attackers[i].mark_hit(targets[i], hits[i].group)
		var stop: int = targets[i].blocked_hitstop(hits[i]) if targets[i].blocks_hit(hits[i], push_direction(attackers[i], targets[i], hits[i])) else hits[i].hitstop
		freeze[attackers[i]] = maxi(freeze.get(attackers[i], 0), stop)
	for i in hits.size():
		if not _land(targets[i], hits[i], push_direction(attackers[i], targets[i], hits[i]), points[i], attackers[i], causes[i]):
			continue  # blocked: the swing has touched, not landed (issue #105)
		attackers[i].swing_landed = true
		if targets[i].fights():
			_count(attackers[i])
			attackers[i].on_hit_landed(hits[i])
	for attacker: Body in freeze:
		if not attacker.swing_froze:
			attacker.swing_froze = true
			attacker.hitstop = maxi(attacker.hitstop, freeze[attacker])


## The boxes that heal (issue #238), of every move being played: each gives its damage back,
## once a swing, to the bodies of its user's team it touches in its user's lane, the user
## included. The touch is marked as any box's is; nothing lands, so nobody is freed or paid.
func _resolve_healing_boxes() -> void:
	for healer in fighters:
		if not healer.is_attacking():
			continue
		for box in healer.move.hit_boxes:
			if not box.heals or not box.active_on(healer.move_frame):
				continue
			var reach: Rect2 = healer.hit_rect(box)
			for target in fighters:
				if target.team != healer.team or target.lane != healer.lane or healer.has_hit(target, box.group):
					continue
				if reach.intersects(target.hurt_rect()):
					healer.mark_hit(target, box.group)
					_heal(target, box, healer)


## A projectile that heals (issue #238, the caster's heal): every body of its team it
## touches in the lanes it reaches, its sender included, once each. It goes on through
## them all and is never spent. A body no hit can reach (on the floor, in a dash) is
## healed all the same.
func _resolve_healing_projectile(i: int, hit: HitBox) -> void:
	var box: Rect2 = projectiles.rect(i)
	for target in fighters:
		if target.team != projectiles.team(i) or not projectiles.reaches_lane(i, target.lane) or projectiles.has_hit(i, target):
			continue
		if box.intersects(target.hurt_rect()):
			projectiles.mark_hit(i, target)
			_heal(target, hit, projectiles.owner_of(i))


## Gives `target` the damage of a hit that heals back as health, up to its maximum. No
## stun, freeze, push or shake, and nothing counted: it is not a hit taken. A body that is
## down gets no health here: whoever runs the fight is told, and raises it if it can be
## (issue #240: a downed player gets up with the heal's amount).
func _heal(target: Body, hit: HitBox, by: Body = null) -> void:
	if target.state == Body.State.DEAD:
		if on_heal_downed.is_valid():
			on_heal_downed.call(target, hit.damage, by)
	elif target.max_health > 0:
		target.health = maxi(target.health, mini(target.health + hit.damage, target.max_health))


## Cuts the hits found this tick for `attacker`, listed from `first` on, down to what its
## boxes allow (issue #239): a box that names a number of targets lands on that many a swing
## at most, those it touched on earlier ticks counted, the nearest to the attacker along the
## lane first, and of two as near the one found first.
func _keep_nearest(attacker: Body, first: int, attackers: Array[Body], targets: Array[Body], hits: Array[HitBox], points: PackedVector2Array, causes: Array[StringName]) -> void:
	var dropped: PackedInt32Array = PackedInt32Array()
	var looked_at: Array[HitBox] = []
	for i in range(first, hits.size()):
		var box: HitBox = hits[i]
		if box.max_targets <= 0 or looked_at.has(box):
			continue
		looked_at.append(box)
		var room: int = box.max_targets
		for group in attacker.swing_groups:
			if group == box.group:
				room -= 1
		# This box's hits, nearest first.
		var found: PackedInt32Array = PackedInt32Array()
		for j in range(i, hits.size()):
			if hits[j] != box:
				continue
			var at: int = found.size()
			while at > 0 and absf(targets[found[at - 1]].x - attacker.x) > absf(targets[j].x - attacker.x):
				at -= 1
			found.insert(at, j)
		for n in range(maxi(room, 0), found.size()):
			dropped.append(found[n])
	dropped.sort()
	for n in range(dropped.size() - 1, -1, -1):
		attackers.remove_at(dropped[n])
		targets.remove_at(dropped[n])
		hits.remove_at(dropped[n])
		points.remove_at(dropped[n])
		causes.remove_at(dropped[n])


## `hit` as `attacker` deals it now: a fighter under a buff hits harder (issue #239).
func _dealt(attacker: Body, hit: HitBox) -> HitBox:
	var fighter: Fighter = attacker as Fighter
	return fighter.buffed(hit) if fighter != null else hit


## A fighter in a dash that passes (issue #239, `Fighter.passing`) hits each enemy it goes
## through in its lane with its `dash_hit`, once a dash: bodies of the crowd, so no barrel,
## and no big body either. The boss and the dummies were never held at a player, so a dash
## passes nothing there; and a free hit with its stun every dash would never let one act.
## The hit pushes the way the dash goes, so a shield facing the dash holds it. It is the
## fighter's own hit, for its combo and its mana, and the dash does not freeze for it.
func _resolve_passes() -> void:
	for body in fighters:
		var passer: Fighter = body as Fighter
		if passer == null or not passer.passing():
			continue
		var box: Rect2 = passer.hurt_rect()
		var hit: HitBox = passer.buffed(passer.dash_hit)
		for target in fighters:
			if not target is CrowdBody or not _can_hit(passer.team, passer.lane, target) or not target.fights() or passer.pass_targets.has(target):
				continue
			var hurt: Rect2 = target.hurt_rect()
			if not box.intersects(hurt):
				continue
			passer.pass_targets.append(target)
			if _land(target, hit, passer.dodge_direction, box.intersection(hurt).get_center(), passer, PASS_CAUSE):
				_count(passer)
				passer.on_hit_landed(hit)


func _resolve_projectiles() -> void:
	var i: int = projectiles.count() - 1
	while i >= 0:
		var hit: HitBox = projectiles.hit(i)
		if hit != null and hit.heals:
			_resolve_healing_projectile(i, hit)
		elif hit != null:
			var box: Rect2 = projectiles.rect(i)
			var spent: bool = false
			for target in fighters:
				var in_lane: bool = projectiles.reaches_lane(i, target.lane)
				if target.team == projectiles.team(i) or not in_lane or not target.can_be_hit() or projectiles.has_hit(i, target):
					continue
				if hit.grounded_only and target.is_off_the_ground():
					continue  # it runs over the ground, under a body in the air
				var after: Body = projectiles.target_of(i)
				if after != null and after != target:
					continue  # a missile flies through the others to the one it is after
				if box.intersects(target.hurt_rect()):
					var direction: int = _projectile_direction(i, target)
					var caster: Body = projectiles.owner_of(i)
					if caster == null:
						# A projectile with no owner (a test's) counts for the first body of its team.
						for body in fighters:
							if body.team == projectiles.team(i):
								caster = body
								break
					var landed: bool = _land(target, _dealt(caster, hit), direction, box.intersection(target.hurt_rect()).get_center(), caster, PROJECTILE_CAUSES[projectiles.kind(i)])
					if landed and target.fights():
						if caster != null:
							_count(caster)
							caster.on_hit_landed(hit)
					if projectiles.pierces(i):
						projectiles.mark_hit(i, target)  # and on it goes
					else:
						spent = true
						break
			if spent:
				projectiles.spend(i)  # and it is drawn on for a moment if it has hardly been seen
		i -= 1



## Where a landed hit shows its impact. A box that names its weapon's point shows it there, kept
## between the face of the target the attacker sees (a little way in) and the target's middle, and
## inside the height they share. Any other box shows it at the middle of the overlap.
static func impact_point(attacker: Body, box: HitBox, hurt: Rect2) -> Vector2:
	var overlap: Rect2 = attacker.hit_rect(box).intersection(hurt)
	if box.impact == Vector2.ZERO:
		return overlap.get_center()
	var tip: Vector2 = attacker.position + Vector2(box.impact.x * attacker.facing, box.impact.y) * attacker.depth_scale
	var middle: float = hurt.get_center().x
	# The face the attacker sees: the near one, which for a box that pushes away (issue #142)
	# is on the attacker's back side when the target stands behind.
	var side: int = attacker.facing
	if box.away and middle != attacker.position.x:
		side = 1 if middle > attacker.position.x else -1
	var face: float = hurt.position.x if side > 0 else hurt.end.x
	face = move_toward(face, middle, IMPACT_DEPTH)
	return Vector2(clampf(tip.x, minf(face, middle), maxf(face, middle)), clampf(tip.y, overlap.position.y, overlap.end.y))


## How many hits `attacker` has landed in a row, on any targets, with no gap
## longer than combo_window. 0 once the window has passed.
func combo_of(attacker: Body) -> int:
	if _tick - _last_hit.get(attacker, -combo_window * 2) > combo_window:
		return 0
	return _combo.get(attacker, 0)


func _count(attacker: Body) -> void:
	_combo[attacker] = 1 if _tick - _last_hit.get(attacker, -combo_window * 2) > combo_window else _combo.get(attacker, 0) + 1
	_last_hit[attacker] = _tick


## The way a melee hit of `box` pushes `target`, and the side a guard must face to stop it:
## the way the attacker faces, or for a box that pushes away, the side of the attacker the
## target is on. A target on the attacker's own x goes the way the attacker faces.
static func push_direction(attacker: Body, target: Body, box: HitBox) -> int:
	if not box.away or target.x == attacker.x:
		return attacker.facing
	return 1 if target.x > attacker.x else -1


## Shows a landed hit at `at` (issue #63). The hit's own impact if it names one; on a body
## that fights, the blood burst when it names none, and the blood death for the blow that
## `killed`, whatever it names, unless the blow set the body on fire: then its burning death is
## the one shown. With nothing to play (no impacts given, a barrel), the drawn
## spark of size `spark`. Only drawing: nothing in the fight reads it.
func _show_hit(target: Body, hit: HitBox, at: Vector2, killed: bool, spark: float) -> void:
	var named: EffectSheet = null
	var own: EffectSheet = null
	if impacts != null:
		named = Vfx.sheet(hit.impact_art)
		if target.is_burning() and killed:
			pass  # its burning death is the death shown
		elif target.fights() and (killed or named == null):
			own = Vfx.sheet(DEATH_ART if killed else HIT_ART)
	if named != null:
		impacts.spawn(named, at, 1, target.depth_scale)
	if own != null:
		impacts.spawn(own, at, 1, target.depth_scale)
	if named == null and own == null and sparks != null:
		sparks.spawn(at, spark)


## Shows a blocked hit at `at`: the block's clang, or the drawn spark with no impacts given.
func _show_block(target: Body, at: Vector2, spark: float) -> void:
	var clang: EffectSheet = Vfx.sheet(BLOCK_ART) if impacts != null else null
	if clang != null:
		impacts.spawn(clang, at, 1, target.depth_scale)
	elif sparks != null:
		sparks.spawn(at, spark, true)


func _can_hit(team: int, lane: int, target: Body) -> bool:
	return target.team != team and target.lane == lane and target.can_be_hit()


## `attacker` is whose hit it is (a swinger, a projectile's caster), remembered on the
## target for the carries' credit; null for nobody. True when the hit landed, false when
## the target blocked it. Asked once, here, before the block drains the bar: this answer
## is what "landed" means for the pay, the combo count and the free rule (issue #105).
## `cause` names the hit for a log (see `settled`).
func _land(target: Body, hit: HitBox, direction: int, at: Vector2, attacker: Body = null, cause: StringName = &"") -> bool:
	if target.blocks_hit(hit, direction):
		target.take_block(hit, direction)
		_show_block(target, at, 20.0 + hit.hitstop * 3.0)
		Sounds.play(&"block")
		settled.emit(target, attacker, cause, false, 0, false, false)
		return false
	var was_alive: bool = not target.is_dying()
	var health_before: int = target.health
	var broke_before: bool = target.just_broke
	target.hit_by = attacker
	target.take_hit(hit, direction)
	shake = maxf(shake, BREAK_SHAKE if target.just_broke else hit.shake)
	_show_hit(target, hit, at, was_alive and target.is_dying(), 30.0 + hit.hitstop * 6.0)
	# The sound of it (issue #65): a break, a kill, or a hit by its weight.
	if target.just_broke:
		Sounds.play(&"guard_break")
	elif target.fights():
		Sounds.play(&"hit_heavy" if hit.launch > 0.0 or hit.damage >= 18 else &"hit")
		if was_alive and target.is_dying():
			Sounds.play(&"death")
	settled.emit(target, attacker, cause, true, health_before - target.health, was_alive and target.is_dying(), target.just_broke and not broke_before)
	return true
