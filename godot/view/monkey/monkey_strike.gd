# The staff fighter's attacks: a slow gathering that is held, then very fast.
# Each move is drawn back its own way; where it lands is worked out from the
# opponent, by sliding the hand along the staff and then stepping in, as the
# staff never grows. Poses are as monkey_pose.gd has them, with the right palm
# as hand in place of the staff's middle.
extends RefCounted

const Units := preload("res://view/units.gd")
const AttackPose := preload("res://view/attack_pose.gd")
const MonkeyPose := preload("res://view/monkey/monkey_pose.gd")
const Moves := preload("res://view/monkey/monkey_moves.gd")
const MonkeyStaff := preload("res://view/monkey/monkey_staff.gd")
const Stunts := preload("res://view/monkey/monkey_stunts.gd")
const Travel := preload("res://view/monkey/monkey_travel.gd")
const Close := preload("res://view/monkey/monkey_close.gd")

## The ticks the last, fast part of a blow takes. A claw has less far to go.
const SNAP: float = 6.0
const CLAW_SNAP: float = 4.0
## Ticks after the live ones to carry it through.
const THROUGH: float = 4.0
## The furthest the hips step into a blow, in meters.
const STEP: float = 0.9
## Along the staff from the hand, the nearest and furthest a blow is met.
const NEAR: float = 0.95
## Blows that would otherwise lay the staff along his cheek.
const UNDER_ARM: Array[String] = ["Toe Crusher", "Pole Drop", "Double Drop", "Felled Tree"]
const FAR: float = 1.55
## How far the free hand reaches from the left shoulder, its claws included.
const CLAW: float = 0.74


## A low blow meets the shin: no higher than this.
const SHIN: float = 0.2
## What strikes: "staff", "claw", "foot", "feet" or "body".
static func by(move: Dictionary) -> String:
	if move.has("close"):
		return {"elbow": "claw", "knee": "foot"}.get(move.close, "staff")
	# From the top only a Vertical brings the staff down. Swung round the top of
	# it or diving off it, it is the legs that hit.
	if move.direction == "perch":
		return "staff" if move.kind == "vertical" else "feet"
	return Moves.of(move).get("by", "staff")


## time is the attack tick minus one, plus the fraction toward the next tick.
static func at(move: Dictionary, time: float, height: float, base: Dictionary,
		chest: Vector3) -> Dictionary:
	if move.has("close"):
		return _out(Close.at(move, time, _ready_pose(),
				AttackPose.contact(move, height, chest) / (height / MonkeyPose.TALL)), height)
	var row: Dictionary = Moves.of(move)
	if row.get("by", "staff") == "foot" and not row.has("stunt"):
		return _kick(move, time, height, base, chest)
	var target: Vector3 = AttackPose.contact(move, height, chest) / (height / MonkeyPose.TALL)
	if move.height == "low":
		target.y = minf(target.y, SHIN)
	elif move.height == "high":
		target.y += 0.05
	if row.has("stunt"):
		var pose: Dictionary
		match row.stunt:
			"roll":
				pose = Travel.shoulder(time, move, _ready_pose(), target)
			"vault":
				pose = Travel.vault(time, move, _ready_pose(), target)
			_:
				pose = Stunts.at(row.stunt, move, time, _ready_pose(), target)
		return _out(pose, height)
	var swung: Dictionary = _swing_at(move, row, time, target)
	if row.has("wheel"):
		swung = Travel.wheel(time, swung)
	if row.has("tumble"):
		swung = Travel.tumble(time, _ready_pose(), swung, true)
	# Where the staff would be out of a hand's reach, both hands come in to him:
	# [from, to, by how much], in ticks from the blow, eased over three each side.
	for pull: Array in row.get("pull", []):
		var since: float = time + 1.0 - float(move.start)
		var much: float = clampf(minf(since - pull[0] + 3.0, pull[1] + 3.0 - since) / 3.0, 0.0, 1.0)
		swung.hand = (swung.hand as Vector3) + (pull[2] as Vector3) * much
	return _out(swung, height)


static func _swing_at(move: Dictionary, row: Dictionary, time: float,
		target: Vector3) -> Dictionary:
	var start: float = float(move.start) - 1.0
	var end: float = start + float(move.live)
	var ready: Dictionary = _ready_pose()
	var wound: Dictionary = ready.merged(row.wound, true)
	var snap: float = CLAW_SNAP if row.get("by", "staff") == "claw" else SNAP
	var swing: float = maxf(start - snap, 0.0)
	if time < swing:
		# There by two thirds of the way, then held and coiling a little more.
		var part: float = smoothstep(0.0, 1.0, time / maxf(swing * 0.8, 1.0))
		var pose: Dictionary = _blend(ready, wound, part, "straight")
		# A way up that goes round his head: through this halfway.
		if row.has("via"):
			var via: Dictionary = ready.merged(row.via, true)
			pose = _blend(ready, via, part * 2.0, "straight") if part < 0.5 \
					else _blend(via, wound, part * 2.0 - 1.0, "straight")
		var coil: float = clampf((time - swing * 0.8) / maxf(swing * 0.2, 1.0), 0.0, 1.0)
		pose.hip = float(pose.hip) - 0.03 * coil
		return pose
	var landed: Dictionary = _landed(move, row, target, 0.0)
	# The swing begins from as deep as the coil went.
	if swing > 0.0:
		wound.hip = float(wound.hip) - 0.03
	if time < start:
		var part: float = clampf((time - swing) / maxf(start - swing, 1.0), 0.0, 1.0)
		return _blend(wound, landed, pow(part, 1.35), row.swing)
	if time <= end - 1.0:
		return _landed(move, row, target,
				(time - start) / maxf(end - 1.0 - start, 1.0))
	var last: Dictionary = _landed(move, row, target, 1.0)
	var done: Dictionary = last.merged(row.get("done", {}), true)
	# The hand goes with the hips where the blow stepped far in, not back to
	# where the body no longer is.
	if row.has("carried"):
		done.hand = (done.hand as Vector3) + Vector3(float(last.get("drive", 0.0)), 0.0, 0.0)
	var after: float = maxf(float(move.total) - end, 1.0)
	var carried: float = clampf(after * 0.6, 1.0, THROUGH)
	var through: float = clampf((time - end + 1.0) / carried, 0.0, 1.0)
	if through < 1.0:
		return _blend(last, done, through, row.swing)
	var from: float = end - 1.0 + carried + after * 0.3
	var back: float = smoothstep(0.0, 1.0, (time - from) / maxf(end - 1.0 + after - from, 1.0))
	return _blend(done, ready, back, "straight")


# The guard, with the hand in place of the staff's middle.
static func _ready_pose() -> Dictionary:
	var pose: Dictionary = MonkeyPose.guard(0.0)
	pose.hand = (pose.mid as Vector3) + (pose.dir as Vector3) * float(pose.grip)
	pose.erase("mid")
	return pose


static func _out(pose: Dictionary, height: float) -> Dictionary:
	var named: Dictionary = pose.duplicate()
	named.mid = (pose.hand as Vector3) - (pose.dir as Vector3).normalized() * float(pose.grip)
	named.erase("hand")
	# shown() scales the middle from the fighter these figures are for.
	var out: Dictionary = MonkeyPose.shown(named, height)
	out.hand = (pose.hand as Vector3) * (height / MonkeyPose.TALL)
	return out


# The blow on the opponent. creep runs from 0 to 1 over the later live ticks.
static func _landed(move: Dictionary, row: Dictionary, target: Vector3,
		creep: float) -> Dictionary:
	var pose: Dictionary = _ready_pose()
	pose.merge(row.get("hit", {}), true)
	var low: float = 0.34 if move.height == "low" else (0.54 if move.height == "mid" else 0.66)
	pose.hip = low - float(row.get("sink", 0.0))
	var over: float = row.get("over", 0.12 if move.height == "low" else 0.0)
	var mark: Vector3 = target + Vector3(0.0, float(row.get("aim", 0.0)), 0.0)
	if row.get("by", "staff") == "claw":
		return _clawed(pose, mark, creep)
	var round_to: float = atan2(target.z, maxf(target.x, 0.05))
	var hand: Vector3 = row.get("from", Vector3(0.42, 0.0, 0.08))
	hand.y = clampf(mark.y + over, float(pose.hip) - 0.04 if move.height == "low" else float(pose.hip) + 0.1,
			1.4)
	# A long staff swung: the rear hand stays by his rear ribs, the elbow bent.
	var swung: bool = row.has("swung")
	if swung:
		hand.y = minf(hand.y, float(pose.hip) + float(row.swung))
	if move.kind == "horizontal":
		var cover: float = Units.radians(float(move.cover))
		round_to = clampf(round_to, -cover, cover) - 0.08 * creep
		hand = Vector3(cos(round_to) * hand.x, hand.y,
				sin(round_to) * hand.x + (hand.z if swung else 0.08))
		pose.yaw = float(pose.yaw) + 0.2 * creep
		pose.twist = float(pose.twist) + 0.2 * creep
	# A long sweep is struck with the rear elbow low, never up beside his face.
	if int(move.get("grown", 0)) != 0 and move.kind == "horizontal":
		hand.y = minf(hand.y, float(pose.hip) + 0.22)
	# The low stab and the drops are struck with the staff beside the ribs.
	if move.name in UNDER_ARM and not swung:
		hand = Vector3(hand.x, minf(hand.y, float(pose.hip) + 0.1), hand.z + 0.08)
	var span: float = hand.distance_to(mark)
	# A grown staff meets the blow that much further out.
	var grown: float = MonkeyStaff.FRONT if int(move.get("grown", 0)) != 0 else 0.0
	var along: float = clampf(span, NEAR, FAR + grown)
	# What the front end does not run out to, a longer step covers.
	var further: float = float(row.get("lunge", 0.0)) + (MonkeyStaff.REAR if grown > 0.0 else 0.0)
	var step: float = clampf(span - along, 0.0, STEP + further)
	# A moved grip keeps the front end of the staff where it met the blow before:
	# the end is found as from the old place of the hand, and the staff aimed there.
	var meets := Vector3.INF
	if swung and grown == 0.0:
		var old: Dictionary = row.duplicate()
		old.erase("swung")
		old.from = row.get("was", Vector3(0.42, 0.0, 0.08))
		var there: Dictionary = _landed(move, old, target, creep)
		meets = (there.hand as Vector3) + (there.dir as Vector3) * (MonkeyPose.HALF - float(there.grip))
		span = hand.distance_to(meets) - 0.05 + grown
		along = clampf(span, NEAR, FAR + grown)
		step = clampf(span - along, 0.0, STEP + further)
		mark = meets
	var flat := Vector3(mark.x - hand.x, 0.0, mark.z - hand.z)
	flat = flat.normalized() if flat.length() > 0.001 else Vector3.RIGHT
	hand += flat * step
	var dir: Vector3 = (mark - hand).normalized() if mark.distance_to(hand) > 0.05 else flat
	if meets != Vector3.INF:
		along = clampf(hand.distance_to(meets) - 0.05 + grown, NEAR, FAR + grown)
	elif move.kind == "horizontal":
		var level: float = sqrt(maxf(1.0 - dir.y * dir.y, 0.0))
		dir = Vector3(cos(round_to) * level, dir.y, sin(round_to) * level)
	pose.hand = hand
	pose.dir = dir
	# The stand-in moves the grips back as the staff runs out.
	pose.grip = MonkeyPose.HALF - (along - grown) - 0.05
	pose.grip2 = float(pose.grip) + float(row.get("apart", 0.3))
	if row.has("aloft"):
		# In the air there is no step to take: the body only reaches.
		pose.drive = step * 0.85
		pose.hip = 0.62
	else:
		_stepped(pose, step)
	return pose


# Weight into the step: the hips follow it and the rear foot drags.
static func _stepped(pose: Dictionary, step: float) -> void:
	pose.drive = step * 0.85
	pose.hip = float(pose.hip) - step * 0.08
	pose.feet = [Vector3(0.34 + step, 0.031, -0.24),
			Vector3(maxf(-0.34, step * 0.85 - 0.62), 0.031, 0.24)]


static func _clawed(pose: Dictionary, target: Vector3, creep: float) -> Dictionary:
	var lean: float = pose.lean
	var shoulder := Vector3(0.1 + 0.42 * sin(lean), float(pose.hip) + 0.43 * cos(lean), -0.14)
	var step: float = clampf(shoulder.distance_to(target) - CLAW, 0.0, 0.6)
	pose.hand = (pose.hand as Vector3) + Vector3(step, float(pose.hip) - 0.6, 0.0)
	_stepped(pose, step)
	# From the shoulder as the step leaves it, so the arm can reach.
	shoulder.x += float(pose.drive)
	shoulder.y += float(pose.hip) + 0.43 * cos(lean) - shoulder.y
	pose.claw = shoulder + (target - shoulder).limit_length(CLAW - 0.08) \
			+ Vector3(0.0, -0.05, 0.04) * creep
	pose.free = 1.0
	return pose


static func _blend(from: Dictionary, to: Dictionary, part: float, how: String) -> Dictionary:
	var result: Dictionary = to.duplicate()
	for key: String in ["grip", "grip2", "free", "hip", "drive", "sway", "lean", "yaw", "twist",
			"look", "recline", "tilt", "glance", "elbow_low",
			"elbow_turn"]:
		result[key] = lerpf(from.get(key, 0.0), to.get(key, 0.0), part)
	for key: String in ["claw", "tail"]:
		result[key] = (from[key] as Vector3).lerp(to[key], part)
	result.feet = [(from.feet[0] as Vector3).lerp(to.feet[0], part),
			(from.feet[1] as Vector3).lerp(to.feet[1], part)]
	var one: Vector3 = (from.dir as Vector3).normalized()
	var two: Vector3 = (to.dir as Vector3).normalized()
	match how:
		"round":
			# Round the side, level, the staff turning between the two hands.
			var round_to: float = lerpf(atan2(one.z, one.x), atan2(two.z, two.x), part)
			var up: float = lerpf(asin(clampf(one.y, -1.0, 1.0)), asin(clampf(two.y, -1.0, 1.0)), part)
			result.dir = Vector3(cos(up) * cos(round_to), sin(up), cos(up) * sin(round_to))
		"over":
			# Over the top, in the plane of the blow.
			var angle: float = lerpf(atan2(one.y, one.x), atan2(two.y, two.x), part)
			var planar: float = lerpf(Vector2(one.x, one.y).length(), Vector2(two.x, two.y).length(), part)
			result.dir = Vector3(cos(angle) * planar, sin(angle) * planar,
					lerpf(one.z, two.z, part)).normalized()
		_:
			result.dir = one.slerp(two, part) if one.dot(two) > -0.999 else two
	if how == "straight":
		result.hand = (from.hand as Vector3).lerp(to.hand, part)
	else:
		var first: Vector3 = (from.hand as Vector3) - one * float(from.grip)
		var second: Vector3 = (to.hand as Vector3) - two * float(to.grip)
		result.hand = first.lerp(second, part) + (result.dir as Vector3) * float(result.grip)
	return result


# A kick with the feet, as the other stand-in's, the staff held out of its way.
static func _kick(move: Dictionary, time: float, height: float, base: Dictionary,
		chest: Vector3) -> Dictionary:
	var pose: Dictionary = AttackPose.at(move, time, height, base, chest)
	pose.merge({"hand": Vector3(-0.1, height * 0.55, 0.4), "blade": Vector3(0.35, 0.9, 0.2),
			"grip": -0.1, "grip2": 0.3, "balance": 1.0,
			"off_hand": Vector3(0.1, height * 0.68, -0.55), "tail": Vector3(0.1, 0.0, 1.4)}, true)
	# The kick goes to the side of its lane that the other stands on.
	if pose.has("feet") and chest != Vector3.INF:
		var lane: float = float(move.cover) / Units.METER
		var start: float = float(move.start) - 1.0
		var toward: float = clampf(1.0 - maxf(start - time, time - start - float(move.live) + 1.0)
				/ CLAW_SNAP, 0.0, 1.0)
		pose.feet = [pose.feet[0], (pose.feet[1] as Vector3)
				+ Vector3(0.0, 0.0, clampf(chest.z, -lane, lane) * toward)]
	return pose
