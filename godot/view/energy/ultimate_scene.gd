# What is seen in an Ultimate's held scene, worked out from how far the scene has
# got and nothing else, so that a skip, a pause or a replay needs no timer. The
# rules know only its length. Ticks below count from its first.
extends RefCounted

const Ultimate := preload("res://sim/ultimate.gd")
const Units := preload("res://view/units.gd")
const AttackPose := preload("res://view/attack_pose.gd")
const BodyPose := preload("res://view/body_pose.gd")

## The camera cuts, and nowhere else.
const SIDE: int = 75
const WIDE: int = 150
## He draws back, then passes through; the cuts appear and hang.
const DASH: int = 150
const LINES: int = 153
const ARRIVED: int = 159
## He sheathes the sword, and at its click all seven cuts open together.
const SHEATHE: int = 200
const CLICK: int = 255
## How far past the other fighter he ends up, and how far inside the wall.
const PAST: float = 1.6
const INSIDE: float = 0.4


## Who is shown striking, or -1 when no Ultimate's scene plays: the Final
## Stroke's is held the same way and is not this one. Two who struck each other
## are shown as one, the first.
static func striker(state: Dictionary) -> int:
	if int(state.get("scene_left", 0)) <= 0 or state.scene_by.has(Ultimate.FINAL):
		return -1
	return 0 if int(state.scene_by[0]) != 0 else 1


## The tick of the scene being drawn; blend runs toward the newest state.
static func time(state: Dictionary, rules: Dictionary, blend: float) -> float:
	var move: Dictionary = move_of(state, rules)
	return maxf(float(int(move.scene) - int(state.scene_left)) - 1.0 + blend, 0.0)


static func move_of(state: Dictionary, rules: Dictionary) -> Dictionary:
	var who: int = rules_index(state)
	return rules.fighters[who].moves[rules.fighters[who].by_input["U"]]


static func rules_index(state: Dictionary) -> int:
	return int(state.fighters[striker(state)].who)


## From the one who strikes to the one struck, even where the two coincide.
static func way_of(spots: Array[Vector3]) -> Vector3:
	var span: Vector3 = spots[1] - spots[0]
	return span.normalized() if span.length() > 0.001 else Vector3.RIGHT


## Where the two stand: from the striker, to the other, and where he ends up.
static func places(state: Dictionary, rules: Dictionary) -> Array[Vector3]:
	var who: int = striker(state)
	var mine: Dictionary = state.fighters[who]
	var theirs: Dictionary = state.fighters[1 - who]
	var from: Vector3 = Units.point(mine.x, 0, mine.z)
	var to: Vector3 = Units.point(theirs.x, 0, theirs.z)
	var way := Vector3(to.x - from.x, 0.0, to.z - from.z)
	way = way.normalized() if way.length() > 0.001 else Vector3.RIGHT
	var limit: float = float(rules.arena.radius) / Units.METER - INSIDE
	# Straight on where the wall leaves room, else off to whichever side has it.
	var end: Vector3 = to + way * PAST
	for turn: float in [PI * 0.25, -PI * 0.25, PI * 0.5, -PI * 0.5, PI * 0.75, -PI * 0.75, PI]:
		if end.length() <= limit:
			break
		end = to + way.rotated(Vector3.UP, turn) * PAST
	end = end.limit_length(limit)
	return [from, to, end]


## {"at", "yaw", "pose", "face"} with one of each per fighter, and "sheathed"
## from 0 to 1. height is each fighter's; mouth is where the striker's scabbard
## opens in his own space and along the way out of it.
static func bodies(t: float, state: Dictionary, rules: Dictionary, heights: Array[float],
		mouth: Vector3, along: Vector3) -> Dictionary:
	var who: int = striker(state)
	var spots: Array[Vector3] = places(state, rules)
	var way: Vector3 = way_of(spots)
	var dash: float = smoothstep(float(DASH), float(ARRIVED), t)
	var on: Vector3 = (spots[2] - spots[1]).normalized()
	var yaw: float = atan2(-way.z, way.x)
	var at: Array[Vector3] = [spots[1], spots[1]]
	var turned: Array[float] = [yaw + PI, yaw + PI]
	var pose: Array[Dictionary] = [{}, {}]
	var face: Array[String] = ["pain", "pain"]
	at[who] = spots[0].lerp(spots[2], dash)
	# He arrives with his back to the one he passed.
	turned[who] = yaw if t < float(ARRIVED) else atan2(-on.z, on.x)
	pose[who] = _striking(t, heights[who], mouth, along)
	face[who] = "shout" if t >= 135.0 and t < float(ARRIVED) + 8.0 \
			else ("angry" if t >= 55.0 and t < float(SHEATHE) else "neutral")
	pose[1 - who] = _struck(t, rules, heights[1 - who])
	return {"at": at, "yaw": turned, "pose": pose, "face": face,
			"sheathed": smoothstep(float(SHEATHE) + 8.0, float(CLICK), t)}


static func _struck(t: float, rules: Dictionary, height: float) -> Dictionary:
	var pose: Dictionary = BodyPose.of("stagger", 8.0, rules, height)
	# The cuts opening take his legs from under him; the fall follows the scene.
	var given: float = smoothstep(float(CLICK), float(CLICK) + 30.0, t)
	pose.lean = lerpf(pose.lean, -0.6, given)
	pose.hip = lerpf(pose.hip, height * 0.38, given)
	pose.legs = [(pose.legs[0] as Vector2).lerp(Vector2(1.0, -1.6), given),
			(pose.legs[1] as Vector2).lerp(Vector2(-0.1, -1.1), given)]
	return pose


static func _striking(t: float, height: float, mouth: Vector3, along: Vector3) -> Dictionary:
	var calm: Dictionary = _key(height, Vector3(0.3, 0.5, 0.06), Vector3(0.75, -0.55, 0.1), 0.45,
			0.05, 0.0, Vector2(0.2, -0.3), Vector2(-0.12, -0.2))
	var drawn: Dictionary = _key(height, Vector3(-0.22, 0.46, 0.3), Vector3(-0.95, 0.02, 0.3), 0.36,
			0.4, -0.8, Vector2(1.0, -1.3), Vector2(-0.75, -0.35))
	var passing: Dictionary = _key(height, Vector3(0.45, 0.5, -0.1), Vector3(0.75, 0.05, -0.66), 0.34,
			0.55, 0.7, Vector2(1.15, -1.2), Vector2(-0.95, -0.2))
	var done: Dictionary = _key(height, Vector3(0.3, 0.42, -0.34), Vector3(0.2, -0.25, -0.95), 0.37,
			0.35, 0.45, Vector2(0.95, -1.3), Vector2(-0.6, -0.4))
	var upright: Dictionary = _key(height, Vector3.ZERO, along * -1.0, 0.45, 0.04, 0.0,
			Vector2(0.14, -0.2), Vector2(-0.1, -0.16))
	# The hilt comes down the scabbard's own line.
	upright.hand = mouth + along * 0.75 * (1.0 - smoothstep(float(SHEATHE) + 8.0, float(CLICK), t))
	if t < float(SIDE):
		return calm
	if t < float(DASH):
		return _mix(calm, drawn, smoothstep(float(SIDE), float(SIDE) + 50.0, t))
	if t < float(SHEATHE):
		var cut: Dictionary = _mix(drawn, passing, smoothstep(float(DASH), float(LINES), t))
		return _mix(cut, done, smoothstep(float(ARRIVED), float(ARRIVED) + 14.0, t))
	return _mix(done, upright, smoothstep(float(SHEATHE), float(SHEATHE) + 16.0, t))


# hand and hip are in fractions of the height where they go up.
static func _key(height: float, hand: Vector3, blade: Vector3, hip: float, lean: float,
		yaw: float, front: Vector2, back: Vector2) -> Dictionary:
	var pose: Dictionary = AttackPose.guard(height)
	pose.merge({"hand": Vector3(hand.x, height * hand.y, hand.z), "blade": blade.normalized(),
			"hip": height * hip, "lean": lean, "yaw": yaw, "legs": [front, back],
			"tip": 0.0, "lift": 0.0, "spin": 0.0}, true)
	return pose


static func _mix(from: Dictionary, to: Dictionary, part: float) -> Dictionary:
	var pose: Dictionary = from.duplicate()
	for key: String in ["hand", "blade"]:
		pose[key] = (from[key] as Vector3).lerp(to[key], part)
	for key: String in ["hip", "lean", "yaw"]:
		pose[key] = lerpf(from[key], to[key], part)
	pose.legs = [(from.legs[0] as Vector2).lerp(to.legs[0], part),
			(from.legs[1] as Vector2).lerp(to.legs[1], part)]
	return pose


## {"from", "to", "fov"}: the close look at his face, the low one from the side as
## he draws back, and the wide one for everything after. side is level and points
## from the fight to the camera that was watching it.
static func camera(t: float, state: Dictionary, rules: Dictionary, height: float,
		side: Vector3) -> Dictionary:
	var spots: Array[Vector3] = places(state, rules)
	var way: Vector3 = way_of(spots)
	var across := Vector3(-way.z, 0.0, way.x)
	if across.dot(side) < 0.0:
		across = -across
	var from: Vector3 = spots[0]
	if t < float(SIDE):
		var head: Vector3 = from + Vector3.UP * height * 0.9
		var out: float = lerpf(1.45, 1.15, t / SIDE)
		return {"from": head + (way * 0.75 + across * 0.66).normalized() * out + Vector3.UP * 0.02,
				"to": head, "fov": 28.0}
	if t < float(WIDE):
		var near: float = lerpf(2.9, 2.5, (t - SIDE) / float(WIDE - SIDE))
		return {"from": from + across * near - way * 0.35 + Vector3.UP * 0.35,
				"to": from + Vector3.UP * height * 0.6 - way * 0.15, "fov": 35.0}
	var middle: Vector3 = (from + spots[2]) * 0.5 + Vector3.UP * height * 0.55
	var span: float = from.distance_to(spots[2])
	var far: float = maxf((span * 0.5 + 0.9) / 0.5, 4.2)
	return {"from": middle + across * far + Vector3.UP * 0.25, "to": middle, "fov": 35.0}
