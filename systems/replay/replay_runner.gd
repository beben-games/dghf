class_name ReplayRunner
extends RefCounted
## Plays a Replay on a fresh stage as fast as it goes, without a window (issue
## #120): for the tests and for tools/replay/check.gd.

const STAGE: String = "res://scenes/levels/poc_stage/poc_stage.tscn"


## Plays `replay` under `parent`, whose tree must be running, and returns the
## session: `diverged_at` is -1 when the fight matched on every check. With
## `bless` the replay's checks are rewritten from this run.
static func run(replay: Replay, parent: Node, bless: bool = false) -> ReplaySession:
	var before: PocStage.Mode = PocStage.mode
	PocStage.replay = replay
	PocStage.bless = bless
	var stage: PocStage = (load(STAGE) as PackedScene).instantiate()
	parent.add_child(stage)
	var session: ReplaySession = stage.session
	while not session.over:
		stage.tick()
	stage.free()
	PocStage.mode = before
	return session
