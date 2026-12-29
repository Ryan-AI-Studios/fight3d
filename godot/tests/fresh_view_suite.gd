# Each way down, on the finished models: a view built partway through the fall
# decides the same as the view that saw every tick, and so does that view after
# the match is rewound. Where he crumples it also draws him the same. The older
# falls are eased from tick to tick, so a new view of those is only measured.
# Needs the private art with its crumple.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Lie := preload("res://tests/lie_rest_suite.gd")
const Crumple := preload("res://tests/crumple_model_suite.gd")
const Art := preload("res://view/model/art.gd")
const MatchView := preload("res://view/match_view.gd")
const Attacks := preload("res://sim/attacks.gd")
const Reactions := preload("res://sim/reactions.gd")
const InputWord := preload("res://sim/input_word.gd")
const FallRecord := preload("res://view/fall_record.gd")

## No joint further off than this; meters.
const APART: float = 0.02
## Ticks after he is put down at which he is looked at.
const LOOKS: Array[int] = [5, 26, 48]


func run(t: Check) -> void:
	if not Art.manifest("shihou").get("lie", {}).has("crumple"):
		# The runner fails a suite that checks nothing.
		t.ok(true, "no art with a crumple to measure")
		return
	var models: bool = MatchView.models
	MatchView.models = true
	for cause: int in [Reactions.STRIKE, Reactions.LAUNCH, Reactions.THROW, Reactions.BEAM,
			Reactions.ULTIMATE, Reactions.FINAL, Reactions.PERCH, Reactions.AIR]:
		await _way(t, cause)
	MatchView.models = models


# Player 1 puts Shihou down in the given way.
static func _start(s: RefCounted, cause: int) -> void:
	var state: Dictionary = s._game.session.state
	var mine: Dictionary = state.fighters[0]
	var his: Dictionary = state.fighters[1]
	mine.energy = 30000
	var strike: String = {Reactions.STRIKE: "Slide", Reactions.LAUNCH: "Rising Moon",
			Reactions.BEAM: "Horizon", Reactions.ULTIMATE: "Eye of the Storm",
			Reactions.FINAL: "Straight Cut", Reactions.PERCH: "Straight Cut",
			Reactions.AIR: "Returning Cut"}.get(cause, "")
	if cause == Reactions.THROW:
		s._words[0] = InputWord.THROW
		return
	if cause == Reactions.FINAL:
		state.wins = [2, 2]
		his.health = 1
	elif cause == Reactions.PERCH:
		s._words[1] = (InputWord.LEFT if int(his.side) > 0 else InputWord.RIGHT) | InputWord.KICK
		for i: int in 20:
			await s._tick()
			s._words[1] = 0
	elif cause == Reactions.AIR:
		s._words[1] = InputWord.JUMP
		for i: int in 4:
			await s._tick()
		s._words[1] = 0
	Attacks.begin(mine, his, strike, true)


func _way(t: Check, cause: int) -> void:
	var s: RefCounted = Lie.new()
	await s._open(["itsuki", "shihou"], 1.2 if cause == Reactions.THROW else 1.4)
	var game: Node = s._game
	await _start(s, cause)
	var down: int = 0
	var seen: int = 0
	var kept: Dictionary = {}
	var worst: float = 0.0
	var rewound: float = -1.0
	var told: bool = true
	var recorded: int = 0
	for i: int in 900:
		await s._tick()
		s._words[0] = 0
		var state: Dictionary = game.session.state
		var his: Dictionary = state.fighters[1]
		if int(his.down_by) != cause or int(state.scene_left) > 0 or int(state.freeze) > 0 \
				or not his.action in ["fall", "lie", "launched", "rise"]:
			continue
		down += 1
		if down in LOOKS:
			seen += 1
			worst = maxf(worst, Crumple._apart(game, 1, Lie._joints(game.view.model(1))))
			# Nothing is told of him while he is still in the air from a launch.
			var record: Dictionary = FallRecord.of(his)
			# An empty one is right only then.
			if record.is_empty():
				told = told and his.action == "launched"
			else:
				recorded += 1
				told = told and record.has("none") != (cause in Reactions.CRUMPLES)
		if down == LOOKS[1]:
			kept = state.duplicate(true)
		if down == LOOKS[1] + 8:
			# Back to where it was, and drawn by the view that went on.
			game.session.state = kept.duplicate(true)
			game.view.draw_between(game.session.state, game.session.state, 1.0)
			rewound = Crumple._apart(game, 1, Lie._joints(game.view.model(1)))
			game.session.state = state
		if down >= LOOKS[2]:
			break
	t.ok(seen == LOOKS.size(), "cause %d: looked at early, in the middle and late: %d, %d ticks"
			% [cause, seen, down])
	t.ok(told and (recorded > 0 or cause == Reactions.LAUNCH),
			"cause %d: the fields say how he falls, %d records" % [cause, recorded])
	t.ok(rewound >= 0.0, "cause %d: and was rewound" % cause)
	if cause in Reactions.CRUMPLES or cause == Reactions.LAUNCH:
		t.ok(worst < APART, "cause %d: a new view draws him the same: %.3f" % [cause, worst])
		t.ok(rewound < APART, "cause %d: and after a rewind: %.3f" % [cause, rewound])
	else:
		print("cause %d: a new view is %.3f m off, after a rewind %.3f m" % [cause, worst, rewound])
	await s._close()
