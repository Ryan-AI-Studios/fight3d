# A cut's blade and hands move without a jump from the first tick back to the
# guard: sampled far finer than a tick, as frames draw fractions of one, with
# opponents ahead, to either side and below, and with short recoveries.
extends RefCounted

const AttackPose := preload("res://view/attack_pose.gd")
const Loader := preload("res://data/loader.gd")
const Units := preload("res://view/units.gd")
const ViewMoves := preload("res://view/view_moves.gd")

const STEP: float = 0.02
## The most in one step: the fastest swing turns 75 degrees in a whole tick, and
## the way back of a single tick a few times that.
const TURNS: float = 10.0
const MOVES: float = 0.04
## And across a seam, where the parts of the move meet, on a half or whole tick:
## next to nothing from just before it to just after.
const NEAR: float = 0.0001
const SEAM: float = 0.2
const SEAM_MOVES: float = 0.005


func run(t: RefCounted) -> void:
	var rules: Dictionary = Loader.load_rules().rules
	var height: float = float(rules.fighters[0].height) / Units.METER
	for name: String in rules.fighters[0].moves:
		# As the body is shown it.
		var move: Dictionary = ViewMoves.for_body(rules.fighters[0].moves[name])
		if move.kind == "kick":
			continue
		var live_end: int = int(move.start) - 1 + int(move.live)
		var totals: Array[int] = [int(move.total)]
		# A throw starts no string, so nothing ever cuts its way back short.
		for short: int in 0 if move.has("cast") else 6:
			totals.append(live_end + short + 1)
		for total: int in totals:
			var cut: Dictionary = move.duplicate()
			cut.total = total
			if total == int(move.total) and move.kind == "horizontal":
				_held(t, move, height, name)
			for chest: Vector3 in _chests(move, height):
				_check(t, cut, height, chest, "%s, %d ticks back, chest %s" % [name, total - live_end, chest])


# A horizontal is never aimed outside its arc or past its reach, and its body
# turns one way through the live ticks.
func _held(t: RefCounted, move: Dictionary, height: float, name: String) -> void:
	var cover: float = Units.radians(float(move.cover))
	var reach: float = float(move.reach) / Units.METER
	for chest: Vector3 in [Vector3(1.0, 1.2, 5.0), Vector3(1.0, 1.2, -5.0), Vector3(9.0, 1.2, 1.0)]:
		var at: Vector3 = AttackPose.contact(move, height, chest)
		t.ok(absf(atan2(at.z, at.x)) <= cover + 0.001 and Vector2(at.x, at.z).length() <= reach + 0.001,
				"%s: aimed within its arc and reach at %s, not %s" % [name, chest, at])
	var turns: Array[float] = []
	for tick: int in int(move.live):
		turns.append(AttackPose.at(move, float(move.start) - 1.0 + tick, height).yaw)
	for i: int in range(1, turns.size()):
		t.ok(turns[i] >= turns[i - 1], "%s: the body does not turn back on live tick %d" % [name, i])


# Ahead, to each edge of what the move covers, close and far, and below one who
# has jumped.
func _chests(move: Dictionary, height: float) -> Array[Vector3]:
	var up: float = height * AttackPose.CHEST
	var chests: Array[Vector3] = [Vector3.INF, Vector3(1.3, up, 0.0)]
	for side: float in [-1.0, 1.0]:
		if move.kind == "horizontal":
			var round_to: float = Units.radians(float(move.cover)) * side
			chests.append(Vector3(cos(round_to), 0.0, sin(round_to)) * 1.2 + Vector3(0.0, up, 0.0))
		else:
			chests.append(Vector3(0.75, up, float(move.cover) / Units.METER * side))
	if move.direction == "air":
		chests.append(Vector3(0.9, up - 0.6, 0.0))
	return chests


# Only the first jump of each case is reported.
func _check(t: RefCounted, move: Dictionary, height: float, chest: Vector3, where: String) -> void:
	var before: Dictionary = AttackPose.at(move, 0.0, height, {}, chest)
	var turn: float = 0.0
	var travel: float = 0.0
	var flung: float = 0.0
	var turn_at: float = 0.0
	var travel_at: float = 0.0
	for i: int in range(1, int(float(move.total) / STEP) + 1):
		var now: Dictionary = AttackPose.at(move, i * STEP, height, {}, chest)
		var turned: float = rad_to_deg((before.blade as Vector3).angle_to(now.blade))
		var moved: float = (before.hand as Vector3).distance_to(now.hand)
		# A throwing hand flings faster than the sword hand travels.
		if move.has("cast"):
			flung = maxf(flung, (before.get("off_hand", now.off_hand) as Vector3).distance_to(now.off_hand))
		if turned > turn:
			turn_at = i * STEP
		if moved > travel:
			travel_at = i * STEP
		turn = maxf(turn, turned)
		travel = maxf(travel, moved)
		before = now
	t.ok(turn < TURNS, "%s: the blade jumps %.0f degrees near tick %.2f" % [where, turn, turn_at])
	t.ok(travel < MOVES, "%s: the hands jump %.2f m near tick %.2f" % [where, travel, travel_at])
	t.ok(flung < MOVES * 2.0, "%s: the free hand jumps %.2f m" % [where, flung])
	var seam: float = 0.0
	var seam_at: float = 0.0
	var parted: float = 0.0
	var parted_at: float = 0.0
	for half: int in range(1, int(move.total) * 2):
		var early: Dictionary = AttackPose.at(move, half * 0.5 - NEAR, height, {}, chest)
		var late: Dictionary = AttackPose.at(move, half * 0.5 + NEAR, height, {}, chest)
		var turned: float = rad_to_deg((early.blade as Vector3).angle_to(late.blade))
		var gap: float = (early.hand as Vector3).distance_to(late.hand)
		if move.has("cast"):
			gap = maxf(gap, (early.off_hand as Vector3).distance_to(late.off_hand))
		# No number is an endless seam, which nothing after it hides.
		turned = turned if is_finite(turned) else INF
		gap = gap if is_finite(gap) else INF
		if turned > seam:
			seam = turned
			seam_at = half * 0.5
		if gap > parted:
			parted = gap
			parted_at = half * 0.5
	t.ok(seam < SEAM, "%s: the blade has a seam of %.1f degrees at tick %.1f" % [where, seam, seam_at])
	t.ok(parted < SEAM_MOVES, "%s: the hands have a seam of %.3f m at tick %.1f" % [where, parted, parted_at])
	var guard: Dictionary = AttackPose.guard(height)
	t.ok((before.blade as Vector3).angle_to(guard.blade) < 0.02 and (before.hand as Vector3).distance_to(guard.hand) < 0.02,
			where + ": the move ends at the guard")
