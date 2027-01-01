# The sword hand's turn and the elbow's swing through a cut, as tests/make_turns.gd
# worked them out, so that no tick has to chase the pose before it. What the hand
# does depends on the attack's time alone: a freeze, a rewind or a fraction of a
# tick all find the same pose.
extends RefCounted

const Turns := preload("res://view/model/turns.gd")
const TurnsMore := preload("res://view/model/turns_more.gd")
const AttackPose := preload("res://view/attack_pose.gd")
const SwordElbow := preload("res://view/model/sword_elbow.gd")
const StrikeRoll := preload("res://view/model/strike_roll.gd")
## A row of a strike's table: the tick from the first live one, the hand's turn as
## x, y, z, w in the chest's space, and the elbow's swing.
const WIDE: int = 6

## Per strike, from the two files of numbers: what it was worked out from, its
## rows, and the [start, live, total] it was made at.
static var TURNS: Dictionary = Turns.TURNS.merged(TurnsMore.TURNS)


## Takes the turns from the two files in a folder, as they are on disk now: the
## frozen copy for the tests, or what the generator has just written.
static func read(folder: String) -> void:
	var found: Dictionary = {}
	for name: String in ["/turns.gd", "/turns_more.gd"]:
		var script := ResourceLoader.load(folder + name, "", ResourceLoader.CACHE_MODE_IGNORE) as GDScript
		found.merge(script.get_script_constant_map().TURNS)
	TURNS = found
	# The staff fighter's arms have a plan of the same kind.
	var arms := ResourceLoader.load(folder + "/arm_turns.gd", "",
			ResourceLoader.CACHE_MODE_IGNORE) as GDScript
	load("res://view/monkey/arm_plan.gd").TURNS = arms.get_script_constant_map().TURNS


## Whether a cut has an entry that was worked out from other poses than it has
## now: a changed reach, not a changed time.
static func is_stale(name: String, move: Dictionary, height: float) -> bool:
	if not TURNS.has(name):
		return false
	var made: Array = made_at(TURNS[name], move)
	return key(move.merged({"start": made[0], "live": made[1], "total": made[2]}, true), height) \
			!= TURNS[name][0]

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
# The attack at() found the plan for.
var _attack: String = ""
# Per attack, move and height: whether its entry was worked out from the move as it is now.
var _known: Dictionary = {}


## What a move's turns depend on besides the model: its timing, its poses and
## what its body does.
static func key(move: Dictionary, height: float) -> String:
	# The elbow's own angles too: a swing is measured from the usual one.
	var said: Array = [int(move.start), int(move.live), int(move.total), str(SwordElbow.LOW_ANGLES),
			str(SwordElbow.HIGH_ANGLES), SwordElbow.UP]
	for tick: int in int(move.total):
		var pose: Dictionary = AttackPose.at(move, float(tick), height)
		for part: Vector3 in [pose.hand, (pose.blade as Vector3).normalized()]:
			said.append_array([roundi(part.x * 100.0), roundi(part.y * 100.0), roundi(part.z * 100.0)])
		said.append_array([roundi(float(pose.lean) * 100.0), roundi(float(pose.yaw) * 100.0),
				roundi(float(pose.hip) * 100.0)])
	return (str(said) + StrikeRoll.said(String(move.get("name", "")))).md5_text()


## The attack time now() was last told.
func time() -> float:
	return _time


## Tells the next now() the attack's time, the move or {} for none, and the height
## its poses are drawn at.
func at(attack_time: float, move: Dictionary, height: float) -> void:
	_time = attack_time
	_holds = false
	if not TURNS.has(attack) or move.is_empty() \
			or arms.distance_to(Vector2(Turns.ARMS[0], Turns.ARMS[1])) > 0.005:
		return
	var made: Array = made_at(TURNS[attack], move)
	_start = int(made[0])
	_total = float(made[2])
	# A changed time only stretches the plan; a changed pose puts it aside.
	_time = retimed(attack_time, move, made)
	var named: Array = [attack, height, move.hash(), TURNS[attack][0]]
	if not _known.has(named):
		_known[named] = not is_stale(attack, move, height)
	_holds = _known[named]
	_attack = attack


## The timing an entry was made at. One that does not say was made at the move's.
static func made_at(entry: Array, move: Dictionary) -> Array:
	return entry[2] if entry.size() > 2 else [int(move.start), int(move.live), int(move.total)]


## The attack's time as the timing the plan was made at has it: wind-up, live ticks
## and rest each stretched on their own, the first live tick, the last and the end
## onto theirs exactly. An unchanged timing gives the time back untouched.
static func retimed(time: float, move: Dictionary, made: Array) -> float:
	var now: Array = [int(move.start), int(move.live), int(move.total)]
	if now[0] == int(made[0]) and now[1] == int(made[1]) and now[2] == int(made[2]):
		return time
	var from: PackedFloat64Array = _marks(now)
	var to: PackedFloat64Array = _marks(made)
	if time <= from[0]:
		return time
	# With no rest the end is also the last live mark, and the end wins.
	if time >= from[-1]:
		return to[-1] + time - from[-1]
	for i: int in range(1, from.size()):
		if time < from[i]:
			return to[i - 1] + (time - from[i - 1]) / (from[i] - from[i - 1]) * (to[i] - to[i - 1])
		if time == from[i]:
			return to[i]
	return time


# The move's beginning, both ends of its first live tick as it is drawn, the end
# of its last and its own end.
static func _marks(timing: Array) -> PackedFloat64Array:
	var start: float = timing[0]
	return PackedFloat64Array([0.0, start - 1.0, start, start + float(timing[1]) - 1.0, timing[2]])


## The hand, in the chest's space, and the swing to turn about, or [] where there
## is no plan.
func now() -> Array:
	if finding:
		return near
	if not _holds:
		return []
	var since: float = _time - _start
	var rows: Array = TURNS[_attack][1]
	var before: Array = _row(Turns.REST, -1, -float(_start))
	for i: int in rows.size() / WIDE + 1:
		var row: Array = _row(rows, i * WIDE, 0.0) if i * WIDE < rows.size() \
				else _row(Turns.REST, -1, _total - _start)
		if since < float(row[0]):
			var share: float = clampf((since - float(before[0]))
					/ maxf(float(row[0]) - float(before[0]), 0.001), 0.0, 1.0)
			return [(before[1] as Quaternion).slerp(row[1], share),
					lerpf(float(before[2]), float(row[2]), share)]
		before = row
	return [before[1], before[2]]


# [tick, hand, swing] from the numbers at this place, or from the guard's five
# (x, y, z, w, swing) at the tick given.
static func _row(numbers: Array, from: int, tick: float) -> Array:
	var at: int = 0 if from < 0 else from + 1
	return [tick if from < 0 else float(numbers[from]),
			Quaternion(numbers[at], numbers[at + 1], numbers[at + 2], numbers[at + 3]).normalized(),
			float(numbers[at + 4])]
