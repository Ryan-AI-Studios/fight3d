# The sword hand's turn and the elbow's swing through a cut, as tests/make_turns.gd
# worked them out, so that no tick has to chase the pose before it. What the hand
# does depends on the attack's time alone: a freeze, a rewind or a fraction of a
# tick all find the same pose.
extends RefCounted

const Turns := preload("res://view/model/turns.gd")
const AttackPose := preload("res://view/attack_pose.gd")

## The attack being made, "" for none, and its time; set before each pose.
var attack: String = ""
## The arms of the model posed: upper and lower, in meters.
var arms := Vector2.ZERO
## For tests/make_turns.gd, which is finding the turns: the plan is not followed,
## and the hand is looked for everywhere, near this pair where it is not [].
var finding: bool = false
var near: Array = []

var _time: float = 0.0
var _start: int = 0
var _total: float = 0.0
var _holds: bool = false
# Per move: whether its entry was worked out from the move as it is now.
var _known: Dictionary = {}


## What a move's turns depend on besides the model: its timing and its poses.
static func key(move: Dictionary, height: float) -> String:
	var said: Array = [int(move.start), int(move.live), int(move.total)]
	for tick: int in int(move.total):
		var pose: Dictionary = AttackPose.at(move, float(tick), height)
		for part: Vector3 in [pose.hand, (pose.blade as Vector3).normalized()]:
			said.append_array([roundi(part.x * 100.0), roundi(part.y * 100.0), roundi(part.z * 100.0)])
		said.append_array([roundi(float(pose.lean) * 100.0), roundi(float(pose.yaw) * 100.0),
				roundi(float(pose.hip) * 100.0)])
	return str(said).md5_text()


## Tells the next now() the attack's time, the move or {} for none, and the height
## its poses are drawn at.
func at(attack_time: float, move: Dictionary, height: float) -> void:
	_time = attack_time
	_holds = false
	if not Turns.TURNS.has(attack) or move.is_empty() \
			or arms.distance_to(Vector2(Turns.ARMS[0], Turns.ARMS[1])) > 0.005:
		return
	_start = int(move.start)
	_total = float(move.total)
	var named: int = move.hash()
	if not _known.has(named):
		_known[named] = key(move, height) == Turns.TURNS[attack][0]
	_holds = _known[named]


## The hand, in the chest's space, and the swing to turn about, or [] where there
## is no plan.
func now() -> Array:
	if finding:
		return near
	if not _holds:
		return []
	var since: float = _time - _start
	var before: Array = [-float(_start), Turns.REST[0], Turns.REST[1]]
	for row: Array in (Turns.TURNS[attack][1] as Array) + [[_total - _start, Turns.REST[0], Turns.REST[1]]]:
		if since < float(row[0]):
			var share: float = clampf((since - float(before[0]))
					/ maxf(float(row[0]) - float(before[0]), 0.001), 0.0, 1.0)
			return [(before[1] as Quaternion).slerp(row[1], share),
					lerpf(float(before[2]), float(row[2]), share)]
		before = row
	return [before[1], before[2]]
