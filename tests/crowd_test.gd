extends SceneTree
## Checks the crowd (issue #48): the director's pool, spacing and attack
## tokens, the small fry's walk and jab, their deaths, and the player's health.
## Run: godot --headless --path . -s tests/crowd_test.gd
## Exits with 1 if any check fails.

const LANES: PackedFloat32Array = [900.0, 950.0, 1000.0]
const SCALES: PackedFloat32Array = [0.8, 1.0, 1.2]
const A: int = Buttons.LIGHT

var _failures: int = 0
var _combat: Combat
var _projectiles: Projectiles
var _crowd: CrowdDirector
var _player: Fighter
var _made_other: Fighter


func _initialize() -> void:
	_test_spawn_and_approach()
	_test_tokens_and_damage()
	_test_a_body_hit_in_its_swing_swings_again()
	_test_bodies_hit_in_their_swings_do_not_silence_the_crowd()
	_test_a_body_hit_before_its_swing_begins_gives_the_token_back()
	_test_death_and_pool()
	_test_player_dies()
	_test_spacing()
	_test_follow_across_lanes()
	_test_surround()
	_test_passive_crowd()
	_test_players_are_walls()
	_test_surround_goes_through_the_lanes()
	_test_held_back_by_another_player_goes_round()
	_test_taunt_pulls_the_crowd_into_the_lane()
	_test_taunt_draws_targets_from_another_player()
	_test_a_taunted_body_wears_the_mark()
	_free_all()
	print("%d failed" % _failures if _failures else "all passed")
	quit(1 if _failures else 0)


func _free_all() -> void:
	if _player != null:
		_player.free()
	if _crowd != null:
		_crowd.free()
	if _projectiles != null:
		_projectiles.free()
	_player = null
	_crowd = null
	_projectiles = null


## A player in the middle lane at `x`, fed `samples`, and an empty crowd aimed at it.
func _fight(x: float = 960.0, samples: Array = []) -> void:
	_free_all()
	_projectiles = Projectiles.new()
	_combat = Combat.new()
	_combat.projectiles = _projectiles
	_player = Fighter.new()
	_player.max_health = 100
	_player.bounds = Vector2(120.0, 1800.0)
	_player.moves = [load("res://data/moves/poc/light.tres"), load("res://data/moves/poc/heavy.tres")]
	_player.projectiles = _projectiles
	_player.setup(PlayerInput.new(1, InputSource.Scripted.new(PackedInt32Array(samples))), LANES, 1, x)
	_player.set_lanes(LANES, SCALES)
	_crowd = CrowdDirector.new()
	_crowd.setup(LANES, SCALES, _player.bounds)
	_crowd.targets = [_player]


func _run(ticks: int) -> void:
	for i in ticks:
		_player.tick()
		_crowd.tick()
		_combat.fighters = [_player]
		_combat.fighters.append_array(_crowd.alive())
		_projectiles.tick(_combat.fighters)
		_combat.resolve()


func _check(condition: bool, what: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAILED: " + what)


## The mark over an enemy caught by a taunt (issue #63; Ben, 2026-12-31: "the lys flowers on the
## enemies"): who wears it, and where the crowd's renderer draws it. Drawing only.
func _test_a_taunted_body_wears_the_mark() -> void:
	var mark: EffectSheet = Vfx.sheet(&"jeanne_taunt_mark")
	_check(mark != null and mark.frames == 8 and mark.columns == 3 and mark.ticks == 6 and mark.cell == Vector2(29.0, 24.0), "the lys mark is 8 frames of 29 by 24 in rows of 3, 100 ms each")
	if mark == null:
		return
	_check(mark.anchor == Vector2(16.0, 13.0), "anchored on the middle of the flower (%s)" % mark.anchor)
	# Twelve ticks with her guard down, then held: the crowd has its target before she taunts.
	var samples: Array[int] = _repeat(0, 12)
	samples.append_array(_repeat(Buttons.GUARD, 800))
	_fight(1500.0, samples)
	_player.taunts = true
	_player.max_guard = 100
	_player.guard = 100
	_player.facing = -1
	_player.lane = 2
	_player.set_lanes(LANES, SCALES)
	_crowd.taunt_mark = mark
	var hood: CrowdKind = load("res://data/enemies/small_fry.tres")
	var near: CrowdBody = _crowd.spawn(2, 1100.0, 1, hood)
	var far: CrowdBody = _crowd.spawn(2, 1500.0 - _crowd.taunt_range - 300.0, 1, hood)
	var back: CrowdBody = _crowd.spawn(0, 1750.0, -1, hood)
	var knife: CrowdBody = _crowd.spawn(2, 1000.0, 1, load("res://data/enemies/fast.tres"))
	var renderer: CrowdRenderer = _crowd.renderers[2]
	_run(8)
	_check(near.target == _player and not _player.taunting(), "with her guard down the crowd is after her all the same")
	_check(not _crowd.answers_taunt(near) and not renderer.wears_taunt_mark(near) and renderer.taunt_mark_rects().is_empty(), "and nobody wears the mark")
	_run(_crowd.think_every + 6)
	_check(_player.taunting(), "the knight holds a guard that taunts")
	_check(_crowd.answers_taunt(near) and _crowd.answers_taunt(back), "a body the taunt draws wears it, in her lane or another")
	# The fight sends every body that is after her into her lane, however far: the range only
	# chooses between players. So the mark is on him too.
	_check(absf(far.x - _player.x) > _crowd.taunt_range and _crowd.answers_taunt(far) and renderer.wears_taunt_mark(far), "one past the taunt's range is drawn in by the fight, and wears it too (%.0f away)" % absf(far.x - _player.x))
	# What a renderer draws: its own lane's marks, and none on the pass that flashes a hit white.
	_check(renderer.taunt_mark_rects().size() == 3 and _crowd.renderers[0].taunt_mark_rects().size() == 1 and _crowd.renderers[1].taunt_mark_rects().is_empty(), "each lane's renderer draws its own men's marks (%d, %d, %d)" % [_crowd.renderers[0].taunt_mark_rects().size(), _crowd.renderers[1].taunt_mark_rects().size(), renderer.taunt_mark_rects().size()])
	_check(renderer.taunt_mark_rects().has(renderer.taunt_mark_rect(near, mark)), "each where that man's mark goes")
	var flash: CrowdRenderer = renderer.get_child(0)
	near.flash_ticks = 4
	_check(flash.flash_pass and flash.taunt_mark_rects().is_empty(), "the pass that flashes a hit man white draws no mark")
	near.flash_ticks = 0
	# Where: the flower's middle on his own middle, its foot ten pixels over a head 226 over his
	# feet, at the mark's own size whatever the lane, on whole pixels. A negative width draws
	# mirrored in the same place, as the bodies' own sprites are.
	var drawn: Rect2 = renderer.taunt_mark_rect(near, mark)
	_check(drawn.size.abs() == mark.cell, "at its own size (%s)" % drawn.size)
	_check(drawn.position == drawn.position.floor(), "on whole pixels (%s)" % drawn.position)
	var foot: float = near.position.y - 236.0 * near.depth_scale
	_check(absf(drawn.position.y + mark.cell.y - foot) < 1.0, "its foot ten pixels over his head: %.1f for %.1f" % [drawn.position.y + mark.cell.y, foot])
	# Its sparkle drifts off to the left in the sheet: mirrored when she is on his right, so it
	# drifts towards her, with the flower's middle still on him.
	_check(drawn.size.x < 0.0 and absf(drawn.position.x + (mark.cell.x - mark.anchor.x) - near.position.x) < 1.0, "she is on his right: mirrored, the flower's middle still on him (%s for %.1f)" % [drawn, near.position.x])
	var back_rect: Rect2 = _crowd.renderers[0].taunt_mark_rect(back, mark)
	_check(back_rect.size == mark.cell and absf(back_rect.position.x + mark.anchor.x - back.position.x) < 1.0, "she is on his left: as the sheet has it, its middle on him (%s for %.1f)" % [back_rect, back.position.x])
	_check(back.depth_scale < near.depth_scale and absf(back_rect.end.y - (back.position.y - 236.0 * back.depth_scale)) < 1.0, "a man in a back lane wears the same mark, over his own smaller head (%s)" % back_rect)
	# The knife man is drawn at 0.88 of the others: his head is lower, and so is his mark.
	var knife_rect: Rect2 = renderer.taunt_mark_rect(knife, mark)
	_check(is_equal_approx(knife.kind.scale, 0.88) and absf(knife_rect.position.y + mark.cell.y - (knife.position.y - (226.0 * 0.88 + 10.0) * knife.depth_scale)) < 1.0, "a smaller kind wears it lower (%s)" % knife_rect)
	# A frame every six ticks of the crowd's clock, the whole crowd the same one.
	var before: int = renderer.taunt_mark_frame(mark)
	_run(mark.ticks)
	_check(renderer.taunt_mark_frame(mark) == (before + 1) % mark.frames, "a frame every six ticks (%d then %d)" % [before, renderer.taunt_mark_frame(mark)])
	# Only on a man on his feet: over one in the air or on the ground it would float over nothing.
	for state: Body.State in [Body.State.LAUNCHED, Body.State.KNOCKDOWN, Body.State.GETUP, Body.State.DEAD]:
		near.state = state
		_check(_crowd.answers_taunt(near) and not renderer.wears_taunt_mark(near), "a man who is %s still answers, and wears none" % Body.STATE_NAMES[state])
	for state: Body.State in [Body.State.IDLE, Body.State.WALK, Body.State.HITSTUN, Body.State.LANE_CHANGE]:
		near.state = state
		_check(renderer.wears_taunt_mark(near), "on his feet (%s) he wears it" % Body.STATE_NAMES[state])
	near.state = Body.State.IDLE
	# Over the red mark of a telegraphed move, not on it.
	var axe: CrowdBody = _crowd.spawn(2, 1200.0, 1, load("res://data/enemies/shielded.tres"))
	axe.target = _player
	var standing: Rect2 = renderer.taunt_mark_rect(axe, mark)
	axe.state = Body.State.ATTACK
	axe.move = axe.kind.special
	axe.move_frame = 0
	_check(axe.telegraphing(), "the axe man winds up his bash under a red mark")
	var raised: Rect2 = renderer.taunt_mark_rect(axe, mark)
	# The red mark's tip is 5 pixels over his sheet's cell (245 over the feet) and it is 28 tall.
	var red_top: float = axe.position.y - 278.0 * axe.depth_scale
	_check(absf(raised.position.y + mark.cell.y - (red_top - 10.0 * axe.depth_scale)) < 1.0 and raised.position.y < standing.position.y, "the lys sits ten pixels over the red mark then (foot %.1f, red mark's top %.1f)" % [raised.position.y + mark.cell.y, red_top])
	axe.state = Body.State.IDLE
	axe.move = null
	# The plain figure, for a kind with no sheet: over its hood, 206 over its feet; and over its
	# own red mark, whose top is at 250.
	var plain_kind: CrowdKind = (load("res://data/enemies/shielded.tres") as CrowdKind).duplicate()
	plain_kind.skin = ""
	var plain: CrowdBody = _crowd.spawn(2, 1250.0, 1, plain_kind)
	plain.target = _player
	var plain_rect: Rect2 = renderer.taunt_mark_rect(plain, mark)
	_check(absf(plain_rect.position.y + mark.cell.y - (plain.position.y - 216.0 * plain.depth_scale)) < 1.0, "the plain figure wears it ten pixels over its hood (%s)" % plain_rect)
	plain.state = Body.State.ATTACK
	plain.move = plain.kind.special
	plain.move_frame = 0
	var plain_raised: Rect2 = renderer.taunt_mark_rect(plain, mark)
	_check(plain.telegraphing() and absf(plain_raised.position.y + mark.cell.y - (plain.position.y - 260.0 * plain.depth_scale)) < 1.0, "and ten over its own red mark (%s)" % plain_raised)
	plain.state = Body.State.IDLE
	plain.move = null
	# No sheet, no mark; and the guard let go takes it off at once.
	_crowd.taunt_mark = null
	_check(not renderer.wears_taunt_mark(near) and renderer.taunt_mark_rects().is_empty(), "a crowd with no mark draws none")
	_crowd.taunt_mark = mark
	_check(not renderer.taunt_mark_rects().is_empty(), "given it back, it draws them again")
	_player.taunts = false
	_check(not _crowd.answers_taunt(near) and not renderer.wears_taunt_mark(near) and renderer.taunt_mark_rects().is_empty(), "the guard let go, the marks are gone")
	_player.taunts = true
	_crowd.passive = true
	_check(not _crowd.answers_taunt(near), "a crowd that is not fighting wears none")
	_crowd.passive = false
	# Nobody taunting, the renderers do not look: the director says so from its last tick.
	_player.taunts = false
	_run(1)
	_check(not _crowd.taunted(), "the director knows nobody taunts")
	_player.taunts = true
	_run(1)
	_check(_crowd.taunted(), "and that someone does")


func _repeat(mask: int, ticks: int) -> Array[int]:
	var out: Array[int] = []
	out.resize(ticks)
	out.fill(mask)
	return out


func _attacking() -> int:
	var n: int = 0
	for body in _crowd.alive():
		if body.state == Body.State.ATTACK:
			n += 1
	return n


func _test_spawn_and_approach() -> void:
	_fight()
	for i in 20:
		_crowd.spawn(i % 3, 200.0 + 60.0 * i if i % 2 == 0 else 1700.0 - 60.0 * i, 1)
	_check(_crowd.count() == 20, "twenty bodies spawn from the pool")
	_run(200)
	var near: int = 0
	for body in _crowd.alive():
		if absf(body.x - _player.x) < _crowd.reach + _crowd.spacing * 4:
			near += 1
	_check(near >= 15, "after 200 ticks most of the crowd has walked up to the player (%d of 20 near)" % near)
	var facing_player: int = 0
	for body in _crowd.alive():
		if (body.x < _player.x) == (body.facing == 1) or absf(body.x - _player.x) <= 10.0:
			facing_player += 1
	_check(facing_player >= 12, "most bodies face the player; the rest are walking round to the other side (%d of 20)" % facing_player)


func _test_tokens_and_damage() -> void:
	_fight()
	for i in 12:
		_crowd.spawn(1, 600.0 + 30.0 * i if i % 2 == 0 else 1300.0 - 30.0 * i, 1)
	var most: int = 0
	for i in 600:
		_run(1)
		most = maxi(most, _attacking())
	_check(most <= _crowd.attack_tokens and most > 0, "at most %d of the crowd attack one player at once (saw %d)" % [_crowd.attack_tokens, most])
	_check(_player.health < 100, "an idle player loses health to the jabs (%d left after 600 ticks)" % _player.health)


## A light hit that leaves a body reeling on its feet, as a player's jab does.
func _tap() -> HitBox:
	var hit := HitBox.new()
	hit.damage = 1
	hit.hitstun = 12
	return hit


## Runs until `body` is in the hitting part of a swing, and says whether it got there.
func _until_swinging(body: CrowdBody, limit: int) -> bool:
	for i in limit:
		if body.state == Body.State.ATTACK and body.move_frame >= 2:
			return true
		_run(1)
	return false


## Issue #200: the token goes back when a swing is cut short, not only when it ends.
func _test_a_body_hit_in_its_swing_swings_again() -> void:
	_fight()
	_player.max_health = 100000
	_player.health = 100000
	var body: CrowdBody = _crowd.spawn(1, 960.0 + _crowd.reach - 20.0, -1)
	_check(_until_swinging(body, 300), "a body beside an idle player swings")
	body.take_hit(_tap(), 1)
	_check(body.state == Body.State.HITSTUN and body.health > 0, "a tap knocks it out of its swing, alive")
	_run(1)
	_check(not body.has_token, "a body knocked out of its swing gives its token back")
	_check(_until_swinging(body, 600), "and swings again within ten seconds")


func _test_bodies_hit_in_their_swings_do_not_silence_the_crowd() -> void:
	_fight()
	_player.max_health = 100000
	_player.health = 100000
	for i in 8:
		_crowd.spawn(1, 700.0 + 20.0 * i if i % 2 == 0 else 1220.0 - 20.0 * i, 1)
	# Every swing of the first five seconds is cut short by a tap that does not kill.
	var cut: int = 0
	for i in 300:
		_run(1)
		for body in _crowd.alive():
			if body.state == Body.State.ATTACK and body.move_frame == 2 and body.health > 1:
				body.take_hit(_tap(), -body.facing)
				cut += 1
	_check(cut >= _crowd.attack_tokens, "more swings were cut short than the crowd has tokens (%d)" % cut)
	# One tick with no tap: a body tapped on the loop's last tick gives its token back on this one.
	_run(1)
	var holding: int = 0
	for body in _crowd.alive():
		if body.has_token and body.state != Body.State.ATTACK and not body.wants_attack:
			holding += 1
	_check(holding == 0, "no body holds a token outside a swing (%d do)" % holding)
	var swings: int = 0
	for i in 600:
		_run(1)
		for body in _crowd.alive():
			if body.state == Body.State.ATTACK and body.move_frame == 1:
				swings += 1
	_check(swings >= 6, "left alone, the crowd goes on attacking (%d swings in ten seconds)" % swings)


## The other half of issue #200: handed the token and hit before the swing began.
func _test_a_body_hit_before_its_swing_begins_gives_the_token_back() -> void:
	_fight()
	_player.max_health = 100000
	_player.health = 100000
	var body: CrowdBody = _crowd.spawn(1, 960.0 + _crowd.reach - 20.0, -1)
	_run(1)
	# As the director leaves it when it lets a body swing, before the body's own tick.
	body.has_token = true
	body.wants_attack = true
	body.take_hit(_tap(), 1)
	_check(body.state == Body.State.HITSTUN and body.has_token, "hit with the token in hand, before the swing")
	_run(1)
	_check(not body.has_token and not body.wants_attack, "it gives the token back, and no longer means to swing")
	_check(_until_swinging(body, 600), "and swings again within ten seconds")


func _test_death_and_pool() -> void:
	# A player who swings every 40 ticks at one body standing in front.
	var presses: Array[int] = []
	for i in 12:
		presses.append(A)
		presses.append_array(_repeat(0, 39))
	_fight(600.0, presses)
	var body: CrowdBody = _crowd.spawn(1, 780.0, -1)
	body.rest = 10000  # it never swings back here
	_run(1)
	_run(60)
	_check(body.health < body.max_health, "a light hit takes health off a small fry (%d of %d)" % [body.health, body.max_health])
	var ticks: int = 0
	while _crowd.count() > 0 and ticks < 480:
		_run(1)
		ticks += 1
	_check(_crowd.count() == 0, "a few hits kill it and the director takes it back into the pool (after %d ticks)" % ticks)
	_check(_crowd.spawn(1, 900.0, -1) != null, "the pool hands it out again")


func _test_player_dies() -> void:
	_fight()
	for i in 6:
		_crowd.spawn(1, 700.0 + 100.0 * i, 1)
	_run(2400)
	_check(_player.health == 0 and _player.state == Fighter.State.DEAD, "a player who does nothing against six is beaten and ends dead (health %d, %s)" % [_player.health, Fighter.STATE_NAMES[_player.state]])
	_check(not _player.can_be_hit(), "a dead player can't be hit any more")
	_run(60)  # any swing in progress ends
	var swinging: int = 0
	var walking: int = 0
	for i in 200:
		_run(1)
		for body in _crowd.alive():
			if body.state == Body.State.ATTACK:
				swinging += 1
			if body.state == Body.State.WALK:
				walking += 1
	_check(swinging == 0 and walking == 0, "once the player is down the crowd stops attacking and stands still (%d attack ticks, %d walk ticks)" % [swinging, walking])


func _test_spacing() -> void:
	_fight()
	for i in 6:
		_crowd.spawn(1, 700.0, 1)
	_run(240)  # long enough for the ones that go around to have crossed
	var closest: float = 9999.0
	var alive: Array[CrowdBody] = _crowd.alive()
	for i in alive.size():
		for j in range(i + 1, alive.size()):
			if alive[i].lane == alive[j].lane:
				closest = minf(closest, absf(alive[i].x - alive[j].x))
	var where: String = ""
	for body in alive:
		where += " [lane %d x %d %s blocked %d flank %d side %d]" % [body.lane, int(body.x), Body.STATE_NAMES[body.state], body.blocked, body.flank_lane, body.side]
	_check(closest > _crowd.spacing * 0.5, "bodies spawned on one spot spread out along their lane (closest pair %.0f apart:%s)" % [closest, where])


func _test_follow_across_lanes() -> void:
	_fight()
	# Ten in the front lane, the player in the back one.
	_player.lane = 0
	_player.set_lanes(LANES, SCALES)
	for i in 10:
		_crowd.spawn(2, 600.0 + 60.0 * i, 1)
	_run(30)
	var moved: int = 0
	for body in _crowd.alive():
		if body.lane != 2 or body.state == Body.State.LANE_CHANGE:
			moved += 1
	_check(moved == 0, "nobody follows a lane change at once")
	_run(400)
	var in_lane: int = 0
	var in_middle: int = 0
	for body in _crowd.alive():
		if body.lane == 0:
			in_lane += 1
		elif body.lane == 1:
			in_middle += 1
	_check(in_lane > 0 and in_lane <= _crowd.max_per_lane, "after a moment some follow to the player's lane, up to %d (%d did)" % [_crowd.max_per_lane, in_lane])
	_check(in_middle > 0, "the rest wait in the lane beside (%d in the middle lane)" % in_middle)


func _test_surround() -> void:
	_fight()
	# Six from the left only: some should end up on the player's right.
	for i in 6:
		_crowd.spawn(1, 300.0 + 50.0 * i, 1)
	_run(400)
	var right: int = 0
	for body in _crowd.alive():
		if body.x > _player.x:
			right += 1
	_check(right >= 2, "a crowd that arrives from one side goes around to both sides (%d of 6 on the right)" % right)


func _test_passive_crowd() -> void:
	_fight()
	_crowd.passive = true
	for i in 4:
		_crowd.spawn(1, 1200.0 + 100.0 * i, -1)
	_run(300)
	var still: bool = true
	for body in _crowd.alive():
		if body.state != Body.State.IDLE or body.x < 1200.0:
			still = false
	_check(still and _player.health == 100, "a passive crowd stands where it was put and never swings")
	_crowd.passive = false
	_run(300)
	_check(_player.health < 100, "told to fight, it walks up and swings")


## Whether any body in the player's lane, on its feet, is on the far side of the player from
## where it was last tick: a crossing. `last` is updated for the next tick.
func _crossed(last: Dictionary, player: Body) -> bool:
	var crossed: bool = false
	for body in _crowd.alive():
		var on_feet: bool = body.lane == player.lane and body.state != Body.State.LAUNCHED and body.state != Body.State.LANE_CHANGE and body.state != Body.State.DEAD
		var side: int = (1 if body.x >= player.x else -1) if on_feet else 0
		if side != 0 and last.get(body, 0) != 0 and last[body] != side:
			crossed = true
		last[body] = side
	return crossed


func _test_players_are_walls() -> void:
	_fight()
	_crowd.max_per_side = 100  # nobody goes round: the wall alone is tested
	_crowd.max_per_lane = 100
	for i in 6:
		_crowd.spawn(1, 300.0 + 50.0 * i, 1)
	var crossed: bool = false
	var last: Dictionary = {}
	for i in 400:
		_run(1)
		crossed = crossed or _crossed(last, _player)
	var right: int = 0
	var near: int = 0
	for body in _crowd.alive():
		if body.x > _player.x - _crowd.wall_gap + 0.5:
			right += 1
		if _player.x - body.x < _crowd.reach + 1.0:
			near += 1
	_check(not crossed and right == 0, "six from the left never cross the player nor come closer than the wall gap (%d did)" % right)
	_check(near >= 1, "but they still close in to swing (%d within reach)" % near)
	_check(_player.health < 100, "and hit the player from that side")


func _test_surround_goes_through_the_lanes() -> void:
	_fight()
	for i in 6:
		_crowd.spawn(1, 300.0 + 50.0 * i, 1)
	var crossed: bool = false
	var hopped: bool = false
	var last: Dictionary = {}
	for i in 500:
		_run(1)
		crossed = crossed or _crossed(last, _player)
		for body in _crowd.alive():
			hopped = hopped or body.state == Body.State.LANE_CHANGE
	var right: int = 0
	for body in _crowd.alive():
		if body.lane == _player.lane and body.x > _player.x:
			right += 1
	_check(right >= 2, "a crowd from one side ends up on both sides of the player in its lane (%d of 6 on the right)" % right)
	_check(hopped and not crossed, "and got there through the lanes, never through the player")


func _test_held_back_by_another_player_goes_round() -> void:
	_fight()
	# A second player further right, in the same lane, that the crowd is after; the first stands in the way.
	var other := Fighter.new()
	other.max_health = 100
	other.bounds = _player.bounds
	other.setup(PlayerInput.new(2, InputSource.new()), LANES, 1, 1500.0)
	other.set_lanes(LANES, SCALES)
	_made_other = other
	_crowd.targets = [_player, other]
	_crowd.retarget_margin = 5000.0  # a body keeps the target it has
	for i in 3:
		var body: CrowdBody = _crowd.spawn(1, 300.0 + 60.0 * i, 1)
		body.target = other
	var crossed: bool = false
	var last: Dictionary = {}
	for i in 700:
		for fighter: Fighter in [_player, other]:
			fighter.tick()
		_crowd.tick()
		_combat.fighters = [_player, other]
		_combat.fighters.append_array(_crowd.alive())
		_projectiles.tick(_combat.fighters)
		_combat.resolve()
		crossed = crossed or _crossed(last, _player)
	var reached: int = 0
	for body in _crowd.alive():
		if absf(body.x - other.x) < _crowd.reach + _crowd.spacing * 2.0 and body.lane == 1:
			reached += 1
	var where: String = ""
	for body in _crowd.alive():
		where += " [lane %d x %d %s blocked %d flank %d target %s]" % [body.lane, int(body.x), Body.STATE_NAMES[body.state], body.blocked, body.flank_lane, "P2" if body.target == other else "P1"]
	_check(reached >= 2, "bodies held back by the first player on their way to the second go round and reach it (%d of 3:%s)" % [reached, where])
	_check(not crossed, "without crossing the first player")
	_check(_player.health == 100 and other.health < 100, "the first player is untouched, the second is hit")
	other.free()
	_made_other = null


func _test_taunt_pulls_the_crowd_into_the_lane() -> void:
	# A knight in the back lane holding its guard; ten small fry in the front lane.
	_fight(960.0, _repeat(Buttons.GUARD, 800))
	_player.taunts = true
	_player.max_guard = 100
	_player.guard = 100
	_player.facing = -1  # toward the crowd, so the guard takes the hits
	_player.lane = 0
	_player.set_lanes(LANES, SCALES)
	for i in 10:
		_crowd.spawn(2, 300.0 + 60.0 * i, 1)
	_run(40)
	var moving: int = 0
	for body in _crowd.alive():
		if body.lane != 2 or body.state == Body.State.LANE_CHANGE:
			moving += 1
	_check(moving >= 2 and moving <= 8, "taunted, the crowd converges: some have started after 40 ticks, not all (%d of 10)" % moving)
	_run(80)
	var in_lane: int = 0
	for body in _crowd.alive():
		if body.lane == 0:
			in_lane += 1
	_check(in_lane >= 3 and in_lane < 10, "some are in the knight's lane after 120 ticks, with stragglers still coming (%d of 10)" % in_lane)
	_run(600)
	in_lane = 0
	for body in _crowd.alive():
		if body.lane == 0:
			in_lane += 1
	var where: String = ""
	for body in _crowd.alive():
		where += " [lane %d x %d %s wait %d flank %d]" % [body.lane, int(body.x), Body.STATE_NAMES[body.state], body.taunt_wait, body.flank_lane]
	_check(in_lane == 10, "and all ten end up in the knight's lane, past the cap of %d (%d did:%s)" % [_crowd.max_per_lane, in_lane, where])
	var right: int = 0
	for body in _crowd.alive():
		if body.lane == 0 and body.x > _player.x:
			right += 1
	_check(right == 0, "piled on the side they came from, nobody round behind (%d on the right)" % right)
	_check(_player.guard < _player.max_guard, "and they hit the guard")
	# The guard comes down at tick 800: the pile stays put for a while, then spreads out a few at a time.
	_run(100)
	in_lane = 0
	for body in _crowd.alive():
		if body.lane == 0:
			in_lane += 1
	_check(in_lane == 10 and not _player.taunting(), "letting go of the guard does not scatter the pile at once (%d still in the lane 20 ticks after)" % in_lane)
	var most_round: int = 0
	for i in 500:
		_run(1)
		var going_round: int = 0
		for body in _crowd.alive():
			if body.flank_lane >= 0 and body.flank_dist == _crowd.flank_past:
				going_round += 1
		most_round = maxi(most_round, going_round)
	right = 0
	for body in _crowd.alive():
		if body.lane == 0 and body.x > _player.x:
			right += 1
	_check(right >= 2 and most_round > 0 and most_round <= _crowd.max_flanking, "later some go round behind, at most %d at a time (%d on the right, %d at most going round)" % [_crowd.max_flanking, right, most_round])
	# Without the guard held, a taunter is followed like anyone else.
	_fight()
	_player.taunts = true
	_player.lane = 0
	_player.set_lanes(LANES, SCALES)
	for i in 10:
		_crowd.spawn(2, 500.0 + 60.0 * i, 1)
	_run(30)
	moving = 0
	for body in _crowd.alive():
		if body.lane != 2 or body.state == Body.State.LANE_CHANGE:
			moving += 1
	_check(moving == 0, "a knight not holding its guard draws nobody at once")
	# Letting go of the guard forgets the waits, so the next taunt starts fresh.
	_fight(960.0, _repeat(Buttons.GUARD, 20))
	_player.taunts = true
	_player.lane = 0
	_player.set_lanes(LANES, SCALES)
	var body: CrowdBody = _crowd.spawn(2, 500.0, 1)
	_run(12)
	_check(body.taunt_wait >= 0, "a taunted body rolls its wait")
	_run(40)
	_check(body.taunt_wait == -1, "and forgets it once the guard is down")


func _test_taunt_draws_targets_from_another_player() -> void:
	# The knight guards on the left; a second player stands nearer the crowd, on the right.
	_fight(900.0, _repeat(Buttons.GUARD, 500))
	_player.taunts = true
	_player.max_guard = 100
	_player.guard = 100
	var other := Fighter.new()
	other.max_health = 100
	other.bounds = _player.bounds
	other.setup(PlayerInput.new(2, InputSource.new()), LANES, 1, 1600.0)
	other.set_lanes(LANES, SCALES)
	_made_other = other
	_crowd.targets = [_player, other]
	for i in 3:
		_crowd.spawn(1, 1700.0 + 50.0 * i, -1)
	for i in 500:
		for fighter: Fighter in [_player, other]:
			fighter.tick()
		_crowd.tick()
		_combat.fighters = [_player, other]
		_combat.fighters.append_array(_crowd.alive())
		_projectiles.tick(_combat.fighters)
		_combat.resolve()
	var on_knight: int = 0
	for body in _crowd.alive():
		if body.target == _player:
			on_knight += 1
	_check(on_knight == 3, "the crowd nearer the other player goes for the taunting knight instead (%d of 3)" % on_knight)
	_check(_player.guard < _player.max_guard and other.health == 100, "hits the knight's guard and leaves the other alone")
	other.free()
	_made_other = null
