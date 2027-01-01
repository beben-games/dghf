extends SceneTree
## Checks hits landing (issue #9): an attacker fed scripted inputs, targets that
## never press anything, and the combat system resolving every tick.
## Run: godot --headless --path . -s tests/hits_test.gd
## Exits with 1 if any check fails.

const LANES: PackedFloat32Array = [760.0, 880.0, 1000.0]
const R: int = Buttons.RIGHT
const D: int = Buttons.DOWN
const A: int = Buttons.LIGHT
const H: int = Buttons.HEAVY
const U: int = Buttons.UP
const G: int = Buttons.GUARD
const X: int = Buttons.DODGE
const L: int = Buttons.LEFT

var _failures: int = 0
var _combat: Combat
var _projectiles: Projectiles
var _made: Array[Fighter] = []


func _initialize() -> void:
	_test_light_hit()
	_test_hits_once_and_freezes_the_attacker()
	_test_impact_on_the_weapons_point()
	_test_lane_and_team()
	_test_one_freeze_for_many_targets()
	_test_trade()
	_test_launch_and_knockdown()
	_test_juggle()
	_test_combo_ends_on_recovery()
	_test_fireball_hit()
	_test_crouching_hurtbox()
	_test_air_attack()
	_test_air_attack_ends_on_landing()
	_test_the_air_light_reaches_a_standing_man()
	_test_the_air_heavy_reaches_a_standing_man()
	_test_jump_in_combo()
	_test_air_juggle()
	_test_three_hit_combo()
	_test_no_cancel_on_a_miss()
	_test_a_whiff_keeps_its_windows_a_hit_frees_you()
	_test_a_landed_hit_frees_the_hop()
	_test_a_landed_hit_frees_the_dash()
	_test_a_landed_hit_frees_walking()
	_test_run_and_running_attack()
	_test_standing_lights_stay_put()
	_test_travel_is_eased()
	_test_follow_up_needs_a_cancel()
	_test_cancel_into_fireball()
	_test_air_cancel()
	_test_jump_cancel()
	_test_no_jump_cancel_on_a_miss()
	_test_guard_from_the_front()
	_test_guard_from_behind()
	_test_guard_stops_a_launcher()
	_test_guard_pushback_and_release()
	_test_no_guard_in_the_air()
	_test_dodge_through_a_hit()
	_test_dodge_direction_and_recovery()
	_test_dodge_from_guard_not_from_the_air()
	_test_heavy_fireball()
	_test_heavy_fireball_needs_a_clean_motion()
	_test_blast_every_lane()
	_test_homing_missiles()
	_test_holding_down_is_not_two_taps()
	_test_a_quick_back_tap_does_not_turn()
	_test_super_fireball_pierces()
	_test_enemy_walks_up_and_attacks()
	_test_enemy_changes_lane_and_sometimes_guards()
	_free_all()
	print("%d failed" % _failures if _failures else "all passed")
	quit(1 if _failures else 0)


func _free_all() -> void:
	for fighter in _made:
		fighter.free()
	_made.clear()
	if _projectiles != null:
		_projectiles.free()
	_projectiles = null
	_combat = null


## Starts a new fight with nobody in it.
func _clear() -> void:
	_free_all()
	_projectiles = Projectiles.new()
	_combat = Combat.new()
	_combat.projectiles = _projectiles


## A fighter added to the fight. It receives `samples`, one per tick, then nothing.
func _fighter(x: float, team: int, samples: Array = [], lane: int = 1) -> Fighter:
	var fighter := Fighter.new()
	fighter.team = team
	fighter.bounds = Vector2(120.0, 1800.0)
	fighter.moves = [
		load("res://data/moves/poc/super_fireball.tres"),
		load("res://data/moves/poc/fireball_heavy.tres"),
		load("res://data/moves/poc/fireball.tres"),
		load("res://data/moves/poc/missiles_heavy.tres"),
		load("res://data/moves/poc/missiles_light.tres"),
		load("res://data/moves/poc/blast_heavy.tres"),
		load("res://data/moves/poc/blast_light.tres"),
		load("res://data/moves/poc/light_2.tres"), load("res://data/moves/poc/light.tres"),
		load("res://data/moves/poc/heavy.tres"),
		load("res://data/moves/poc/air_light.tres"),
		load("res://data/moves/poc/air_heavy.tres"),
		load("res://data/moves/poc/dash_light.tres"),
		load("res://data/moves/poc/dash_heavy.tres"),
	]
	fighter.projectiles = _projectiles
	fighter.setup(PlayerInput.new(team, InputSource.Scripted.new(PackedInt32Array(samples))), LANES, lane, x)
	_combat.fighters.append(fighter)
	_made.append(fighter)
	return fighter


## One tick of the stage: everything moves, then hits are resolved.
func _run(ticks: int) -> void:
	for i in ticks:
		for fighter in _combat.fighters:
			fighter.tick()
		_projectiles.tick(_combat.fighters)
		_combat.resolve()


func _check(condition: bool, what: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAILED: " + what)


func _repeat(mask: int, ticks: int) -> Array[int]:
	var out: Array[int] = []
	out.resize(ticks)
	out.fill(mask)
	return out


func _test_light_hit() -> void:
	_clear()
	var attacker := _fighter(600.0, 1, [A])
	var target := _fighter(800.0, 2)
	_run(8)
	_check(target.state == Fighter.State.IDLE, "nothing lands before the hitbox is out")
	_run(1)
	_check(target.state == Fighter.State.HITSTUN, "the light attack puts the target in hitstun on its first active frame")
	_check(target.combo_hits == 1 and target.combo_damage == 10, "the hit counts 1 hit and 10 damage")
	_check(target.hitstop == 5 and attacker.hitstop == 5, "both freeze for the hit's hitstop")
	_check(target.flash_ticks > 0, "the target flashes")
	_check(target.facing == -1, "the target turns to face the hit")
	_run(5)
	_check(is_equal_approx(target.x, 800.0), "a frozen target does not move")
	_run(14)
	_check(target.state == Fighter.State.IDLE, "the target recovers after its 14 ticks of hitstun")
	_check(target.x > 840.0, "knockback pushed the target away (to %.0f)" % target.x)



## The impact of a hit (issue #104) is drawn on the weapon's point, not at the middle of a tall box.
func _test_impact_on_the_weapons_point() -> void:
	_clear()
	var attacker := _fighter(600.0, 1)
	var light: HitBox = (load("res://data/moves/poc/light.tres") as Move).hit_boxes[0]
	var far := _fighter(840.0, 2)
	var at: Vector2 = Combat.impact_point(attacker, light, far.hurt_rect())
	_check(is_equal_approx(at.y, attacker.position.y - 140.0), "the impact is at the spear's height (%.0f)" % at.y)
	_check(is_equal_approx(at.x, 840.0 - 55.0 + 20.0), "a target past the point is marked just inside the face it shows (%.0f)" % at.x)
	var reached := _fighter(790.0, 2)
	_check(is_equal_approx(Combat.impact_point(attacker, light, reached.hurt_rect()).x, 780.0), "a target the point reaches is marked at the point")
	var close := _fighter(700.0, 2)
	_check(is_equal_approx(Combat.impact_point(attacker, light, close.hurt_rect()).x, 700.0), "a close target is never marked past its middle")
	attacker.facing = -1
	var behind := _fighter(360.0, 2)
	_check(is_equal_approx(Combat.impact_point(attacker, light, behind.hurt_rect()).x, 360.0 + 55.0 - 20.0), "facing left it mirrors")
	var plain := HitBox.new()
	plain.rect = Rect2(40.0, -210.0, 225.0, 210.0)
	attacker.facing = 1
	_check(is_equal_approx(Combat.impact_point(attacker, plain, far.hurt_rect()).y, attacker.position.y - 105.0), "a box with no point keeps the middle of the overlap")


func _test_hits_once_and_freezes_the_attacker() -> void:
	_clear()
	var attacker := _fighter(600.0, 1, [A])
	var target := _fighter(800.0, 2)
	# Without a hit the swing is over on tick 28 (see poc_player_test.gd).
	_run(28 + 4)
	_check(attacker.state == Fighter.State.ATTACK, "hitstop makes the swing last 5 ticks longer")
	_run(1)
	_check(attacker.state == Fighter.State.IDLE, "and no more than 5")
	_check(target.combo_hits == 1, "a swing hits a target once, though its box is out for 9 frames")


func _test_lane_and_team() -> void:
	_clear()
	_fighter(600.0, 1, [A])
	var other_lane := _fighter(800.0, 2, [], 0)
	var friend := _fighter(800.0, 1)
	_run(27)
	_check(other_lane.combo_hits == 0, "a hit does not reach another lane")
	_check(friend.combo_hits == 0, "a hit does not land on the same team")


func _test_one_freeze_for_many_targets() -> void:
	_clear()
	var attacker := _fighter(600.0, 1, [A])
	var targets: Array[Fighter] = []
	for i in 6:
		targets.append(_fighter(760.0 + i * 20.0, 2))
	_run(9)
	var all_hit: bool = true
	for target in targets:
		all_hit = all_hit and target.state == Fighter.State.HITSTUN
	_check(all_hit, "one swing hits all six targets in its box")
	_check(attacker.hitstop == 5, "and freezes the attacker once, not six times (got %d)" % attacker.hitstop)
	# A target that walks into the box later in the same swing is hit, with no second freeze.
	_clear()
	attacker = _fighter(600.0, 1, [A])
	_fighter(800.0, 2)
	var late := _fighter(1000.0, 2, _repeat(Buttons.LEFT, 40))
	_run(9)
	var frozen_until: int = attacker.hitstop
	_run(frozen_until)
	while attacker.state == Fighter.State.ATTACK and late.combo_hits == 0:
		_run(1)
	_check(late.combo_hits == 1, "a target that walks into the box mid-swing is hit")
	_check(attacker.hitstop == 0, "the attacker is not frozen a second time in the same swing")


func _test_trade() -> void:
	_clear()
	var left := _fighter(700.0, 1, [A])
	var right := _fighter(900.0, 2, [A])
	right.facing = -1
	_run(9)
	_check(left.state == Fighter.State.HITSTUN and right.state == Fighter.State.HITSTUN, "two attacks that connect on the same tick both land")


func _test_launch_and_knockdown() -> void:
	_clear()
	_fighter(600.0, 1, [H])
	var target := _fighter(800.0, 2)
	_run(13)
	_check(target.state == Fighter.State.LAUNCHED, "the heavy attack launches")
	_check(_combat.shake > 0.0, "and asks for a screen shake")
	_run(1)
	_check(_combat.shake == 0.0, "the shake is asked for on the tick of the hit only")
	_run(20)
	_check(target.height > 150.0, "the target is in the air (height %.0f)" % target.height)
	var ticks: int = 0
	while target.state == Fighter.State.LAUNCHED and ticks < 200:
		_run(1)
		ticks += 1
	_check(target.state == Fighter.State.KNOCKDOWN and target.height == 0.0, "it lands knocked down")
	_check(not target.can_be_hit(), "a fighter on the floor can't be hit")
	_run(target.knockdown_ticks)
	_check(target.state == Fighter.State.GETUP, "then it gets up")
	_run(target.getup_ticks)
	_check(target.state == Fighter.State.IDLE, "and stands")


func _test_juggle() -> void:
	_clear()
	# Heavy, then a light as soon as the heavy has recovered: it catches the target on the way down.
	var attacker := _fighter(600.0, 1, [H] + _repeat(0, 40) + [A])
	var target := _fighter(800.0, 2)
	_run(13)
	var first_fall: float = target.gravity
	while target.combo_hits < 2 and target.state == Fighter.State.LAUNCHED:
		_run(1)
	_check(target.combo_hits == 2, "a light after the launcher juggles: 2 hits (got %d)" % target.combo_hits)
	_check(target.combo_damage == 32, "the combo adds up its damage: the light after a landed heavy is the first light, 10, since a follow-up only starts from its own string (issue #142) (got %d)" % target.combo_damage)
	_check(target.juggle_hits == 1 and target.state == Fighter.State.LAUNCHED, "a hit in the air keeps the target in the air")
	var before: float = target.vertical_speed
	_run(target.hitstop + 1)
	var fall: float = before - target.vertical_speed
	_check(fall > first_fall * 1.2, "after a juggle hit the target falls faster (%.2f against %.2f)" % [fall, first_fall])
	while target.state == Fighter.State.LAUNCHED:
		_run(1)
	_check(target.juggle_hits == 0, "landing ends the juggle")


func _test_combo_ends_on_recovery() -> void:
	_clear()
	_fighter(600.0, 1, [A] + _repeat(0, 60) + [A])
	var target := _fighter(800.0, 2)
	_run(110)
	_check(target.combo_hits == 1 and target.combo_damage == 10, "a hit after the target recovered starts a new combo")


func _test_fireball_hit() -> void:
	_clear()
	var attacker := _fighter(600.0, 1, _repeat(D, 3) + _repeat(D | R, 3) + _repeat(R, 2) + [R | A])
	var target := _fighter(1100.0, 2)
	var missed := _fighter(900.0, 2, [], 2)
	_run(9)
	_check(attacker.move != null and attacker.move.animation == &"fireball", "the fireball comes out")
	var ticks: int = 0
	while target.combo_hits == 0 and ticks < 120:
		_run(1)
		ticks += 1
	_check(target.state == Fighter.State.HITSTUN and target.combo_damage == 16, "the fireball hits the target in its lane (%d damage)" % target.combo_damage)
	_check(missed.combo_hits == 0, "and flies past a target in another lane")
	_check(_projectiles.count() == 0, "the fireball is used up by the hit")
	_check(attacker.hitstop == 0, "a projectile hit does not freeze its caster")


func _test_crouching_hurtbox() -> void:
	_clear()
	var croucher := _fighter(800.0, 2, _repeat(D, 10))
	var standing: Rect2 = croucher.hurt_rect()
	_run(5)
	_check(croucher.hurt_rect().size.y < standing.size.y, "crouching makes the hurtbox shorter")
	_check(croucher.hurt_rect().end.y == standing.end.y, "and keeps it on the ground")


func _test_air_attack() -> void:
	_clear()
	var attacker := _fighter(600.0, 1, [U, 0, A])
	_run(2)
	_check(attacker.state == Fighter.State.JUMP, "up jumps")
	_run(1)
	_check(attacker.state == Fighter.State.AIR_ATTACK and attacker.move.animation == &"air_light", "attack in a jump is the air light")
	var height: float = attacker.height
	_run(1)
	_check(attacker.height > height, "the jump carries on during the air move")
	_run(18)
	_check(attacker.state == Fighter.State.JUMP and attacker.move == null, "when the air move ends first, the jump carries on")
	_clear()
	attacker = _fighter(600.0, 1, [U, 0, H])
	_run(3)
	_check(attacker.move != null and attacker.move.animation == &"air_heavy", "heavy in a jump is the air heavy")
	_clear()
	attacker = _fighter(600.0, 1, [A])
	_run(1)
	_check(attacker.move.animation == &"light", "on the ground, attack is still the ground light")


## Issue #23: the air light stabs down and forward, so it reaches a man standing in front
## from any height of the jump, its top included. Checked in every lane at the stage's usual
## sizes: a jump is as high in the back lane, where a man is drawn at 0.8 of his size.
func _test_the_air_light_reaches_a_standing_man() -> void:
	var scales: PackedFloat32Array = PackedFloat32Array([0.8, 1.0, 1.2])
	for lane in 3:
		for small in [1.0, 0.88]:
			var missed: Array[int] = []
			for wait in [1, 4, 6, 8, 10, 12, 14, 16, 20, 24]:
				_clear()
				var attacker := _fighter(600.0, 1, [U] + _repeat(0, wait) + [A], lane)
				var target := _fighter(720.0, 2, [], lane)
				target.size = small
				attacker.set_lanes(LANES, scales)
				target.set_lanes(LANES, scales)
				_run(wait + 2 + 14)
				if target.combo_hits == 0:
					missed.append(wait)
				attacker = null
			_check(missed.is_empty(), "in lane %d, an air light pressed at any moment of a jump hits a man of size %.2f standing in front (missed when pressed %s ticks in)" % [lane, small, str(missed)])
	# A man behind her is still out of it.
	_clear()
	var behind_attacker := _fighter(600.0, 1, [U] + _repeat(0, 8) + [A])
	var behind := _fighter(480.0, 2, [])
	_run(8 + 2 + 14)
	_check(behind.combo_hits == 0, "and does not reach a man behind her")
	behind_attacker = null


## The air heavy comes down in front of her, to the ground: the same in every lane.
func _test_the_air_heavy_reaches_a_standing_man() -> void:
	var scales: PackedFloat32Array = PackedFloat32Array([0.8, 1.0, 1.2])
	for lane in 3:
		var missed: Array[int] = []
		for wait in [1, 4, 6, 8, 10, 12, 14, 16, 18]:
			_clear()
			var attacker := _fighter(600.0, 1, [U] + _repeat(0, wait) + [H], lane)
			var target := _fighter(720.0, 2, [], lane)
			target.size = 0.88
			attacker.set_lanes(LANES, scales)
			target.set_lanes(LANES, scales)
			_run(wait + 2 + 17)
			if target.combo_hits == 0:
				missed.append(wait)
			attacker = null
		_check(missed.is_empty(), "in lane %d, an air heavy pressed at any moment of a jump that leaves it time hits a small man standing in front (missed when pressed %s ticks in)" % [lane, str(missed)])


func _test_air_attack_ends_on_landing() -> void:
	_clear()
	var attacker := _fighter(600.0, 1, [U] + _repeat(0, 24) + [H])
	_run(26)
	_check(attacker.state == Fighter.State.AIR_ATTACK, "an air heavy late in the jump starts")
	var ticks: int = 0
	while attacker.height > 0.0 and ticks < 60:
		_run(1)
		ticks += 1
	_check(ticks < 26, "the fighter lands before the move's 26 frames are over (after %d)" % ticks)
	_check(attacker.state == Fighter.State.IDLE and attacker.move == null, "landing ends the air move")
	_check(attacker.active_hit_rects().is_empty(), "and its hitbox")


func _test_jump_in_combo() -> void:
	_clear()
	# Jump forward, air light late on the way down, then a ground light pressed
	# before landing, which comes out on landing.
	var attacker := _fighter(560.0, 1, [U | R] + _repeat(0, 24) + [A] + _repeat(0, 9) + [A])
	var target := _fighter(900.0, 2)
	var ticks: int = 0
	while target.combo_hits < 2 and ticks < 90:
		_run(1)
		ticks += 1
		if target.combo_hits == 1 and target.state == Fighter.State.IDLE:
			break
	_check(target.combo_hits == 2 and target.state == Fighter.State.HITSTUN, "an air light into a ground light is a 2-hit combo on a standing target (got %d)" % target.combo_hits)


func _test_air_juggle() -> void:
	_clear()
	# Launch, jump forward after the target, and kick it in the air. The kick is short, so the jump has to close in.
	var attacker := _fighter(660.0, 1, [H] + _repeat(0, 42) + _repeat(U | R, 3) + [A])
	var target := _fighter(800.0, 2)
	var ticks: int = 0
	while target.combo_hits < 2 and ticks < 120:
		_run(1)
		ticks += 1
	_check(target.combo_hits == 2 and attacker.height > 0.0, "a launcher, then a jump and an air light: 2 hits, the second from the air (got %d)" % target.combo_hits)


func _test_three_hit_combo() -> void:
	_clear()
	# Light, a second light pressed during the first one's hitstop, then heavy pressed during the second's.
	var attacker := _fighter(620.0, 1, [A] + _repeat(0, 9) + [A] + _repeat(0, 11) + [H])
	var target := _fighter(800.0, 2)
	_run(9)
	_check(target.combo_hits == 1 and attacker.hitstop == 5, "the light lands")
	_run(5)
	_check(attacker.move.id == &"light", "a press during hitstop waits for the freeze to end")
	_run(1)
	_check(attacker.move.id == &"light_2" and attacker.move_frame == 0, "then the light is cut short by its follow-up")
	var ticks: int = 0
	while target.combo_hits < 3 and target.in_hit_reaction() and ticks < 80:
		_run(1)
		ticks += 1
	_check(target.combo_hits == 3 and target.state == Fighter.State.LAUNCHED, "light, light, heavy is a 3-hit combo that launches (got %d hits)" % target.combo_hits)
	_check(target.combo_damage == 10 + 12 + 22, "and adds up its damage")
	_check(ticks < 30, "the cancels make it quick (%d ticks after the first cancel)" % ticks)


func _test_no_cancel_on_a_miss() -> void:
	_clear()
	var attacker := _fighter(600.0, 1, [A] + _repeat(0, 9) + [A])
	_run(20)
	_check(attacker.move != null and attacker.move.id == &"light" and attacker.move_frame == 19, "a light that hits nothing can't be cancelled")


## A landed hit frees you, a whiff keeps the move's windows (issue #80).
func _test_a_whiff_keeps_its_windows_a_hit_frees_you() -> void:
	_clear()
	# The light's window closes on frame 20: a press on tick 24 of a whiff is too late.
	var attacker := _fighter(620.0, 1, [A] + _repeat(0, 22) + [H] + _repeat(0, 3))
	_run(26)
	_check(attacker.move != null and attacker.move.id == &"light", "on a whiff, a press after the window has closed does not cancel (%s)" % (attacker.move.id if attacker.move else &"nothing"))
	_clear()
	# The same press after a light that landed (5 ticks of hitstop push the window to tick 26) cancels anyway.
	attacker = _fighter(620.0, 1, [A] + _repeat(0, 27) + [H] + _repeat(0, 3))
	var target := _fighter(800.0, 2)
	_run(31)
	_check(target.combo_hits == 1 and attacker.move != null and attacker.move.id == &"heavy", "after a hit that landed, a late press still cancels: a landed hit frees you (%s)" % (attacker.move.id if attacker.move else &"nothing"))


func _test_a_landed_hit_frees_the_hop() -> void:
	_clear()
	var attacker := _fighter(620.0, 1, [A] + _repeat(0, 12) + [Buttons.LANE_UP])
	_fighter(800.0, 2)
	_run(17)
	_check(attacker.state == Fighter.State.LANE_CHANGE and attacker.lane == 0, "a lane hop pressed after the hit lands cuts the swing (%s)" % Fighter.STATE_NAMES[attacker.state])
	_clear()
	attacker = _fighter(620.0, 1, [A] + _repeat(0, 12) + [Buttons.LANE_UP])
	_run(17)
	_check(attacker.state == Fighter.State.ATTACK and attacker.lane == 1, "but not after a whiff (%s)" % Fighter.STATE_NAMES[attacker.state])


func _test_a_landed_hit_frees_the_dash() -> void:
	_clear()
	var attacker := _fighter(620.0, 1, [A] + _repeat(0, 12) + [X | R])
	_fighter(800.0, 2)
	_run(17)
	_check(attacker.state == Fighter.State.DODGE, "the dash pressed after the hit lands cuts the swing (%s)" % Fighter.STATE_NAMES[attacker.state])
	_clear()
	attacker = _fighter(620.0, 1, [A] + _repeat(0, 12) + [X | R])
	_run(17)
	_check(attacker.state == Fighter.State.ATTACK, "but not after a whiff (%s)" % Fighter.STATE_NAMES[attacker.state])


func _test_a_landed_hit_frees_walking() -> void:
	_clear()
	var attacker := _fighter(620.0, 1, [A] + _repeat(0, 12) + _repeat(R, 12))
	_fighter(800.0, 2)
	_run(20)
	_check(attacker.state == Fighter.State.WALK, "holding a direction after the hit lands walks off the swing (%s)" % Fighter.STATE_NAMES[attacker.state])
	_clear()
	attacker = _fighter(620.0, 1, [A] + _repeat(0, 12) + _repeat(R, 12))
	_run(20)
	_check(attacker.state == Fighter.State.ATTACK, "but not after a whiff (%s)" % Fighter.STATE_NAMES[attacker.state])


func _test_run_and_running_attack() -> void:
	_clear()
	# Shift held with a direction: the dodge, then a run until it is let go.
	var runner := _fighter(400.0, 1, _repeat(X | R, 40))
	_run(30)
	_check(runner.state == Fighter.State.DODGE and runner.x > 400.0 + 11.0 * 18.0 + 10.0 * 12.0, "held past the dodge, the dash keeps running (at %.0f)" % runner.x)
	_check(not runner.is_invincible(), "with no invincibility")
	_run(30)
	_check(runner.state == Fighter.State.IDLE, "letting go stops it (%s)" % Fighter.STATE_NAMES[runner.state])
	_clear()
	# Shift alone is the step back, and never runs.
	var stepper := _fighter(400.0, 1, _repeat(X, 40))
	_run(30)
	_check(stepper.state == Fighter.State.IDLE and stepper.x < 400.0, "the neutral step back ends on its own (%s, at %.0f)" % [Fighter.STATE_NAMES[stepper.state], stepper.x])
	_clear()
	# Light during the dash is the running light; from standing, light is the plain light.
	var lunger := _fighter(400.0, 1, _repeat(X | R, 5) + [X | R | A])
	_run(8)
	_check(lunger.move != null and lunger.move.id == &"dash_light", "light during the dash is the running light (%s)" % (lunger.move.id if lunger.move else &"nothing"))
	var before: float = lunger.x
	_run(12)
	_check(lunger.x > before + 60.0, "which lunges forward (%.0f on)" % (lunger.x - before))
	_clear()
	var stander := _fighter(400.0, 1, [A])
	_run(3)
	_check(stander.move != null and stander.move.id == &"light", "from standing, light is the plain light")
	_clear()
	var heavy_lunger := _fighter(400.0, 1, _repeat(X | R, 5) + [X | R | H])
	var target := _fighter(640.0, 2)
	_run(40)
	_check(target.state == Fighter.State.LAUNCHED, "heavy during the dash is the running heavy, a launcher (%s)" % Fighter.STATE_NAMES[target.state])


## The standing lights never move her (Ben, 2026-12-31, after playing: "the standing light
## attack should never move the character"). A move can still travel: the running attacks
## do, and so do the crowd's swings.
func _test_standing_lights_stay_put() -> void:
	_clear()
	var attacker := _fighter(600.0, 1, [A])
	var moved: bool = false
	var seen: Array[StringName] = []
	for i in 27:
		_run(1)
		moved = moved or attacker.x != 600.0
		if attacker.move != null and not seen.has(attacker.move.id):
			seen.append(attacker.move.id)
	_check(seen == [&"light"], "(the light came out: %s)" % [seen])
	_check(not moved, "a light from standing never moves the fighter (at %.0f)" % attacker.x)
	# Both lights on a body in reach, pressed slowly, so that neither is cut short on its
	# first hit frame: this is where the step showed.
	_clear()
	attacker = _fighter(600.0, 1, [A] + _repeat(0, 20) + [A])
	_fighter(800.0, 2)
	moved = false
	seen.clear()
	for i in 60:
		_run(1)
		moved = moved or attacker.x != 600.0
		if attacker.move != null and not seen.has(attacker.move.id):
			seen.append(attacker.move.id)
	_check(seen == [&"light", &"light_2"], "(light, then the second light: %s)" % [seen])
	_check(not moved, "nor do a light and a second light played out on a body in reach (at %.0f)" % attacker.x)
	for path in ["light", "light_2", "light_3", "heavy"]:
		var standing: Move = load("res://data/moves/poc/%s.tres" % path)
		_check(standing.travel == 0.0, "%s has no travel (%.1f)" % [path, standing.travel])


## A move that travels is eased (issue #80, Ben's quirk): it never starts or stops in one
## tick. Checked on a copy of the light that steps as the light once did.
func _test_travel_is_eased() -> void:
	_clear()
	var stepping: Move = load("res://data/moves/poc/light.tres").duplicate(true)
	stepping.travel = 4.0
	stepping.travel_settle = 6
	var attacker := _fighter(600.0, 1, [A])
	attacker.moves = [stepping] as Array[Move]
	_run(27)
	_check(attacker.x > 630.0 and attacker.x < 650.0, "a move with travel carries the fighter forward during its hit frames (to %.0f)" % attacker.x)
	_clear()
	attacker = _fighter(600.0, 1, [A])
	attacker.moves = [stepping] as Array[Move]
	var last: float = 600.0
	var biggest_jump: float = 0.0
	var steps: PackedFloat32Array = PackedFloat32Array()
	for i in 27:
		_run(1)
		steps.append(attacker.x - last)
		biggest_jump = maxf(biggest_jump, absf((attacker.x - last) - (steps[steps.size() - 2] if steps.size() > 1 else 0.0)))
		last = attacker.x
	_check(biggest_jump < 2.0, "the speed changes by less than 2 pixels a tick from one tick to the next (biggest change %.1f)" % biggest_jump)
	_check(steps[17] > 0.0 and steps[22] > 0.0 and steps[26] == 0.0, "and the fighter settles through the recovery rather than stopping on the last hit frame")
	_check(stepping.travel_speed(7) == 0.0 and stepping.travel_speed(8) > 0.0 and stepping.travel_speed(16) > stepping.travel_speed(8) and stepping.travel_speed(22) > 0.0 and stepping.travel_speed(23) == 0.0, "the move's travel rises over the hit frames and settles over 6 more")
	var lunge: Move = load("res://data/moves/poc/dash_light.tres")
	_check(lunge.travel_speed(4) == lunge.travel, "a running attack starts at the run's pace")


func _test_follow_up_needs_a_cancel() -> void:
	_clear()
	var attacker := _fighter(600.0, 1, [A])
	_run(1)
	_check(attacker.move.id == &"light", "from standing, attack is the first light, never the follow-up")


func _test_cancel_into_fireball() -> void:
	_clear()
	# Light, then the fireball motion finished during the light's hitstop.
	var attacker := _fighter(620.0, 1, [A] + _repeat(0, 7) + _repeat(D, 2) + _repeat(D | R, 2) + [R, R | A])
	var target := _fighter(800.0, 2)
	_run(15)
	_check(attacker.move != null and attacker.move.id == &"fireball", "a light that hits can be cancelled into the fireball")
	_check(attacker.facing == 1, "holding forward during the cancel does not turn or walk the fighter")


func _test_air_cancel() -> void:
	_clear()
	# Launch, jump forward, air light, and heavy pressed during the air light's hitstop.
	var attacker := _fighter(660.0, 1, [H] + _repeat(0, 42) + _repeat(U | R, 3) + [A] + _repeat(0, 6) + [H])
	var target := _fighter(800.0, 2)
	var ticks: int = 0
	while target.combo_hits < 3 and target.state == Fighter.State.LAUNCHED or ticks < 14:
		_run(1)
		ticks += 1
		if ticks > 150:
			break
	_check(target.combo_hits == 3, "launcher, air light cancelled into air heavy: 3 hits (got %d)" % target.combo_hits)
	_check(target.juggle_hits == 2, "both air hits count as juggle hits")


func _test_jump_cancel() -> void:
	_clear()
	# Launch, hold up-forward through the hitstop, then air light and air heavy.
	var attacker := _fighter(660.0, 1, [H] + _repeat(0, 14) + _repeat(U | R, 10) + [A] + _repeat(0, 6) + [H])
	var target := _fighter(800.0, 2)
	_run(13)
	_check(target.state == Fighter.State.LAUNCHED and attacker.hitstop == 9, "the launcher lands")
	_run(9)
	_check(attacker.state == Fighter.State.ATTACK, "up held during the hitstop waits for the freeze to end")
	_run(1)
	_check(attacker.state == Fighter.State.JUMP and attacker.move == null, "then the launcher is cut short by a jump")
	_run(1)
	_check(attacker.height > 0.0 and attacker.x > 660.0, "the jump goes up and forward")
	var ticks: int = 0
	while target.combo_hits < 3 and target.state == Fighter.State.LAUNCHED and ticks < 120:
		_run(1)
		ticks += 1
	_check(target.combo_hits == 3, "launcher, jump cancel, air light, air heavy: 3 hits (got %d)" % target.combo_hits)
	_check(attacker.height > 0.0, "all of it before the attacker lands")


func _test_no_jump_cancel_on_a_miss() -> void:
	_clear()
	var attacker := _fighter(660.0, 1, [H] + _repeat(U, 25))
	_run(22)
	_check(attacker.state == Fighter.State.ATTACK and attacker.height == 0.0, "a launcher that hits nothing can't be jump cancelled")


## A fighter who holds guard from the first tick, facing `facing`.
func _guarding(x: float, team: int, facing: int, ticks: int = 200) -> Fighter:
	var f := _fighter(x, team, _repeat(G, ticks))
	f.facing = facing
	return f


func _test_guard_from_the_front() -> void:
	_clear()
	var attacker := _fighter(620.0, 1, [A])
	var blocker := _guarding(800.0, 2, -1)
	_run(1)
	_check(blocker.state == Fighter.State.BLOCK, "holding guard on the ground blocks")
	_run(8)
	_check(blocker.state == Fighter.State.BLOCK and blocker.combo_hits == 0 and blocker.combo_damage == 0, "a light from the front is blocked: no hit, no damage")
	_check(blocker.hitstop == 2 and attacker.hitstop == 2, "a blocked light freezes both for half its hitstop, at least 2 ticks")
	_check(blocker.flash_ticks == 0, "a blocked hit does not flash")
	_check(attacker.swing_targets.has(blocker), "the swing has used its one hit on the blocker")
	_check(_combat.shake == 0.0, "a blocked hit does not shake the screen")


func _test_guard_from_behind() -> void:
	_clear()
	_fighter(620.0, 1, [A])
	var turned := _guarding(800.0, 2, 1)
	_run(9)
	_check(turned.state == Fighter.State.HITSTUN and turned.combo_damage == 10, "a guard does not cover the back: a hit from behind lands")


func _test_guard_stops_a_launcher() -> void:
	_clear()
	_fighter(620.0, 1, [H])
	var blocker := _guarding(800.0, 2, -1)
	_run(13 + 9)
	_check(blocker.state == Fighter.State.BLOCK and blocker.height == 0.0, "a blocked launcher does not launch")
	_check(_combat.shake == 0.0, "nor shake")


func _test_guard_pushback_and_release() -> void:
	_clear()
	var attacker := _fighter(620.0, 1, [A])
	# Guard held through the hit, then let go 2 ticks into the blockstun.
	var blocker := _fighter(800.0, 2, _repeat(G, 11))
	blocker.facing = -1
	_run(9)
	var before: float = blocker.x
	_run(2 + 3)
	_check(blocker.x > before, "a blocked hit pushes the blocker back (%.0f to %.0f)" % [before, blocker.x])
	_check(blocker.state == Fighter.State.BLOCK, "letting go during blockstun keeps the guard up")
	_run(8)
	_check(blocker.state == Fighter.State.IDLE, "after the blockstun, with guard released, the fighter stands")
	_check(attacker.state == Fighter.State.ATTACK or attacker.state == Fighter.State.IDLE, "the attacker finishes its swing as usual")


func _test_no_guard_in_the_air() -> void:
	_clear()
	var jumper := _fighter(800.0, 2, [U] + _repeat(G, 30))
	_run(5)
	_check(jumper.state == Fighter.State.JUMP, "guard held in the air does nothing")
	_clear()
	var croucher := _fighter(800.0, 2, _repeat(D | G, 5))
	_run(2)
	_check(croucher.state == Fighter.State.BLOCK, "guard with down held blocks too (one guard for now)")


func _test_dodge_through_a_hit() -> void:
	_clear()
	# The light's box is out on tick 9. A dodge pressed on tick 6 is invincible from its tick 2 (tick 8) to tick 11 (tick 17).
	var attacker := _fighter(620.0, 1, [A])
	var dodger := _fighter(800.0, 2, _repeat(0, 5) + [X])
	dodger.facing = -1
	_run(6)
	_check(dodger.state == Fighter.State.DODGE, "the dodge button dodges")
	_run(2)
	_check(dodger.is_invincible() and not dodger.can_be_hit(), "the dodge is invincible from its second tick")
	_run(9)
	_check(dodger.combo_hits == 0 and attacker.swing_targets.is_empty(), "a light swung through a dodging fighter hits nothing")
	_check(dodger.x > 800.0, "a neutral dodge is a step back, away from the way the fighter faces (%.0f)" % dodger.x)


func _test_dodge_direction_and_recovery() -> void:
	_clear()
	var f := _fighter(800.0, 2, [X | Buttons.LEFT] + _repeat(0, 30))
	_run(1)
	_check(f.state == Fighter.State.DODGE and f.dodge_direction == -1, "a dodge with a direction held goes that way")
	_run(f.dodge_invincible_to)
	var at_end_of_iframes: float = f.x
	_check(is_equal_approx(at_end_of_iframes, 800.0 - f.dodge_speed * f.dodge_invincible_to), "it covers dodge_speed a tick while invincible")
	_run(1)
	_check(f.state == Fighter.State.DODGE and f.can_be_hit(), "after the invincible ticks the dodge is still going but can be hit")
	_run(f.dodge_ticks - f.dodge_invincible_to - 1)
	_check(f.state == Fighter.State.IDLE, "the dodge ends after dodge_ticks")
	_check(f.x < at_end_of_iframes and f.x > at_end_of_iframes - f.dodge_speed * 4.0, "the recovery slides a little further and stops")


func _test_dodge_from_guard_not_from_the_air() -> void:
	_clear()
	var blocker := _fighter(800.0, 2, _repeat(G, 3) + [G | X])
	_run(4)
	_check(blocker.state == Fighter.State.DODGE, "a dodge comes out of a guard")
	_clear()
	var jumper := _fighter(800.0, 2, [U, 0, X] + _repeat(0, 10))
	_run(3)
	_check(jumper.state == Fighter.State.JUMP, "there is no dodge in the air")
	_run(40)
	_check(jumper.state != Fighter.State.DODGE, "and the press is not kept for the landing")


## A fighter driven by a brain against `target`, with the two attacks as its moves.
func _enemy(x: float, target: Fighter, seed_value: int = 1) -> Fighter:
	var brain := FighterBrain.new(seed_value)
	var f := _fighter(x, 2, [], target.lane)
	f.moves = [load("res://data/moves/poc/light_2.tres"), load("res://data/moves/poc/light.tres"), load("res://data/moves/poc/heavy.tres")]
	f.input = PlayerInput.new(2, brain)
	brain.fighter = f
	brain.target = target
	return f


func _test_enemy_walks_up_and_attacks() -> void:
	_clear()
	var player := _fighter(600.0, 1)
	var enemy := _enemy(1400.0, player)
	_run(30)
	_check(enemy.x < 1400.0 and enemy.facing == -1, "the enemy walks toward the player and faces it")
	var ticks: int = 0
	while player.combo_hits == 0 and ticks < 400:
		_run(1)
		ticks += 1
	_check(player.combo_hits == 1, "it gets within reach and lands a hit on a player who does nothing (after %d ticks)" % ticks)
	_check(enemy.x - player.x < 300.0, "from within its reach")
	# Each later hit starts a new one-hit combo, so count the times the player is put into a reaction.
	var hits_after_first: int = 0
	var reeling: bool = player.in_hit_reaction()
	for i in 300:
		_run(1)
		if player.in_hit_reaction() and not reeling:
			hits_after_first += 1
		reeling = player.in_hit_reaction()
	_check(hits_after_first >= 1, "it keeps attacking, with rests between swings (%d more hits in 300 ticks)" % hits_after_first)


func _test_enemy_changes_lane_and_sometimes_guards() -> void:
	_clear()
	var player := _fighter(800.0, 1, [], 0)
	var enemy := _enemy(1000.0, player, 7)
	enemy.set_lanes(LANES)
	enemy.lane = 2
	_run(30)
	_check(enemy.lane == 2 and enemy.state != Fighter.State.LANE_CHANGE, "the enemy does not follow a lane change at once")
	_run(90)
	_check(enemy.lane == player.lane, "after a moment it changes lane to reach the player (lane %d)" % enemy.lane)
	# A player who swings over and over at a guarding-capable enemy: it should block some.
	_clear()
	player = _fighter(700.0, 1, _repeat(A, 1) + _repeat(0, 30) + _repeat(A, 1) + _repeat(0, 30) + _repeat(A, 1) + _repeat(0, 30) + _repeat(A, 1) + _repeat(0, 30) + _repeat(A, 1) + _repeat(0, 30) + _repeat(A, 1) + _repeat(0, 30))
	enemy = _enemy(900.0, player, 3)
	var blocked_ticks: int = 0
	for i in 200:
		_run(1)
		if enemy.state == Fighter.State.BLOCK:
			blocked_ticks += 1
	_check(blocked_ticks > 0, "an enemy within reach guards sometimes when the player swings (%d ticks guarding)" % blocked_ticks)


const QCF: Array = [D, D, D | R, D | R, R, R]


func _test_heavy_fireball() -> void:
	_clear()
	var attacker := _fighter(620.0, 1, QCF + [R | H])
	var target := _fighter(1200.0, 2)
	_run(7)
	_check(attacker.move != null and attacker.move.id == &"fireball_heavy", "the fireball motion with heavy is the heavy fireball")
	var ticks: int = 0
	while target.combo_hits == 0 and ticks < 150:
		_run(1)
		ticks += 1
	_check(target.combo_damage == 30, "it hits about twice as hard as the light one (%d)" % target.combo_damage)
	_clear()
	attacker = _fighter(620.0, 1, QCF + [R | H])
	_run(7 + 23)
	_check(_projectiles.count() == 1 and is_equal_approx(_projectiles.rect(0).size.x, Projectiles.RADIUS * 5.0), "and is two and a half times as big (%.0f wide)" % _projectiles.rect(0).size.x)


func _test_heavy_fireball_needs_a_clean_motion() -> void:
	_clear()
	# The same motion, stretched over 30 ticks: its "down" is inside the light's 24-tick window, outside the heavy's 16.
	var slow: Array = _repeat(D, 12) + _repeat(D | R, 12) + _repeat(R, 6)
	var attacker := _fighter(620.0, 1, slow + [R | H])
	_run(slow.size() + 1)
	_check(attacker.move != null and attacker.move.id == &"heavy", "a slow motion with heavy gives the plain heavy, not the heavy fireball (got %s)" % attacker.move.id)
	_clear()
	attacker = _fighter(620.0, 1, slow + [R | A])
	_run(slow.size() + 1)
	_check(attacker.move != null and attacker.move.id == &"fireball", "the same slow motion with light still gives the light fireball")


func _test_blast_every_lane() -> void:
	_clear()
	var attacker := _fighter(900.0, 1, _repeat(D, 2) + [0] + _repeat(D, 2) + [D | A])
	var near := _fighter(1050.0, 2, [], 0)  # another lane, close
	var far := _fighter(1250.0, 2, [], 2)  # too far for the light blast, not for the heavy
	var behind := _fighter(760.0, 2, [], 1)
	_run(7)
	_check(attacker.move != null and attacker.move.id == &"blast_light", "two taps of down and light is the blast")
	_run(30)
	_check(near.combo_damage == 6, "the blast hits a body in another lane (%d damage)" % near.combo_damage)
	_check(behind.combo_damage == 6 and behind.x < 760.0, "and one behind, pushed away from the centre")
	_check(far.combo_hits == 0, "but not one out of its reach")
	_check(near.combo_hits == 1, "each body once")
	_clear()
	attacker = _fighter(900.0, 1, _repeat(D, 2) + [0] + _repeat(D, 2) + [D | H])
	far = _fighter(1250.0, 2, [], 2)
	_run(7)
	_check(attacker.move != null and attacker.move.id == &"blast_heavy", "with heavy it is the big blast")
	_run(45)
	_check(far.combo_damage == 30 and far.state == Fighter.State.LAUNCHED, "which reaches further, hits 30 and launches (%d, %s)" % [far.combo_damage, Fighter.STATE_NAMES[far.state]])


func _test_homing_missiles() -> void:
	_clear()
	var attacker := _fighter(600.0, 1, _repeat(R, 3) + _repeat(D, 3) + [D | R | A])
	var target := _fighter(1300.0, 2, [], 0)  # another lane
	_run(7)
	_check(attacker.move != null and attacker.move.id == &"missiles_light", "forward then down-forward and light fires a missile")
	_run(13)
	_check(_projectiles.count() == 1, "one missile for the light version")
	var ticks: int = 0
	while target.combo_hits == 0 and ticks < 200:
		_run(1)
		ticks += 1
	_check(target.combo_damage == 15, "it homes on a target in another lane and hits it (after %d ticks, %d damage)" % [ticks, target.combo_damage])
	_clear()
	attacker = _fighter(600.0, 1, _repeat(R, 3) + _repeat(D, 3) + [D | R | H])
	target = _fighter(1300.0, 2, [], 2)
	_run(7 + 19 + 12)
	_check(_projectiles.count() == 3, "three missiles for the heavy version, one every 6 ticks (%d)" % _projectiles.count())
	_check(_projectiles.rect(0).size.x > Projectiles.RADIUS * 1.5 * 2.0, "and bigger ones")
	var apart: bool = true
	for a in 3:
		for b in range(a + 1, 3):
			if _projectiles.rect(a).get_center().distance_to(_projectiles.rect(b).get_center()) < Projectiles.RADIUS:
				apart = false
	_check(apart, "they fan out instead of stacking on one another")
	_run(200)
	_check(target.combo_hits == 3, "all three reach a target in another lane (%d hits)" % target.combo_hits)
	# Against several enemies, a volley spreads over them.
	_clear()
	attacker = _fighter(600.0, 1, _repeat(R, 3) + _repeat(D, 3) + [D | R | H])
	var one := _fighter(1300.0, 2, [], 0)
	var two := _fighter(1350.0, 2, [], 1)
	var three := _fighter(1400.0, 2, [], 2)
	_run(240)
	_check(one.combo_hits == 1 and two.combo_hits == 1 and three.combo_hits == 1, "three missiles against three enemies take one each (%d, %d, %d)" % [one.combo_hits, two.combo_hits, three.combo_hits])


func _test_super_fireball_pierces() -> void:
	_clear()
	var attacker := _fighter(400.0, 1, QCF + QCF + [R | H])
	var first := _fighter(900.0, 2)
	var second := _fighter(1200.0, 2)
	_run(13)
	_check(attacker.move != null and attacker.move.id == &"super_fireball", "the fireball motion twice with heavy is the super")
	_run(200)
	_check(first.combo_damage == 40 and second.combo_damage == 40, "it goes through the first target and hits the second (%d, %d)" % [first.combo_damage, second.combo_damage])
	_check(first.combo_hits == 1, "each only once")


func _test_holding_down_is_not_two_taps() -> void:
	_clear()
	var crouched := _fighter(900.0, 1, _repeat(D, 10) + [D | A])
	_run(11)
	_check(crouched.move != null and crouched.move.id == &"light", "holding down then light is a plain light, not the blast (got %s)" % crouched.move.id)


func _test_a_quick_back_tap_does_not_turn() -> void:
	_clear()
	var f := _fighter(900.0, 1, _repeat(L, 3) + _repeat(0, 2) + _repeat(L, 6))
	_run(3)
	_check(f.facing == 1, "three ticks of back do not turn the fighter")
	_run(8)
	_check(f.facing == -1, "holding it longer does")
