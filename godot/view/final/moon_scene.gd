# What is seen in the Final Stroke's held scene, Up You Go, worked out from how
# far the scene has got. He slides his staff under the other's belt and it runs
# up to the moon, which gets a new sitter; on the ground again he yawns, knocks
# and has it back. Ticks below count from the scene's first.
extends RefCounted

const Line := preload("res://view/final/final_scene.gd")
const BodyPose := preload("res://view/body_pose.gd")
const Strike := preload("res://view/monkey/monkey_strike.gd")
const MonkeyPose := preload("res://view/monkey/monkey_pose.gd")

const STEP_FROM: int = 6
const UNDER_FROM: int = 30
const UNDER: int = 48
const GLANCE: int = 52
const TAP: int = 66
const LAUNCH: int = 75
const CLOUDS: int = 100
const MOON: int = 150
const SET_DOWN: int = 178
const GROUND: int = 215
const YAWN: int = 228
const KNOCK: int = 252
const SHRINK: int = 260
const SHRUNK: int = 276
const SHOULDERED: int = 286
## The sky starts back before the scene ends, to have time to change slowly.
const DAWN: int = 262
const END: int = 300

## The beaten one is not in the arena afterwards.
const GONE: bool = true
const SOUNDS: Array = [[TAP, "up_you_go_tap"], [LAUNCH, "up_you_go_launch"],
		[CLOUDS, "up_you_go_clouds"], [MOON, "up_you_go_moon"], [YAWN, "up_you_go_yawn"],
		[KNOCK, "up_you_go_knock"], [SHRINK, "up_you_go_shrink"]]

## Where the moon's picture is made, far over the arena, and the three still
## pictures of the way up, above that.
const SKY := Vector3(0.0, 200.0, 0.0)
const WAY_UP := Vector3(0.0, 320.0, 0.0)
const STILLS: int = 3
const MOON_RADIUS: float = 4.6
## The winner's distance from the other, and the staff's belt and top.
const REACH: float = 1.55
const BELT: float = 0.55
## Folded over the tip, the belt is about here above the feet.
const HUNG: float = 0.42
const TOP: float = 34.0
## How far the column of stone stands behind the winner's shoulder.
const COLUMN: float = 0.42


## final_scene.gd's places, with the winner a staff's length from the other.
static func places(state: Dictionary, rules: Dictionary) -> Dictionary:
	var out: Dictionary = Line.places(state, rules)
	out.winner = (out.loser as Vector3) - (out.way as Vector3) * REACH
	out.from = (out.winner as Vector3) - (out.way as Vector3) * 0.45
	return out


## The staff's ends in the arena while it is down here: the foot by his feet and
## the tip under the other's belt.
static func _laid(spots: Dictionary, height: float) -> Array[Vector3]:
	var way: Vector3 = spots.way
	var foot: Vector3 = (spots.winner as Vector3) + way * 0.2 + (spots.side as Vector3) * 0.14
	var tip: Vector3 = (spots.loser as Vector3) - way * 0.12 + Vector3.UP * height * BELT
	return [foot + Vector3.UP * 0.03, tip]


## How high the staff's tip has run, from its start under the belt.
static func _climb(t: float, from: float) -> float:
	var part: float = clampf((t - LAUNCH) / float(MOON - LAUNCH), 0.0, 1.0)
	return from + (TOP - from) * (0.35 * part + 0.65 * part * part)


## [from, to, radius] of the staff where it is drawn apart from his hands, or [].
static func staff(t: float, state: Dictionary, rules: Dictionary,
		heights: Array[float]) -> Array:
	var spots: Dictionary = places(state, rules)
	var loser: int = 1 - Line.striker(state)
	var laid: Array[Vector3] = _laid(spots, heights[loser])
	if t >= float(CLOUDS) and t < float(MOON):
		var seen: Vector3 = _on_the_way(t)
		return [seen + Vector3.DOWN * 20.0, seen, 0.045]
	if t >= float(LAUNCH) and t < float(CLOUDS):
		var up: float = _climb(t, laid[1].y)
		var tip := Vector3(laid[1].x, up, laid[1].z)
		return [laid[0], tip, 0.03]
	if t >= float(MOON) and t < float(GROUND):
		var seat: Vector3 = _seat(t, spots)
		return [seat + Vector3.DOWN * 16.0 - (spots.way as Vector3) * 7.0,
				seat + Vector3.DOWN * 0.05, 0.05]
	if t >= float(GROUND) and t < float(SHRUNK):
		var at: Vector3 = _column_at(spots)
		var shrunk: float = smoothstep(float(SHRINK), float(SHRUNK), t)
		return [at, at + Vector3.UP * lerpf(9.0, MonkeyPose.STAFF, shrunk),
				lerpf(0.24, 0.024, shrunk)]
	return []


static func _column_at(spots: Dictionary) -> Vector3:
	return (spots.winner as Vector3) - (spots.way as Vector3) * COLUMN \
			- (spots.side as Vector3) * 0.15


## Which of the still pictures of the way up is shown.
static func still(t: float) -> int:
	return clampi(int((t - CLOUDS) * STILLS / float(MOON - CLOUDS)), 0, STILLS - 1)


# The staff's tip in the picture on the way up: nearly still, as anything large
# that moves would flash.
static func _on_the_way(t: float) -> Vector3:
	var part: float = fmod((t - CLOUDS) * STILLS / float(MOON - CLOUDS), 1.0)
	return WAY_UP + Vector3.UP * (-0.4 + 0.8 * part)


## Where the moon is, dipping under the new weight and coming partly back.
static func moon(t: float, spots: Dictionary) -> Vector3:
	var dip: float = smoothstep(float(SET_DOWN), float(SET_DOWN) + 8.0, t) * 0.45 \
			- smoothstep(float(SET_DOWN) + 8.0, float(SET_DOWN) + 26.0, t) * 0.2
	return SKY - (spots.side as Vector3) * 2.0 + Vector3.DOWN * (2.4 + dip)


## Where the other sits: brought up by the tip, then on the moon's edge.
static func _seat(t: float, spots: Dictionary) -> Vector3:
	var at: Vector3 = moon(t, spots)
	var edge: Vector3 = at - (spots.way as Vector3) * 1.3 \
			+ Vector3.UP * sqrt(MOON_RADIUS * MOON_RADIUS - 1.3 * 1.3)
	var come: float = smoothstep(float(MOON), float(SET_DOWN), t)
	return edge + (Vector3.UP * 1.1 - (spots.way as Vector3) * 0.7) * (1.0 - come)


static func bodies(t: float, state: Dictionary, rules: Dictionary, heights: Array[float],
		_mouth: Vector3, _along: Vector3) -> Dictionary:
	var who: int = Line.striker(state)
	var spots: Dictionary = places(state, rules)
	var way: Vector3 = spots.way
	var side: Vector3 = spots.side
	var yaw: float = atan2(-way.z, way.x)
	var at: Array[Vector3] = [spots.loser, spots.loser]
	var turned: Array[float] = [yaw + PI, yaw + PI]
	var pose: Array[Dictionary] = [{}, {}]
	var face: Array[String] = ["pain", "pain"]
	var gone: Array[bool] = [false, false]
	at[who] = (spots.from as Vector3).lerp(spots.winner,
			smoothstep(float(STEP_FROM), float(UNDER_FROM), t))
	turned[who] = yaw
	face[who] = "shout" if t >= float(YAWN) and t < float(KNOCK) - 6.0 else "neutral"
	pose[who] = _striker(t, heights[who], spots, heights[1 - who])
	var other: int = 1 - who
	pose[other] = BodyPose.of("stagger", 8.0 + sin(t * 0.09) * 3.0, rules, heights[other])
	pose[other].merge({"lean": 0.25 + 0.1 * sin(t * TAU / 70.0), "hip": heights[other] * 0.42,
			"slack": true}, true)
	if t >= float(LAUNCH):
		# Folded over the tip and carried.
		var tip: float = _climb(t, heights[other] * BELT)
		var lift: float = smoothstep(float(LAUNCH), float(LAUNCH) + 5.0, t)
		at[other] = (spots.loser as Vector3) \
				+ Vector3.UP * (tip - heights[other] * lerpf(BELT, HUNG, lift))
		pose[other].merge({"lean": lerpf(0.25, 2.1, lift),
				"legs": [Vector2(-0.25, -0.2), Vector2(-0.45, -0.1)]}, true)
		if t >= float(CLOUDS):
			at[other] = _on_the_way(t) + Vector3.DOWN * heights[other] * HUNG
	if t >= float(MOON):
		# Set down as a cat on a cushion.
		at[other] = _seat(t, spots) + Vector3.DOWN * heights[other] * 0.14
		turned[other] = atan2(side.z, -side.x) + 0.5
		pose[other].merge({"lean": 0.35, "hip": heights[other] * 0.16,
				"legs": [Vector2(1.35, -1.6), Vector2(1.2, -1.45)]}, true)
		face[other] = "neutral"
	if t >= float(GROUND):
		gone[other] = true
		at[other] = spots.loser
		at[who] = spots.winner
		# Facing us.
		turned[who] = atan2(-side.z, side.x)
	return {"at": at, "yaw": turned, "pose": pose, "face": face, "who": who, "glow": 0.0,
			"final": true, "sheathed": 0.0, "gone": gone}


## His own figures, as monkey_strike.gd has them.
static func _figure(over: Dictionary) -> Dictionary:
	return Strike._ready_pose().merged({"dir": Vector3.UP, "grip": 0.0, "grip2": 0.3, "free": 1.0,
			"glance": 0.0, "drive": 0.0, "yaw": 0.0}, true).merged(over, true)


static func _to(from: Dictionary, to: Dictionary, t: float, start: float, end: float) -> Dictionary:
	return Strike._blend(from, to, smoothstep(start, end, t), "straight")


static func _striker(t: float, height: float, spots: Dictionary, other: float) -> Dictionary:
	var scale: float = height / MonkeyPose.TALL
	var feet: Array = [Vector3(0.18, 0.031, -0.22), Vector3(-0.2, 0.031, 0.22)]
	var strolling: Dictionary = _figure({"hand": Vector3(0.12, 0.8, 0.42), "claw": Vector3(0.0, 0.6, -0.34),
			"hip": 0.6, "lean": 0.08, "tail": Vector3(-0.3, 0.3, 1.7), "feet": feet})
	var sliding: Dictionary = strolling.merged({"claw": Vector3(0.22, 0.72, -0.2), "hip": 0.5,
			"lean": 0.28}, true)
	var tapping: Dictionary = sliding.merged({"claw": Vector3(0.5, 0.82, -0.02), "hip": 0.54}, true)
	var watching: Dictionary = strolling.merged({"recline": 0.4, "lean": -0.12,
			"claw": Vector3(0.28, 1.34, -0.14), "hip": 0.62}, true)
	var leaning: Dictionary = _figure({"hand": Vector3(-0.2, 0.55, 0.3), "claw": Vector3(0.05, 0.6, -0.34),
			"hip": 0.58, "lean": -0.14, "tilt": 0.1, "tail": Vector3(-0.2, 0.7, 1.6),
			"feet": [Vector3(0.22, 0.031, -0.12), Vector3(-0.04, 0.031, 0.14)]})
	var yawning: Dictionary = leaning.merged({"claw": Vector3(0.26, 1.28, -0.02), "recline": 0.4,
			"hip": 0.62, "hand": Vector3(-0.1, 1.55, 0.3)}, true)
	var knocking: Dictionary = leaning.merged({"claw": Vector3(-0.34, 0.95, -0.02), "yaw": 0.5,
			"tilt": 0.04}, true)
	# Across his shoulders, an arm hung over each end.
	var shouldered: Dictionary = _figure({"hand": Vector3(-0.08, 1.2, 0.44),
			"claw": Vector3(-0.08, 1.2, -0.44), "dir": Vector3(0.0, 0.0, 1.0), "grip": 0.44,
			"grip2": -0.44, "free": 0.0, "hip": 0.62, "lean": 0.0, "tail": Vector3(-0.4, 0.5, 1.5),
			"feet": feet})
	var figure: Dictionary = strolling
	if t >= float(UNDER_FROM):
		figure = _to(strolling, sliding, t, UNDER_FROM, UNDER)
	if t >= float(TAP) - 6.0:
		figure = _to(sliding, tapping, t, TAP - 6.0, TAP)
	if t >= float(TAP) + 2.0:
		figure = _to(tapping, sliding, t, TAP + 2.0, TAP + 7.0)
	if t >= float(LAUNCH):
		figure = _to(sliding, watching, t, LAUNCH, LAUNCH + 16.0)
	if t >= float(GROUND):
		figure = _to(leaning, yawning, t, YAWN, YAWN + 12.0)
	if t >= float(KNOCK) - 10.0:
		# Twice with the knuckles.
		figure = _to(yawning, knocking, t, KNOCK - 10.0, KNOCK - 3.0)
		var rap: float = maxf(sin(clampf((t - KNOCK) / 8.0, 0.0, 1.0) * TAU * 2.0), 0.0)
		figure.claw = (figure.claw as Vector3) + Vector3(0.08 * rap, 0.0, 0.0)
	if t >= float(SHRUNK):
		figure = _to(knocking, shouldered, t, SHRUNK, SHOULDERED)
	# He looks up at the other, then at us.
	if t < float(LAUNCH):
		var up: float = smoothstep(float(UNDER), float(GLANCE), t) \
				- smoothstep(float(GLANCE), float(GLANCE) + 6.0, t)
		var across := Vector3(-(spots.way as Vector3).z, 0.0, (spots.way as Vector3).x)
		var us: float = -signf((spots.side as Vector3).dot(across))
		figure.recline = 0.3 * up
		figure.glance = us * 0.9 * smoothstep(float(GLANCE), float(GLANCE) + 7.0, t)
	var out: Dictionary = Strike._out(figure, height)
	out.merge({"monkey": true, "tip": 0.0, "spin": 0.0, "lift": 0.0,
			"rides": t >= float(LAUNCH) and t < float(SHRUNK)}, true)
	if t >= float(UNDER_FROM) and t < float(LAUNCH):
		# The staff from the floor to the other's belt, held where his hand meets it.
		var laid: Array[Vector3] = _laid(spots, other)
		var here: Vector3 = (spots.winner as Vector3)
		var into := Basis(Vector3.UP, -atan2(-(spots.way as Vector3).z, (spots.way as Vector3).x))
		var foot: Vector3 = into * (laid[0] - here)
		var tip: Vector3 = into * (laid[1] - here)
		var along: Vector3 = (tip - foot).normalized()
		var come: float = smoothstep(float(UNDER_FROM), float(UNDER), t)
		var held: Vector3 = foot + along * (tip.distance_to(foot) - MonkeyPose.HALF - 0.25)
		out.hand = (out.hand as Vector3).lerp(held, come)
		out.blade = (out.blade as Vector3).slerp(along, come)
		out.grip = lerpf(out.get("grip", 0.0), -0.25, come)
		out.length = MonkeyPose.HALF + 0.25
	elif not out.rides:
		out.length = MonkeyPose.HALF - float(figure.grip)
	out.grip = out.get("grip", float(figure.grip) * scale)
	return out


## {"from", "to", "fov"}: still pictures joined by cuts. From the side up to the
## launch and a beat after; three on the way up; the moon; the ground again.
static func shot(t: float, state: Dictionary, rules: Dictionary,
		heights: Array[float]) -> Dictionary:
	var spots: Dictionary = places(state, rules)
	var side: Vector3 = spots.side
	var middle: Vector3 = ((spots.winner as Vector3) + (spots.loser as Vector3)) * 0.5
	var height: float = heights[Line.striker(state)]
	if t < float(CLOUDS):
		return {"from": middle + side * 4.3 + Vector3.UP * 1.0, "to": middle + Vector3.UP * 0.95,
				"fov": 35.0}
	if t < float(MOON):
		return {"from": WAY_UP + side * 9.0, "to": WAY_UP + Vector3.DOWN * 0.4, "fov": 35.0}
	if t < float(GROUND):
		return {"from": SKY + side * 22.0, "to": SKY + Vector3.UP * 0.2, "fov": 35.0}
	var his: Vector3 = spots.winner
	return {"from": his + side * 3.9 + Vector3.UP * height * 0.7,
			"to": his + Vector3.UP * height * 0.82, "fov": 35.0}


## How he stands once it is over: the staff across his shoulders.
static func at_ease(height: float, _mouth: Vector3, _along: Vector3) -> Dictionary:
	var still := {"way": Vector3.RIGHT, "side": Vector3.BACK, "winner": Vector3.ZERO,
			"loser": Vector3.RIGHT * REACH}
	return _striker(float(END), height, still, height)
