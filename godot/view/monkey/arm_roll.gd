# Where the rear upper arm's roll about its own length is re-spread over a
# strike, so that the shoulder never turns over in one picture. Only that bone
# rolls: the elbow and the hand stay where the plan has them.
extends RefCounted

## Per strike, runs of [ticks from the blow, the roll on the chest in degrees].
## The first and last of a run say only where it begins and ends: the pose's own
## roll is left there, and eased from and to. Angles run on past half a turn.
const RUNS: Dictionary = {
	"Pole Drop": [[[-14, 0], [-13, 172], [-12, 0]],
			[[-7, 0], [-6, 155], [-5, 194], [-4, 233], [-3, 272], [-2, 0]]],
	"Double Drop": [[[-13, 0], [-12, -155], [-11, 0]],
			[[-8, 0], [-7, 141], [-6, 112], [-5, 83], [-4, 54], [-3, 25], [-2, -4],
			[-1, 0]]],
	"Stone Rhythm": [[[-7, 0], [-6, 84], [-5, 51], [-4, 18], [-3, -15], [-2, 0]]],
	"Grass Sweep": [[[-3, 0], [-2, 2], [-1, 0]]],
	# The short way from one side to the other, not over the shoulder's back.
	"Felled Tree": [[[3, 0], [4, -60], [5, -30], [6, -10], [7, 10], [8, 0]]],
}

## Strikes where the roll is also held to this much a tick: their shoulder turns
## over at one distance and not at another, which no run above can say.
const HELD: Array[String] = ["Monkey Leap", "Millwheel", "Air Swing"]
const TICK: float = PI * 0.25


## [roll in radians, how much of the way to it], or nothing outside every run.
## time is the attack's, start the move's.
static func at(name: String, time: float, start: int) -> Vector2:
	var since: float = time - start
	for run: Array in RUNS.get(name, []):
		var last: int = run.size() - 1
		if since <= run[0][0] or since >= run[last][0]:
			continue
		var i: int = 1
		while since > run[i][0]:
			i += 1
		var share: float = (since - run[i - 1][0]) / (run[i][0] - run[i - 1][0])
		if i == 1:
			return Vector2(deg_to_rad(run[1][1]), share)
		if i == last:
			return Vector2(deg_to_rad(run[i - 1][1]), 1.0 - share)
		return Vector2(deg_to_rad(lerpf(run[i - 1][1], run[i][1], share)), 1.0)
	return Vector2.ZERO


## Rolls the rear upper arm to it; what hangs off it keeps its turn.
static func apply(rig: RefCounted, to: Vector2) -> void:
	if to.y <= 0.0:
		return
	var now: float = _of(rig)
	_turn(rig, wrapf(to.x - now, -PI, PI) * to.y)


## Keeps the roll of a HELD strike near last, the roll last drawn or INF, and
## gives what is drawn.
static func held(rig: RefCounted, name: String, last: float, passed: float) -> float:
	var now: float = _of(rig)
	if last == INF or not HELD.has(name):
		return now
	var by: float = wrapf(now - last, -PI, PI)
	var most: float = TICK * passed
	if absf(by) <= most:
		return now
	var to: float = last + clampf(by, -most, most)
	_turn(rig, wrapf(to - now, -PI, PI))
	return to


# The rear upper arm's roll about its own length from rest, on the chest.
static func _of(rig: RefCounted) -> float:
	var along: Vector3 = (rig.rest("RightLowerArm") - rig.rest("RightUpperArm")).normalized()
	var own: Quaternion = ((rig.turned("UpperChest") as Basis).inverse()
			* (rig.turned("RightUpperArm") as Basis)).get_rotation_quaternion()
	return 2.0 * atan2(Vector3(own.x, own.y, own.z).dot(along), own.w)


static func _turn(rig: RefCounted, by: float) -> void:
	var line: Vector3 = (rig.at("RightLowerArm") - rig.at("RightUpperArm")).normalized()
	var fore: Basis = rig.turned("RightLowerArm")
	var hand: Basis = rig.turned("RightHand")
	rig.turn("RightUpperArm", Basis(line, by) * (rig.turned("RightUpperArm") as Basis))
	rig.turn("RightLowerArm", fore)
	rig.turn("RightHand", hand)
