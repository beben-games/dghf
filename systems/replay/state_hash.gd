class_name StateHash
extends RefCounted
## One number for what a fight looks like on a tick (issue #120): where every
## body is and what it is doing, the projectiles in flight, and whatever else
## the stage adds. Two runs that give the same number on every check have been
## the same fight. Only what the fight itself keeps goes in, nothing that is
## drawn or heard.


static func of(bodies: Array[Body], projectiles: Projectiles, more: Array = []) -> int:
	var state: Array = [bodies.size(), more]
	for body in bodies:
		state.append_array([
			body.x, body.lane, body.height, body.vertical_speed, body.state, body.state_ticks, body.facing,
			body.health, body.hitstop, body.move.id if body.move != null else &"", body.move_frame,
			body.hits_taken, body.combo_hits, body.combo_damage, body.juggle_hits,
		])
		if body is Fighter:
			var fighter: Fighter = body
			state.append_array([fighter.mana, fighter.guard])
			# The clock of mana that refills by itself (issue #238), only for a fighter who has
			# one: a fight without one is the same list as before, and the kept replays match.
			if fighter.mana_regen_every > 0:
				state.append(fighter.mana_regen_ticks)
			# What only some characters have is there only while it differs from a fighter's
			# own, so one Jeanne alone hashes as she always did (issue #239).
			if fighter.buff_left > 0:
				state.append_array([fighter.buff_left, fighter.buff_damage, fighter.buff_speed])
			if fighter.passing():
				state.append(fighter.pass_targets.size())
		elif body is CrowdBody:
			var small: CrowdBody = body
			state.append_array([
				small.kind.id if small.kind != null else &"", small.shield, small.has_token, small.rest,
				small.side, small.wanted_direction, small.flank_lane, small.taunt_wait,
			])
	if projectiles != null:
		state.append(projectiles.count())
		for i in projectiles.count():
			state.append_array([projectiles.kind(i), projectiles.rect(i), projectiles.lane(i), projectiles.team(i)])
	return hash(state)
