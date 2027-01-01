# Perch and False Step as drawn. The body is posed as if on the floor and then
# lifted, the planted staff staying where it stands. Poses are as
# monkey_strike.gd has them.
extends RefCounted

const ReachIn := preload("res://view/reach_in.gd")
const Strike := preload("res://view/monkey/monkey_strike.gd")
const Travel := preload("res://view/monkey/monkey_travel.gd")
const AttackPose := preload("res://view/attack_pose.gd")
const Moves := preload("res://view/monkey/monkey_moves.gd")
const MonkeyPose := preload("res://view/monkey/monkey_pose.gd")

## How high the feet rest: the top of the upright staff, in meters.
const TOP: float = 1.8
## Along the staff from its middle to the palm that holds its top.
const PALM: float = 0.87
## Ticks to pull the staff up out of the floor and overhead.
const PULL: float = 10.0
## Meters the hands of Felled Tree go ahead of the pose as he falls.
const LED_OUT: float = 0.12
## Meters further still, over the two ticks the staff comes over.
const OVER_OUT: float = 0.2
## Ticks before a fall ends that the body is on the floor, as the effects have it.
const FALL_EARLY: float = 5.0
## Actions posed here, on the guard's arms.
const STANCES: Array[String] = ["perch", "hop_off", "false_step", "stone_echo"]


## Squatting on the staff's end, pleased with himself. time runs on in ticks.
static func seat(time: float) -> Dictionary:
	var pose: Dictionary = Strike._ready_pose()
	var bob: float = sin(time * 0.17)
	# Now he shades his eyes and peers, now he scratches the top of his head.
	var scratch: float = smoothstep(0.55, 0.85, sin(time * 0.052))
	pose.merge({"hip": 0.34 + 0.025 * bob, "lean": 0.5, "yaw": -0.35 + 0.2 * sin(time * 0.061),
			"twist": 0.0, "tilt": 0.14 * sin(time * 0.085), "glance": 0.5 * sin(time * 0.043),
			"sway": 0.03 * sin(time * 0.085), "drive": 0.0, "look": 1.0,
			"hand": Vector3(0.04, 0.05, 0.05), "dir": Vector3.UP, "grip": PALM, "grip2": 0.3,
			"free": 1.0, "claw": Vector3(0.33, 1.02 + 0.025 * bob, -0.12).lerp(
					Vector3(0.1, 1.13 + 0.04 * sin(time * 0.9), -0.1), scratch),
			# It hangs off the back of the seat and sways, the end curled up.
			"tail": Vector3(-1.25, 0.7 * sin(time * 0.06), 1.0 + 0.4 * sin(time * 0.09)),
			"feet": [Vector3(0.09, 0.031, -0.14), Vector3(-0.07, 0.031, 0.14)]}, true)
	return pose


# The pose raised off the floor by so much, the staff left planted. planted runs
# from 0, the staff in his hands, to 1, standing upright on the floor.
static func _raised(pose: Dictionary, height: float, planted: float) -> Dictionary:
	var out: Dictionary = Strike._out(pose, height)
	_lift(out, float(pose.get("up", 0.0)) * height / 1.55)
	# What the camera makes room for above him.
	out.lofted = out.lift
	if planted > 0.0:
		out.planted_staff = planted
	return out


# The body is lifted by lift alone, but feet are placed from the floor, so they
# have to be raised with it.
static func _lift(out: Dictionary, high: float) -> void:
	out.lift = high
	if out.has("feet"):
		out.feet = [(out.feet[0] as Vector3) + Vector3.UP * high,
				(out.feet[1] as Vector3) + Vector3.UP * high]


## Any action but an attack. sat is how long he has sat on the staff, and knocked
## that a blow has just put him off it.
static func shaped(action: String, time: float, rules: Dictionary, stance: Dictionary,
		height: float, sat: float, knocked_off: bool) -> Dictionary:
	if action in STANCES:
		var shape: Dictionary = MonkeyPose.of("idle", time, rules, height)
		shape.erase("feet")
		shape.merge(of(action, time, rules, stance, height, sat), true)
		return shape
	var posed: Dictionary = MonkeyPose.of(action, time, rules, height)
	if knocked_off:
		# He is down when the floor is heard, before the fall ends.
		knocked(posed, time, float(rules.combat.fall_ticks) - FALL_EARLY, height)
	return posed


## The actions of STANCES. time is the action tick.
static func of(action: String, time: float, rules: Dictionary, stance: Dictionary,
		height: float, clock: float) -> Dictionary:
	var ready: Dictionary = Strike._ready_pose()
	if action == "false_step":
		# Low and looking the wrong way, once over, and up.
		var low: Dictionary = ready.merged({"hip": 0.34, "lean": 0.9, "glance": -1.0,
				"tail": Vector3(0.8, 0.0, 1.6)}, true)
		var rolled: Dictionary = Travel.tumble(clampf(time - 3.0, 0.0, 20.0), low, low)
		return _raised(rolled, height, 0.0)
	if action == "stone_echo":
		return _casting(time)
	var up: float
	var planted: float
	if action == "hop_off":
		var down: float = clampf((time - 1.0) / maxf(float(stance.hop_ticks) - 2.0, 1.0), 0.0, 1.0)
		up = TOP * (1.0 - down * down)
		planted = 1.0 - smoothstep(0.0, 0.6, down)
	else:
		var climb: float = clampf((time - 2.0) / maxf(float(stance.enter_ticks) - 3.0, 1.0), 0.0, 1.0)
		up = TOP * smoothstep(0.0, 1.0, climb) + 0.3 * sin(PI * climb)
		planted = smoothstep(1.0, 4.0, time)
	var settled: float = clampf(up / TOP, 0.0, 1.0)
	var pose: Dictionary = Strike._blend(ready, seat(clock), settled, "straight")
	pose.up = up
	return _raised(pose, height, planted)


## A move made from on top. time is the attack tick minus one, clock how long he
## has sat.
static func attack(move: Dictionary, time: float, height: float, chest: Vector3,
		clock: float) -> Dictionary:
	var start: float = float(move.start) - 1.0
	var last: float = start + float(move.live) - 1.0
	var total: float = maxf(float(move.total), last + 1.0)
	var after: float = clampf((time - last) / maxf(total - last, 1.0), 0.0, 1.0)
	if int(move.keeps_perch) != 0:
		return _circling(move, time, start, last, after, height, chest, clock)
	if move.kind == "kick":
		return _dive(move, time, start, after, height, chest, clock)
	return _felled(move, time, start, height, chest, clock)


# Down on his haunches beside the upright staff, the free hand pressed to the
# floor where the copy is to stand. As it appears he springs back out of it, low,
# the staff drawn in upright and the tail up behind him, and settles.
static func _casting(time: float) -> Dictionary:
	var ready: Dictionary = Strike._ready_pose()
	var down: Dictionary = ready.merged({"hand": Vector3(0.02, 0.6, 0.4),
			"dir": Vector3(0.04, 1.0, 0.08).normalized(), "grip": 0.62 - MonkeyPose.HALF,
			"grip2": 0.3, "free": 1.0, "elbow_low": 1.0, "claw": Vector3(0.42, 0.14, -0.14),
			"hip": 0.36, "lean": 0.8, "yaw": -0.2, "glance": 0.0,
			"tail": Vector3(0.9, 0.0, 1.5)}, true)
	var sprung: Dictionary = down.merged({"hand": Vector3(-0.2, 0.6, 0.36),
			"claw": Vector3(0.14, 0.62, -0.28), "hip": 0.44, "lean": 0.5,
			"tail": Vector3(1.3, 0.5, 1.4)}, true)
	if time < 20.0:
		return Strike._blend(ready, down, smoothstep(1.0, 13.0, time), "straight")
	var pose: Dictionary = Strike._blend(down, sprung, smoothstep(20.0, 25.0, time), "straight")
	pose = Strike._blend(pose, ready, smoothstep(31.0, 40.0, time), "straight")
	# Off the floor for the first of the way back.
	var up: float = 0.14 * sin(PI * clampf((time - 20.0) / 14.0, 0.0, 1.0))
	_lift(pose, up)
	return pose


# One hand on the tip of the staff and the body swung round it, stretched out
# level, the feet passing through the opponent while the move can hit.
static func _circling(move: Dictionary, time: float, start: float, last: float, after: float,
		height: float, chest: Vector3, clock: float) -> Dictionary:
	var scale: float = height / 1.55
	var reach: float = float(move.reach) / 10000.0
	var mark: Vector3 = AttackPose.contact(move, height, chest)
	var toward: float = atan2(mark.z, maxf(mark.x, 0.05))
	var far: float = clampf(Vector2(mark.x, mark.z).length(), 0.45, reach) / scale
	# Behind, then across the front while it is live, then on round to behind.
	var turned: float = lerpf(-PI * 0.9, -0.12, smoothstep(start - 14.0, start, time))
	turned += 0.24 * clampf((time - start) / maxf(last - start, 1.0), 0.0, 1.0)
	turned += (PI * 1.1 - 0.12) * smoothstep(last, last + 13.0, time)
	var round_to: float = toward + turned
	var way := Vector3(cos(round_to), 0.0, sin(round_to))
	var out_by: float = smoothstep(start - 13.0, start - 2.0, time) \
			* (1.0 - smoothstep(0.15, 0.85, after))
	var sat: Dictionary = seat(clock)
	var high: float = mark.y / scale - TOP
	# The arm and the trunk carry the hips this far from the tip; the legs the rest.
	var hips: float = clampf(far - 0.66, 0.45, 1.02)
	var hung: Dictionary = sat.duplicate()
	hung.merge({"hip": clampf(high * 0.3, -0.12, 0.12), "lean": PI * 0.48, "drive": way.x * hips,
			"sway": way.z * hips, "tilt": 0.0, "glance": 0.0, "look": 0.4,
			# His head is toward the staff, the right shoulder on the line to it.
			"yaw": wrapf(PI - round_to + 0.2, -PI, PI),
			"hand": Vector3(0.0, -0.02, 0.0), "claw": way * (hips + 0.2) + Vector3(0.0, 0.35, 0.0),
			"tail": Vector3(0.5, 0.5, 0.9),
			"feet": [way * far + Vector3(0.0, high, 0.0),
					way * maxf(far - 0.12, 0.3) + Vector3(0.0, high - 0.14, 0.0)]}, true)
	var pose: Dictionary = Strike._blend(sat, hung, out_by, "straight")
	pose.yaw = lerp_angle(float(sat.yaw), float(hung.yaw), out_by)
	pose.hand = (sat.hand as Vector3).lerp(hung.hand, out_by)
	pose.up = TOP
	return _raised(pose, height, 1.0)


# Feet first off the top and down on to the opponent's chest, the staff pulled
# along behind.
static func _dive(move: Dictionary, time: float, start: float, after: float, height: float,
		chest: Vector3, clock: float) -> Dictionary:
	var scale: float = height / 1.55
	var reach: float = float(move.reach) / 10000.0
	var mark := Vector3(reach, 0.95, 0.0)
	if chest != Vector3.INF:
		# Never behind where he sat, however close the other stands.
		mark.x = minf(maxf(chest.x - 0.24, 0.2), reach)
		mark.z = clampf(chest.z, -0.25, 0.25)
	mark /= scale
	var fall: float = clampf(time / maxf(start, 1.0), 0.0, 1.0)
	var up: float = lerpf(TOP, 0.45, pow(fall, 1.15)) if time < start \
			else 0.45 * (1.0 - smoothstep(0.0, 0.45, after))
	var sat: Dictionary = seat(clock)
	var flying: Dictionary = Strike._ready_pose()
	# What he is carried past his usual mark, over the whole fall, hips and all.
	# Judged by where he will be as it lands, and all taken early in the fall.
	var more: float = ReachIn.dived(move, ReachIn.then(move, chest, time, start),
			mark.x * scale) / scale * fall
	var soles := Vector3(ReachIn.soles(move, chest, (mark.x + more) * scale, time, start) / scale,
			mark.y - up, mark.z)
	flying.merge({"hip": 0.55, "lean": -0.75, "yaw": 0.0, "drive": 0.1 + more, "glance": 0.0,
			"hand": Vector3(-0.12, 0.66, 0.3), "dir": Vector3(-0.92, 0.36, 0.12).normalized(),
			"grip": -0.7, "grip2": -0.3, "free": 1.0, "claw": Vector3(-0.3, 1.25, -0.45),
			"tail": Vector3(-0.4, 0.0, 0.7),
			"feet": [soles + Vector3(0.0, 0.0, -0.09), soles + Vector3(0.0, 0.0, 0.09)]}, true)
	var pose: Dictionary = Strike._blend(sat, flying, smoothstep(0.0, 1.0, fall * 1.2), "straight")
	if after > 0.0:
		var landed: Dictionary = Strike._ready_pose()
		pose = Strike._blend(flying, landed, smoothstep(0.0, 1.0, after / 0.8), "straight")
	pose.up = up
	return _raised(pose, height, 1.0 - smoothstep(0.0, 7.0, time))


# He springs up off the seat, pulls the staff up after him and brings it over, all
# in one fall from the top.
static func _felled(move: Dictionary, time: float, start: float, height: float,
		chest: Vector3, clock: float) -> Dictionary:
	var row: Dictionary = Moves.of(move)
	var target: Vector3 = AttackPose.contact(move, height, chest) / (height / MonkeyPose.TALL)
	var swing: float = start - Strike.SNAP
	var pose: Dictionary = Strike._swing_at(move, row, maxf(time, swing), target)
	if time < swing:
		var pulled: float = clampf(time / PULL, 0.0, 1.0)
		pose = Strike._blend(seat(clock), pose, pulled,
				"straight")
	var fallen: float = clampf(time / maxf(start, 1.0), 0.0, 1.0)
	pose.up = TOP * (1.0 - fallen * fallen) + 0.3 * fallen * (1.0 - fallen)
	# The hands lead the chest down, or the staff comes through it on the way.
	var led: float = smoothstep(-9.0, -5.0, time - start) * (1.0 - smoothstep(-3.0, -1.0, time - start))
	pose.hand = (pose.hand as Vector3) + Vector3(LED_OUT * led, 0.0, 0.0)
	# Over the top the front elbow has room only with the hands further out.
	var out: float = smoothstep(-7.0, -4.0, time - start) \
			* (1.0 - smoothstep(-3.0, -1.0, time - start))
	pose.hand = (pose.hand as Vector3) + Vector3(OVER_OUT * out, 0.0, 0.0)
	return _raised(pose, height, 1.0 - smoothstep(0.0, PULL * 0.8, time))


## Knocked off the top: the pose of a fall, raised by where he has got to, arms
## rowing, the staff tipped out from under him and caught. time is the action
## tick and floored the tick he lands on.
static func knocked(shape: Dictionary, time: float, floored: float, height: float) -> void:
	var scale: float = height / 1.55
	var fallen: float = clampf((time - 1.0) / maxf(floored - 1.0, 1.0), 0.0, 1.0)
	var up: float = TOP * (1.0 - fallen * fallen) * scale
	shape.lift = float(shape.get("lift", 0.0)) + up
	shape.lofted = up
	# Feet are placed from the floor, so any the fall brings are raised with him.
	if shape.has("feet"):
		shape.feet = [(shape.feet[0] as Vector3) + Vector3.UP * up,
				(shape.feet[1] as Vector3) + Vector3.UP * up]
	# Struck, he is still squatting where he sat; the legs open as he drops.
	var squatting: float = 1.0 - smoothstep(2.0, 8.0, time)
	if squatting > 0.0:
		shape.hip = lerpf(float(shape.hip), 0.3 * scale, squatting)
		shape.lean = lerpf(float(shape.lean), 0.55, squatting)
		var spread := Vector3(0.0, 0.0, 0.14 + 0.16 * (1.0 - squatting)) * scale
		var soles := Vector3(0.02 * scale, up + 0.031 * scale, 0.0)
		# Held there, and let go of a little each tick into the legs of the fall.
		shape.pinned = [soles - spread, soles + spread]
		shape.pinned_by = squatting
	var rowing: float = 1.0 - smoothstep(floored - 5.0, floored, time)
	if rowing <= 0.0:
		return
	var turn: float = time * 0.8
	var hand := Vector3(0.05 + 0.3 * cos(turn), 1.2 + 0.28 * sin(turn), 0.42) * scale
	var claw := Vector3(0.05 + 0.34 * cos(turn + PI), 1.22 + 0.34 * sin(turn + PI), -0.52) * scale
	var held: Vector3 = shape.hand
	shape.hand = held.lerp(hand, rowing)
	shape.off_hand = (shape.get("off_hand", held) as Vector3).lerp(claw, rowing)
	shape.balance = lerpf(float(shape.get("balance", 0.0)), 1.0, rowing)
	shape.lean = float(shape.lean) - 0.25 * rowing
	# Through the freeze, when the time is under one tick, it still stands upright.
	var struck: float = maxf(time - 1.0, 0.0)
	var planted: float = 1.0 - smoothstep(1.0, 5.0, struck)
	if planted > 0.0:
		shape.planted_staff = planted
		shape.planted_lean = 0.25 * struck
