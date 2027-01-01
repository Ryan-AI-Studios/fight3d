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
## Mountain Fall's front elbow crossed in one tick, behind to front.
## [arm, ticks from the blow, way]: out to the side, up and forward past the ear.
const OVER_TOP: Array = [
		[0, -5, Vector3(-0.41, 0.15, -0.9)], [0, -4, Vector3(0.35, 0.65, -0.67)],
		[0, -3, Vector3(0.6, 0.55, -0.58)], [0, -2, Vector3(0.301, -0.071, -0.951)]]

## Tail Feint's front elbow stood behind his back as the staff went up: out to
## his side, then eased down over ticks 5 to 7. Set out to the side up to tick 5
## alone, it fell in one tick; brought down any sooner, it is behind his back.
## The ways further down that turn an arm over several ticks were read off the
## drawn arm: as even round its shoulder to hand line as the hands allow.
const OUT_TO_SIDE: Array = [
		[0, -24, Vector3(-0.427, -0.351, -0.833)], [0, -23, Vector3(-0.286, -0.047, -0.957)],
		[0, -22, Vector3(-0.169, -0.594, -0.787)], [0, -21, Vector3(-0.021, -0.906, -0.422)],
		[0, -20, Vector3(0.148, -0.954, 0.259)]]

## Toe Crusher's front hand crosses to his right side: the elbow goes in front of
## his chest, where it stood level behind it.
const FORWARD: Array = [
		[0, -15, Vector3(0.778, -0.615, 0.130)], [0, -14, Vector3(0.953, -0.268, 0.138)],
		[0, -13, Vector3(0.973, -0.188, 0.135)], [0, -12, Vector3(0.976, -0.186, 0.112)],
		[0, -11, Vector3(0.991, -0.130, 0.019)], [0, -10, Vector3(0.981, -0.192, 0.030)],
		[0, -9, Vector3(0.974, -0.217, 0.058)], [0, -8, Vector3(0.988, -0.151, 0.021)],
		[0, -7, Vector3(0.994, -0.108, 0.008)], [0, -6, Vector3(0.996, 0.073, -0.059)],
		[0, -5, Vector3(0.965, 0.214, -0.151)], [0, -4, Vector3(0.976, 0.057, -0.209)],
		[0, -3, Vector3(0.692, -0.544, -0.475)], [0, -2, Vector3(0.280, -0.884, -0.373)],
		[0, 3, Vector3(0.087, -0.994, -0.060)], [0, 4, Vector3(0.105, -0.989, -0.100)],
		[0, 5, Vector3(0.109, -0.990, -0.090)], [0, 6, Vector3(0.116, -0.989, -0.092)],
		[0, 7, Vector3(0.123, -0.988, -0.094)], [0, 8, Vector3(0.160, -0.968, -0.193)],
		[0, 9, Vector3(0.165, -0.963, -0.214)], [0, 10, Vector3(0.171, -0.958, -0.230)],
		[0, 11, Vector3(0.176, -0.957, -0.233)], [0, 12, Vector3(0.178, -0.960, -0.217)],
		[0, 13, Vector3(0.175, -0.964, -0.199)], [0, 14, Vector3(0.168, -0.963, -0.209)]]

## Monkey Leap's front elbow, the same fault as Toe Crusher's, cured the same way.
const LEAP_FORWARD: Array = [
		[0, -20, Vector3(0.743, -0.651, 0.159)], [0, -19, Vector3(0.997, -0.005, 0.072)],
		[0, -18, Vector3(0.983, 0.137, 0.125)], [0, -17, Vector3(0.939, 0.313, -0.145)],
		[0, -16, Vector3(0.727, 0.578, -0.370)], [0, -15, Vector3(0.686, 0.642, -0.343)],
		[0, -14, Vector3(0.879, 0.425, -0.217)], [0, -13, Vector3(0.983, 0.094, -0.156)],
		[0, -12, Vector3(0.938, -0.290, -0.188)],
		# The rear elbow swung round in one tick as the staff went up. A path within the
		# wrist, picked over these ticks together.
		[1, -19, Vector3(-0.219, 0.571, 0.791)], [1, -18, Vector3(-0.551, 0.384, 0.741)],
		[1, -17, Vector3(-0.495, 0.861, -0.117)], [1, -16, Vector3(-0.582, -0.293, 0.759)],
		[1, -15, Vector3(-0.465, -0.582, 0.667)]]

## Double Drop's, the same.
const DROP_UP: Array = [
		[1, -13, Vector3(-0.436, 0.683, 0.585)], [1, -12, Vector3(-0.058, 0.982, -0.182)],
		[1, -11, Vector3(0.317, 0.545, 0.776)], [1, -10, Vector3(0.207, -0.038, -0.978)],
		[1, -9, Vector3(-0.247, -0.19, -0.95)], [1, -8, Vector3(-0.549, -0.278, -0.788)]]


## Felled Tree's front elbow stood behind him as the staff came over: up and
## round the front.
const FELLED_ROUND: Array = [
		[0, -8, Vector3(0.039, -0.099, -0.994)], [0, -7, Vector3(0.345, 0.056, -0.937)],
		[0, -6, Vector3(0.337, 0.140, -0.931)], [0, -5, Vector3(0.577, 0.078, -0.813)],
		[0, -4, Vector3(0.601, -0.370, -0.708)], [0, -3, Vector3(0.489, -0.721, -0.491)]]

## Root and Branch's front elbow stood behind him as the staff came down: up and
## round the front.
const ROOT_ROUND: Array = [
		[0, -6, Vector3(-0.421, -0.046, -0.906)], [0, -5, Vector3(-0.134, -0.003, -0.991)],
		[0, -4, Vector3(-0.013, 0.006, -1.000)], [0, -3, Vector3(0.008, -0.607, -0.794)],
		# The rear elbow flipped from behind his head to before his face.
		[1, -13, Vector3(-0.829, -0.375, -0.414)], [1, -12, Vector3(-0.571, -0.567, -0.594)],
		[1, -11, Vector3(-0.277, -0.689, -0.670)], [1, -10, Vector3(0.030, -0.739, -0.673)],
		[1, -9, Vector3(0.371, -0.711, -0.597)], [1, -8, Vector3(0.352, -0.758, -0.549)]]

## Air Smash's, the same.
const SMASH_ROUND: Array = [
		[0, -6, Vector3(-0.383, -0.040, -0.923)], [0, -5, Vector3(-0.283, -0.186, -0.941)],
		[0, -4, Vector3(-0.241, 0.105, -0.965)],
		# The rear elbow flipped as Root and Branch's did.
		[1, -10, Vector3(-0.436, -0.793, -0.426)], [1, -9, Vector3(-0.062, -0.790, -0.610)],
		[1, -8, Vector3(-0.025, -0.758, -0.652)], [1, -7, Vector3(0.008, -0.760, -0.650)]]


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
	for row: int in chests.size():
		# Halfway needs a tick either side; a way given does not.
		if int(rows[row * ArmPlan.WIDE]) != time \
				or toward == Vector3.ZERO and (row == 0 or row == chests.size() - 1):
			continue
		var half: Vector3 = toward.normalized()
		if toward == Vector3.ZERO:
			var ways: Array[Vector3] = []
			for i: int in [row - 1, row + 1]:
				var from: int = i * ArmPlan.WIDE + 5 + arm * 8
				ways.append((chests[i] as Quaternion)
						* Vector3(rows[from], rows[from + 1], rows[from + 2]).normalized())
			half = (chests[row] as Quaternion).inverse() * _round(ways[0], ways[1], 0.5)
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
