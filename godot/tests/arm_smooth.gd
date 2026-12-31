# The last pass over a planned strike's rows: no hand, elbow or grip goes out and
# straight back in a tick. Smoothed as drawn, the chest's turn and all, with the
# hit-stop's row held as it was solved. Not a suite.
extends RefCounted

const ArmPlan := preload("res://view/monkey/arm_plan.gd")

## A tick lies off its neighbours' way when it is this far from both, in radians
## and in meters along the staff, and they are much nearer each other.
const TURN: float = PI / 12.0
const PLACE: float = 0.02
const BETWEEN: float = 0.6
const MOST_PASSES: int = 200
## Mountain Fall's front elbow crossed in one tick, out to the side and over.
## [arm, ticks from the blow, way]: round below and clear of the chest, no tick
## out of the range as the game applies it, live or in the suites.
const ROUND_BELOW: Array = [[0, -6, Vector3(-0.827, -0.549, 0.117)],
		[0, -5, Vector3(-0.652, -0.734, 0.193)], [0, -4, Vector3(-0.587, -0.793, 0.164)],
		[0, -3, Vector3(-0.12, -0.75, 0.65)], [0, -2, Vector3(0.271, -0.776, 0.57)]]


## rows are the flat rows of make_arm_turns, trunks the chest's turn at each and
## held the row the hit-stop shows.
static func run(rows: Array, trunks: Array, held: int) -> void:
	for arm: int in 2:
		var turns: Array = []
		var ways: Array = []
		var places: Array = []
		for i: int in trunks.size():
			var from: int = i * ArmPlan.WIDE + 1 + arm * 8
			turns.append((trunks[i] as Quaternion) * Quaternion(rows[from], rows[from + 1],
					rows[from + 2], rows[from + 3]).normalized())
			ways.append((trunks[i] as Quaternion) * Vector3(rows[from + 4], rows[from + 5],
					rows[from + 6]).normalized())
			places.append(float(rows[from + 7]))
		var times: Array = range(trunks.size()).map(func(i: int) -> float: return rows[i * ArmPlan.WIDE])
		_level(turns, times, held, TURN, func(a: Quaternion, b: Quaternion) -> float: return a.angle_to(b),
				func(a: Quaternion, b: Quaternion, by: float) -> Quaternion: return a.slerp(b, by))
		_level(ways, times, held, TURN, func(a: Vector3, b: Vector3) -> float: return a.angle_to(b), _round)
		_level(places, times, held, PLACE, func(a: float, b: float) -> float: return absf(a - b),
				func(a: float, b: float, by: float) -> float: return lerpf(a, b, by))
		for i: int in trunks.size():
			if i == held:
				continue
			var from: int = i * ArmPlan.WIDE + 1 + arm * 8
			var back: Quaternion = (trunks[i] as Quaternion).inverse()
			var turn: Quaternion = back * (turns[i] as Quaternion)
			var way: Vector3 = back * (ways[i] as Vector3)
			rows[from] = turn.x
			rows[from + 1] = turn.y
			rows[from + 2] = turn.z
			rows[from + 3] = turn.w
			for k: int in 3:
				rows[from + 4 + k] = way[k]
			rows[from + 7] = places[i]


# One hand on one tick, halfway round from the tick before to the tick after, as
# the camera sees it: the chest turns between them.
static func halfway(rows: Array, chests: Array, arm: int, time: int) -> void:
	for row: int in range(1, chests.size() - 1):
		if int(rows[row * ArmPlan.WIDE]) != time:
			continue
		var turns: Array[Quaternion] = []
		for i: int in [row - 1, row + 1]:
			var from: int = i * ArmPlan.WIDE + 1 + arm * 8
			turns.append((chests[i] as Quaternion)
					* Quaternion(rows[from], rows[from + 1], rows[from + 2], rows[from + 3]).normalized())
		var half: Quaternion = (chests[row] as Quaternion).inverse() * turns[0].slerp(turns[1], 0.5)
		for k: int in 4:
			rows[row * ArmPlan.WIDE + 1 + arm * 8 + k] = [half.x, half.y, half.z, half.w][k]
		return


# One elbow's way on one tick, halfway round from the tick before to the tick
# after, as halfway does the hand's turn. Or the way given, in the chest's space,
# where halfway will not do: a path picked over several ticks.
static func halfway_way(rows: Array, chests: Array, arm: int, time: int,
		toward := Vector3.ZERO) -> void:
	for row: int in range(1, chests.size() - 1):
		if int(rows[row * ArmPlan.WIDE]) != time:
			continue
		var ways: Array[Vector3] = []
		for i: int in [row - 1, row + 1]:
			var from: int = i * ArmPlan.WIDE + 5 + arm * 8
			ways.append((chests[i] as Quaternion)
					* Vector3(rows[from], rows[from + 1], rows[from + 2]).normalized())
		var half: Vector3 = (chests[row] as Quaternion).inverse() * _round(ways[0], ways[1], 0.5)
		if toward != Vector3.ZERO:
			half = toward.normalized()
		for k: int in 3:
			rows[row * ArmPlan.WIDE + 5 + arm * 8 + k] = half[k]
		return


# Puts each tick that lies far off its neighbours' way onto it, until none is left.
static func _level(values: Array, times: Array, held: int, least: float, apart: Callable,
		toward: Callable) -> void:
	for pass_of: int in MOST_PASSES:
		var moved: bool = false
		for i: int in range(1, values.size() - 1):
			if i == held:
				continue
			var before: float = apart.call(values[i - 1], values[i])
			var after: float = apart.call(values[i], values[i + 1])
			var across: float = apart.call(values[i - 1], values[i + 1])
			if minf(before, after) <= least or across >= maxf(before, after) * BETWEEN:
				continue
			values[i] = toward.call(values[i - 1], values[i + 1],
					(float(times[i]) - float(times[i - 1])) / (float(times[i + 1]) - float(times[i - 1])))
			moved = true
		if not moved:
			return
	print("still off its neighbours after %d passes" % MOST_PASSES)


# Part of the way round from one way to another, though they point opposite.
static func _round(from: Vector3, to: Vector3, by: float) -> Vector3:
	var axis: Vector3 = from.cross(to)
	if axis.length_squared() < 1e-10:
		axis = from.cross(Vector3.UP if absf(from.y) < 0.9 else Vector3.RIGHT)
	return from.rotated(axis.normalized(), from.angle_to(to) * by)
