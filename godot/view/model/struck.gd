# Where a light blow landed, shown by the part that goes first: the head snapped
# round by a blow to the face or lifted by one to the chin, the trunk folded
# over one to the body, a knee given way to one at the leg. A guarded blow to
# the head is a small nod. Heavy blows have reel.gd, and the stagger this is
# laid over is recoil.gd's.
extends RefCounted

const Attacks := preload("res://sim/attacks.gd")
const ContactPoint := preload("res://view/contact_point.gd")
const EchoCast := preload("res://sim/echo_cast.gd")
const Recoil := preload("res://view/recoil.gd")
const StoneEcho := preload("res://sim/stone_echo.gd")
const Units := preload("res://view/units.gd")

enum { NONE, FACE, CHIN, BODY, LEG, GUARDED }

## Blows that come up under the chin, which their height alone does not say.
const RISING: Array[String] = ["Flying Knee", "Stub"]
## Ticks out; and for the head and then the shoulders, the tick the way back
## begins and the tick it ends.
const OUT: float = 3.0
const HEAD_BACK := Vector2(5.0, 12.5)
const SHOULDERS_BACK := Vector2(9.0, 17.0)
## The share already turned when the blow lands, which the freeze holds.
const AT_ONCE: float = 1.0 / 3.0
## Ticks the shoulders follow the head by, and the head the trunk.
const LATE: float = 2.0
## Radians for a blow of full size: the head round, over to the shoulder, and
## back; the trunk folded; the nod behind a guard.
const ROUND: float = 0.92
const TIP: float = 0.21
const UNDER: float = 0.61
const OPEN: float = 0.17
const FOLD: float = 0.44
const NOD: float = 0.14
## Where the free hand goes to after a blow to the belly, from the hips.
const BELLY := Vector3(0.2, 0.12, 0.08)
const ELBOW: float = 0.14
## Damage of a blow of full size, and the least share a smaller one has.
const FULL: float = 60.0
const LEAST: float = 0.6

## For a test to see what is drawn without any of this.
static var still: bool = false

var kind: int = NONE
## +1 where the blow travels toward his right.
var way: float = 1.0
var size: float = 1.0
var _time: float = 0.0
var _length: float = 1.0
# The tick the blow landed by the attacker's count, to know a second one.
var _blow: Array = []
# Whether the striker's stone copy had landed its strike at the last look.
var _copied: bool = false
# What was still turned when this blow landed, and the last drawn.
var _from: Dictionary = {}
var _drawn: Dictionary = {}
# Where the striking part was, and before that, and whose attack it was.
var _tips: Array[Vector3] = []
var _tip_of: Array = []


func reset() -> void:
	kind = NONE
	_blow = []
	_copied = false
	_from = {}
	_drawn = {}
	_tips = []
	_tip_of = []


## fighter is the one struck, as drawn, and time its action tick. other is who
## strikes, and body its stand-in.
func see(fighter: Dictionary, time: float, other: Dictionary, body: Node3D,
		rules: Dictionary) -> void:
	_follow(other, body, rules)
	# A blow that comes with the copy's mark is the copy's strike, whatever its
	# owner is doing by then.
	var marked: bool = int(other.get("echo_hit", 0)) != 0
	var copy: bool = marked and not _copied
	_copied = marked
	var action: String = fighter.action
	var taken: bool = action == "stagger" and fighter.get("reeled_by", "") == "" \
			and int(fighter.get("parried", 0)) == 0
	if still or not taken and action != "blockstun":
		kind = NONE
		_blow = []
		_drawn = {}
		_from = {}
		return
	_time = time
	_length = maxf(float(fighter.stun), 1.0)
	# A new blow starts the count of the stagger again.
	var begun: bool = _blow.is_empty() or _blow[0] != action or time < float(_blow[1]) - 0.5
	_blow = [action, time]
	if not begun or not copy and other.get("attack", "") == "":
		if begun:
			kind = NONE
		return
	var move: Dictionary = StoneEcho.move_of(other, rules) if copy \
			else Attacks.move_of(other, rules)
	var damage: float = float(move.damage)
	if copy:
		damage *= float(EchoCast.of(other, rules).damage_percent) / 100.0
		# The tips followed are its owner's, not the copy's.
		_tips = []
	_from = _drawn
	kind = _kind(move, action == "blockstun")
	way = _way(fighter, move)
	size = clampf(damage / FULL * 0.8 + 0.2, LEAST, 1.0)
	if action == "stagger" and int(fighter.stun) > int(move.hit_stun):
		size = 1.0


static func _kind(move: Dictionary, guarded: bool) -> int:
	if guarded:
		return GUARDED if move.height == "high" else NONE
	if RISING.has(String(move.name)):
		return CHIN
	if move.height == "high":
		return FACE
	return LEG if move.height == "low" else BODY


# For the first seat the striker's stand-in is a tick old here; three tips deep
# in a wind-up, that does not change the way.
func _follow(other: Dictionary, body: Node3D, rules: Dictionary) -> void:
	if other.get("attack", "") == "" or body == null:
		return
	var of: Array = [other.attack, int(other.attack_tick)]
	if of == _tip_of:
		return
	if _tip_of.is_empty() or _tip_of[0] != of[0] or int(of[1]) < int(_tip_of[1]):
		_tips = []
	_tip_of = of
	var part: Array = ContactPoint.weapon(body, Attacks.move_of(other, rules))[0]
	_tips.append(part[1])
	if _tips.size() > 3:
		_tips.pop_front()


# The way the blade or foot was going as it came, seen by the one struck.
func _way(fighter: Dictionary, move: Dictionary) -> float:
	if _tips.size() > 1:
		var travel: Vector3 = _tips[-1] - _tips[0]
		var aside: float = (Basis(Vector3.UP, -Units.radians(fighter.facing)).inverse() * travel).z
		if absf(aside) > 0.02:
			return signf(aside)
	# Straight in: away from the side most swings start on.
	return -1.0 if String(move.name).begins_with("Second") else 1.0


# 1 until the way back begins, then down to 0, in time to act however short
# the stagger.
func _held(time: float, back: Vector2) -> float:
	var end: float = minf(back.y, _length - 1.0)
	return 1.0 - smoothstep(minf(back.x, end - 3.0), end, time)


# The head's: a third at once, which the freeze holds, full OUT ticks later.
func _amount(time: float) -> float:
	return lerpf(AT_ONCE, 1.0, smoothstep(0.0, OUT, time)) * _held(time, HEAD_BACK)


# The shoulders', which leave after the head and are the last home.
func _later(time: float) -> float:
	return smoothstep(LATE, LATE + OUT, time) * _held(time, SHOULDERS_BACK)


# How far recoil.gd has him leaning back, of its most.
func _caught() -> float:
	return smoothstep(0.0, Recoil.BACK, _time) \
			* (1.0 - smoothstep(Recoil.BACK, Recoil.CAUGHT, _time))


## The turns of this tick, in radians: the head's yaw, roll and pitch, the
## trunk's yaw, pitch and roll, and how far the hips go back and down.
func turns() -> Dictionary:
	var out: Dictionary = {"yaw": 0.0, "roll": 0.0, "pitch": 0.0, "turn": 0.0, "lean": 0.0,
			"dip": 0.0, "back": 0.0, "down": 0.0, "belly": 0.0}
	var now: float = _amount(_time)
	var later: float = _later(_time)
	var by: float = size
	match kind:
		FACE:
			out.turn = -way * ROUND * by * later / 3.0
			# What is seen of the head is the shoulders' turn and its own: it
			# goes home first, and they are the last.
			out.yaw = -way * ROUND * by * now - float(out.turn)
			out.roll = way * TIP * by * now
		CHIN:
			out.lean = OPEN * by * later
			out.pitch = UNDER * by * now - float(out.lean)
			out.back = 0.04 * by * later
		BODY:
			# The lean back every light stagger has is taken out as he folds.
			out.lean = -FOLD * by * now - 0.5 * _caught()
			out.belly = by * now
			out.pitch = -0.17 * by * later
			out.back = 0.1 * by * now
			out.down = 0.05 * by * now
		LEG:
			# The lean back of a light stagger would take the head with it.
			out.lean = -0.5 * _caught()
			out.down = 0.13 * by * now
			out.dip = way * 0.2 * by * now
			# The head stays level.
			out.roll = -way * 0.2 * by * now
		GUARDED:
			out.pitch = NOD * now
	return out


## Whether into() has anything to turn.
func on() -> bool:
	return kind != NONE or not _from.is_empty()


## Turns a stand-in's joints.
func into(joints: Dictionary) -> void:
	var turned: Dictionary = turns() if kind != NONE else {}
	# A blow on top of another starts from where the body is.
	if not _from.is_empty():
		var left: float = 1.0 - smoothstep(0.0, OUT, _time)
		if turned.is_empty():
			turned = _from.duplicate()
			for key: String in turned:
				turned[key] = 0.0
		for key: String in turned:
			turned[key] = lerpf(turned[key], _from[key], left)
	if turned.is_empty():
		return
	_drawn = turned
	var down := Vector3(-turned.back, -turned.down, 0.0)
	var trunk := Basis(Vector3.UP, turned.turn) * Basis(Vector3.BACK, turned.lean) \
			* Basis(Vector3.RIGHT, turned.dip)
	var head := Basis(Vector3.UP, turned.yaw) * Basis(Vector3.BACK, turned.pitch) \
			* Basis(Vector3.RIGHT, turned.roll)
	var pivot: Vector3 = (joints.hips as Transform3D).origin
	for key: String in ["hips", "trunk", "head", "sword", "staff"]:
		if not joints.has(key):
			continue
		var at: Transform3D = joints[key]
		if key != "hips":
			at = Transform3D(trunk, pivot - trunk * pivot) * at
		if key == "head":
			at.basis = head * at.basis
		at.origin += down
		joints[key] = at
	joints.off_hand = trunk * ((joints.off_hand as Vector3) - pivot) + pivot + down
	# A hand with nothing to do goes toward the place in the belly that was hit.
	var belly: float = clampf(turned.belly, 0.0, 1.0)
	joints.off_hand = (joints.off_hand as Vector3).lerp(pivot + down + BELLY, belly)
	for key: String in ["shoulders", "elbows"]:
		if joints.has(key):
			var points: Array = (joints[key] as Array).duplicate()
			for i: int in points.size():
				points[i] = trunk * ((points[i] as Vector3) - pivot) + pivot + down
			if key == "elbows" and belly > 0.0:
				# The free arm's elbow sinks with it.
				var free: Vector3 = joints.off_hand
				var i: int = 0 if (points[0] as Vector3).distance_to(free) \
						< (points[1] as Vector3).distance_to(free) else 1
				points[i] = (points[i] as Vector3) + Vector3.DOWN * ELBOW * belly
			joints[key] = points
	var legs: Array = (joints.legs as Array).duplicate()
	for i: int in 2:
		legs[i] = (legs[i] as Vector3) + down
	joints.legs = legs
