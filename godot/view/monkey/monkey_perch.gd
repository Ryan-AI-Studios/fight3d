# Perch and False Step as drawn. The body is posed as if on the floor and then
# lifted, the planted staff staying where it stands. Poses are as
# monkey_strike.gd has them.
extends RefCounted

const Strike := preload("res://view/monkey/monkey_strike.gd")
const Travel := preload("res://view/monkey/monkey_travel.gd")
const AttackPose := preload("res://view/attack_pose.gd")

## How high the feet rest: the top of the upright staff, in meters.
const TOP: float = 1.8
## Along the staff from its middle to the palm that holds its top.
const PALM: float = 0.87
## The action tick he sits at when a move from the top is over.
const SEATED: float = 14.0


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
			"tail": Vector3(0.9, 0.9 * sin(time * 0.12), 1.9 + 0.3 * bob),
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


## The actions "perch", "hop_off" and "false_step". time is the action tick.
static func of(action: String, time: float, rules: Dictionary, stance: Dictionary,
		height: float) -> Dictionary:
	var ready: Dictionary = Strike._ready_pose()
	if action == "false_step":
		# Low and looking the wrong way, once over, and up.
		var low: Dictionary = ready.merged({"hip": 0.34, "lean": 0.9, "glance": -1.0,
				"tail": Vector3(0.8, 0.0, 1.6)}, true)
		var rolled: Dictionary = Travel.tumble(clampf(time - 3.0, 0.0, 20.0), low, low)
		return _raised(rolled, height, 0.0)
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
	var pose: Dictionary = Strike._blend(ready, seat(time), settled, "straight")
	pose.up = up
	return _raised(pose, height, planted)


## A move made from on top. time is the attack tick minus one.
static func attack(move: Dictionary, time: float, height: float, base: Dictionary,
		chest: Vector3) -> Dictionary:
	var start: float = float(move.start) - 1.0
	var last: float = start + float(move.live) - 1.0
	var total: float = maxf(float(move.total), last + 1.0)
	var after: float = clampf((time - last) / maxf(total - last, 1.0), 0.0, 1.0)
	if int(move.keeps_perch) != 0:
		return _circling(move, time, start, last, after, height, chest)
	if move.kind == "kick":
		return _dive(move, time, start, after, height, chest)
	return _felled(move, time, start, last, height, base, chest)


# Hung by one hand from the staff's end, both legs swung the whole way round,
# passing through the opponent while the move can hit.
static func _circling(move: Dictionary, time: float, start: float, last: float, after: float,
		height: float, chest: Vector3) -> Dictionary:
	var scale: float = height / 1.55
	var reach: float = float(move.reach) / 10000.0
	var mark: Vector3 = AttackPose.contact(move, height, chest)
	var toward: float = atan2(mark.z, maxf(mark.x, 0.05))
	var far: float = clampf(Vector2(mark.x, mark.z).length(), 0.45, reach) / scale
	# Behind, then across the front while it is live, then on round to behind.
	var turned: float = lerpf(-PI * 0.9, -0.12, smoothstep(start - 8.0, start, time))
	turned += 0.24 * clampf((time - start) / maxf(last - start, 1.0), 0.0, 1.0)
	turned += (PI * 1.1 - 0.12) * smoothstep(last, last + 11.0, time)
	var round_to: float = toward + turned
	var way := Vector3(cos(round_to), 0.0, sin(round_to))
	var out_by: float = smoothstep(start - 9.0, start - 1.0, time) \
			* (1.0 - smoothstep(0.1, 0.8, after))
	# It ends as the seat he goes back to begins.
	var sat: Dictionary = seat(lerpf(time, SEATED, smoothstep(0.0, 1.0, after)))
	var high: float = mark.y / scale - TOP
	var drive: float = clampf(far - 0.7, 0.1, 0.95)
	var hung: Dictionary = sat.duplicate()
	hung.merge({"hip": clampf(high + 0.45, 0.1, 0.6), "lean": 0.35, "drive": way.x * drive,
			"sway": way.z * drive, "yaw": -wrapf(round_to, -PI, PI), "tilt": 0.0, "glance": 0.0,
			"claw": Vector3(-way.x * 0.3, 0.75, -way.z * 0.3), "tail": Vector3(-0.3, 0.8, 1.2),
			"feet": [way * far + Vector3(0.0, high, 0.0),
					way * maxf(far - 0.2, 0.2) + Vector3(0.0, high - 0.12, 0.0)]}, true)
	var pose: Dictionary = Strike._blend(sat, hung, out_by, "straight")
	pose.yaw = lerp_angle(float(sat.yaw), float(hung.yaw), out_by)
	pose.up = TOP
	return _raised(pose, height, 1.0)


# Feet first off the top and down on to the opponent's chest.
static func _dive(move: Dictionary, time: float, start: float, after: float, height: float,
		chest: Vector3) -> Dictionary:
	var scale: float = height / 1.55
	var reach: float = float(move.reach) / 10000.0
	var mark := Vector3(reach, 0.95, 0.0)
	if chest != Vector3.INF:
		mark.x = minf(chest.x - 0.2, reach)
		mark.z = clampf(chest.z, -0.25, 0.25)
	mark /= scale
	var fall: float = clampf(time / maxf(start, 1.0), 0.0, 1.0)
	var up: float = lerpf(TOP, 0.45, pow(fall, 1.15)) if time < start \
			else 0.45 * (1.0 - smoothstep(0.0, 0.45, after))
	var sat: Dictionary = seat(time)
	var flying: Dictionary = Strike._ready_pose()
	var soles := Vector3(mark.x, mark.y - up, mark.z)
	flying.merge({"hip": 0.55, "lean": -0.75, "yaw": 0.0, "drive": 0.1, "glance": 0.0,
			"hand": Vector3(-0.2, 0.8, 0.34), "dir": Vector3(-0.85, 0.45, 0.2).normalized(),
			"grip": -0.1, "grip2": 0.25, "free": 1.0, "claw": Vector3(-0.3, 1.25, -0.45),
			"tail": Vector3(-0.4, 0.0, 0.7),
			"feet": [soles + Vector3(0.0, 0.0, -0.09), soles + Vector3(0.0, 0.0, 0.09)]}, true)
	var pose: Dictionary = Strike._blend(sat, flying, smoothstep(0.0, 1.0, fall * 1.2), "straight")
	if after > 0.0:
		var landed: Dictionary = Strike._ready_pose()
		pose = Strike._blend(flying, landed, smoothstep(0.0, 1.0, after / 0.8), "straight")
	pose.up = up
	return _raised(pose, height, 0.0)


# The staff comes down with him: the over-the-top blow, begun from high up.
static func _felled(move: Dictionary, time: float, start: float, last: float, height: float,
		base: Dictionary, chest: Vector3) -> Dictionary:
	var out: Dictionary = Strike.at(move, time, height, base, chest)
	var falling: float = smoothstep(start * 0.45, start, time)
	_lift(out, TOP * (1.0 - falling * falling) * height / 1.55)
	out.lofted = out.lift
	return out
