# Where the two bodies, the staff, the moon and the camera are in the Final
# Stroke's held scene, Up You Go, worked out from how far the scene has got.
# What is placed in a picture is placed by the camera's right, not by which of
# the two won, so that each picture is the same for both. Ticks count from the
# scene's first.
extends RefCounted

const Line := preload("res://view/final/final_scene.gd")
const Poses := preload("res://view/final/moon_poses.gd")
const MonkeyPose := preload("res://view/monkey/monkey_pose.gd")

const STEP_FROM: int = 6
const UNDER_FROM: int = 30
const UNDER: int = 48
const GLANCE: int = 52
const TAP: int = 66
const LAUNCH: int = 75
## Carried out of the arena's picture, he is put where the night will show him,
## so that his hair and cloth have fallen by the cut.
const AWAY: int = 88
const CLOUDS: int = 100
const MOON: int = 150
const SET_DOWN: int = 174
const LOOKS_DOWN: int = 180
const LOOKS_UP: int = 193
const GROUND: int = 215
const YAWN: int = 222
const KNOCK: int = 249
## The knock is answered by a short beat before the stone gives.
const SHRINK: int = 266
const SHRUNK: int = 281
const SHOULDERED: int = 296
## The sky starts back before the scene ends, to have time to change slowly.
const DAWN: int = 262
const END: int = 300

## The beaten one is not in the arena afterwards.
const GONE: bool = true
const SOUNDS: Array = [[TAP, "up_you_go_tap"], [LAUNCH, "up_you_go_launch"],
		[CLOUDS, "up_you_go_clouds"], [MOON, "up_you_go_moon"], [YAWN, "up_you_go_yawn"],
		[KNOCK, "up_you_go_knock"], [SHRINK, "up_you_go_shrink"]]

## Where the moon's picture is made, far over the arena, and the pictures of the
## way up, above that.
const SKY := Vector3(0.0, 200.0, 0.0)
const WAY_UP := Vector3(0.0, 320.0, 0.0)
const FOV: float = 35.0
## The pictures of the way up: how far the camera is, and where in the frame the
## staff's tip is, in halves of its width and height. Each smaller and higher.
const STILL_FAR: Array[float] = [5.5, 11.0, 26.0]
const STILL_AT: Array[Vector2] = [Vector2(0.02, -0.05), Vector2(-0.34, 0.2), Vector2(0.4, 0.42)]
## The moon: its size, how far the camera is, where its middle is in the frame
## in metres, how far behind the sitter, and the angle of the shoulder sat on.
const MOON_RADIUS: float = 9.2
const MOON_FAR: float = 22.0
const MOON_AT := Vector2(5.0, -4.9)
const MOON_BEHIND: float = 1.0
const SHOULDER: float = 2.44
const SUNK: float = 0.2
## The way the staff comes up to it, clear of its face, and how far it draws
## back from the sitter, to leave him alone up there.
const RISING := Vector2(-0.72, -0.694)
const LET_GO: float = 2.6

## The winner's distance from the other, and how high the staff goes under.
const REACH: float = 1.55
const BELT: float = 0.55
const TOP: float = 34.0
## The column of stone: to the left of him in the picture and a little behind.
const COLUMN := Vector2(0.78, 0.15)
const COLUMN_RADIUS: float = 0.24


## final_scene.gd's places, with the winner a staff's length from the other.
static func places(state: Dictionary, rules: Dictionary, winner: int = -1) -> Dictionary:
	var out: Dictionary = Line.places(state, rules, winner)
	out.winner = (out.loser as Vector3) - (out.way as Vector3) * REACH
	out.from = (out.winner as Vector3) - (out.way as Vector3) * 0.45
	return out


## The camera's right in every picture that looks from the side.
static func right(spots: Dictionary) -> Vector3:
	return (-(spots.side as Vector3)).cross(Vector3.UP).normalized()


## The yaw of one facing that way.
static func facing(way: Vector3) -> float:
	return atan2(-way.z, way.x)


## The staff's ends in the arena while it is down here: the foot by his feet and
## the tip under the other's belt.
static func laid(spots: Dictionary, height: float) -> Array[Vector3]:
	var way: Vector3 = spots.way
	var foot: Vector3 = (spots.winner as Vector3) + way * 0.2 + (spots.side as Vector3) * 0.14
	var tip: Vector3 = (spots.loser as Vector3) - way * 0.12 + Vector3.UP * height * BELT
	return [foot + Vector3.UP * 0.03, tip]


## How high the staff's tip has run, from its start under the belt.
static func climb(t: float, from: float) -> float:
	var part: float = clampf((t - LAUNCH) / float(MOON - LAUNCH), 0.0, 1.0)
	return from + (TOP - from) * (0.35 * part + 0.65 * part * part)


## Which of the pictures of the way up is shown.
static func still(t: float) -> int:
	return clampi(int((t - CLOUDS) * STILL_FAR.size() / float(MOON - CLOUDS)), 0,
			STILL_FAR.size() - 1)


## The staff's tip on the way up: nearly still, as anything large that moves
## would flash.
static func on_the_way(t: float) -> Vector3:
	var part: float = fmod((t - CLOUDS) * STILL_FAR.size() / float(MOON - CLOUDS), 1.0)
	return WAY_UP + Vector3.UP * (-0.2 + 0.4 * part)


## Half the frame's width and height, this far from the camera.
static func half(far: float) -> Vector2:
	var high: float = far * tan(deg_to_rad(FOV * 0.5))
	return Vector2(high * 16.0 / 9.0, high)


## The point a picture of the way up looks at, level.
static func still_aim(index: int, spots: Dictionary) -> Vector3:
	var frame: Vector2 = half(STILL_FAR[index]) * STILL_AT[index]
	return WAY_UP - right(spots) * frame.x - Vector3.UP * frame.y


## Where the moon is, dipping under the new weight and coming partly back.
static func moon(t: float, spots: Dictionary) -> Vector3:
	var dip: float = smoothstep(float(SET_DOWN), float(SET_DOWN) + 8.0, t) * 0.45 \
			- smoothstep(float(SET_DOWN) + 8.0, float(SET_DOWN) + 26.0, t) * 0.2
	return SKY + right(spots) * MOON_AT.x + Vector3.UP * (MOON_AT.y - dip) \
			- (spots.side as Vector3) * MOON_BEHIND


## A point of the moon's picture as the camera sees it, in metres at its aim.
static func seen(point: Vector3, spots: Dictionary) -> Vector2:
	var from: Vector3 = point - SKY
	var near: float = MOON_FAR / (MOON_FAR - from.dot(spots.side))
	return Vector2(from.dot(right(spots)), from.y) * near


## The shoulder of the moon sat on, on the camera's side of its card.
static func seat(t: float, spots: Dictionary) -> Vector3:
	var edge: Vector2 = seen(moon(t, spots), spots) \
			+ Vector2.from_angle(SHOULDER) * (MOON_RADIUS - SUNK) * MOON_FAR / (MOON_FAR + MOON_BEHIND)
	var come: float = 1.0 - smoothstep(float(MOON), float(SET_DOWN), t)
	edge += RISING * 3.0 * come
	return SKY + right(spots) * edge.x + Vector3.UP * edge.y


## [from, to, radius] of the staff where it is drawn apart from his hands, or [].
static func staff(t: float, state: Dictionary, rules: Dictionary,
		heights: Array[float]) -> Array:
	var spots: Dictionary = places(state, rules)
	var down: Array[Vector3] = laid(spots, heights[1 - Line.striker(state)])
	if t >= float(LAUNCH) and t < float(CLOUDS):
		return [down[0], Vector3(down[1].x, climb(t, down[1].y), down[1].z), 0.03]
	if t >= float(CLOUDS) and t < float(MOON):
		var tip: Vector3 = on_the_way(t)
		return [tip + Vector3.DOWN * 60.0, tip, 0.045]
	if t >= float(MOON) and t < float(GROUND):
		var at: Vector3 = seat(t, spots)
		var way: Vector3 = right(spots) * RISING.x + Vector3.UP * RISING.y
		var back: float = LET_GO * smoothstep(float(SET_DOWN) + 6.0, float(SET_DOWN) + 22.0, t)
		return [at + way * 24.0, at + way * back, 0.06]
	if t >= float(GROUND) and t < float(SHRUNK):
		var by: float = shrunk(t)
		var foot: Vector3 = column(spots, part(by))
		return [foot, foot + Vector3.UP * lerpf(9.0, MonkeyPose.STAFF, by), radius(by)]
	return []


## How far the column has thinned to the staff again, from 0 to 1.
static func shrunk(t: float) -> float:
	return smoothstep(float(SHRINK), float(SHRUNK), t)


## How far out from him its middle is then, as column() takes it, and how thick.
static func part(by: float) -> float:
	return lerpf(1.0, 0.5, by)


static func radius(by: float) -> float:
	return lerpf(COLUMN_RADIUS, 0.024, by)


## Where the column stands, or a point this part of the way to it.
static func column(spots: Dictionary, part: float = 1.0) -> Vector3:
	return (spots.winner as Vector3) - (right(spots) * COLUMN.x
			+ (spots.side as Vector3) * COLUMN.y) * part


static func bodies(t: float, state: Dictionary, rules: Dictionary, heights: Array[float],
		_mouth: Vector3, _along: Vector3) -> Dictionary:
	var who: int = Line.striker(state)
	var other: int = 1 - who
	var spots: Dictionary = places(state, rules)
	var way: Vector3 = spots.way
	var yaw: float = facing(way)
	var at: Array[Vector3] = [spots.loser, spots.loser]
	var turned: Array[float] = [yaw + PI, yaw + PI]
	var pose: Array[Dictionary] = [{}, {}]
	var face: Array[String] = ["pain", "pain"]
	var gone: Array[bool] = [false, false]
	var stowed: Array[bool] = [false, false]
	var tall: float = heights[other]
	var monkey: bool = str(rules.fighters[state.fighters[other].who].name) == "Shihou"
	at[who] = (spots.from as Vector3).lerp(spots.winner,
			smoothstep(float(STEP_FROM), float(UNDER_FROM), t))
	turned[who] = yaw
	face[who] = "shout" if t >= float(YAWN) and t < float(KNOCK) - 8.0 else "neutral"
	pose[who] = Poses.striker(t, heights[who], spots, tall)
	pose[other] = Poses.swaying(t, rules, tall)
	if t >= float(LAUNCH):
		# Folded over the tip at the belt and carried.
		var lift: float = smoothstep(float(LAUNCH), float(LAUNCH) + 5.0, t)
		var tip: float = climb(t, tall * BELT)
		at[other] = (spots.loser as Vector3) + Vector3.UP * (tip - tall * BELT)
		pose[other].merge(Poses.folding(lift, tall), true)
	if t >= float(AWAY):
		stowed[other] = true
		# Screen left, whichever way the two stood.
		turned[other] = facing(-right(spots))
		at[other] = on_the_way(maxf(t, CLOUDS)) + Vector3.DOWN * tall * BELT
		pose[other] = Poses.hung(tall, monkey)
	if t >= float(MOON):
		turned[other] = facing(-right(spots) * 0.8 + (spots.side as Vector3) * 0.6)
		at[other] = seat(t, spots) + Vector3.DOWN * (tall * Poses.SEAT - 0.1)
		var down: float = smoothstep(float(LOOKS_DOWN), float(LOOKS_DOWN) + 8.0, t)
		var up: float = smoothstep(float(LOOKS_UP), float(LOOKS_UP) + 18.0, t)
		pose[other] = Poses.sitting(tall, down, up, monkey)
		face[other] = "neutral"
	if t >= float(GROUND):
		gone[other] = true
		at[other] = spots.loser
		at[who] = spots.winner
		turned[who] = facing(spots.side)
	return {"at": at, "yaw": turned, "pose": pose, "face": face, "who": who, "glow": 0.0,
			"final": true, "sheathed": -1000.0, "gone": gone, "stowed": stowed}


## {"from", "to", "fov"}: still pictures joined by cuts. From the side up to the
## launch and a beat after; three on the way up; the moon; the ground again.
static func shot(t: float, state: Dictionary, rules: Dictionary,
		heights: Array[float]) -> Dictionary:
	var spots: Dictionary = places(state, rules)
	var side: Vector3 = spots.side
	var middle: Vector3 = ((spots.winner as Vector3) + (spots.loser as Vector3)) * 0.5
	if t < float(CLOUDS):
		return {"from": middle + side * 4.3 + Vector3.UP * 1.0, "to": middle + Vector3.UP * 0.95,
				"fov": FOV}
	if t < float(MOON):
		var aim: Vector3 = still_aim(still(t), spots)
		return {"from": aim + side * STILL_FAR[still(t)], "to": aim, "fov": FOV}
	if t < float(GROUND):
		return {"from": SKY + side * MOON_FAR, "to": SKY, "fov": FOV}
	var aim: Vector3 = column(spots, 0.3) \
			+ Vector3.UP * heights[Line.striker(state)] * 0.76
	return {"from": aim + side * 3.9 + Vector3.DOWN * 0.1, "to": aim, "fov": FOV}


## Which way he faces once it is over: to us, so that the staff is seen.
static func ease_yaw(state: Dictionary, rules: Dictionary, winner: int,
		_facing: float) -> float:
	return facing(places(state, rules, winner).side)


## How he stands once it is over: the staff across his shoulders.
static func at_ease(height: float, _mouth: Vector3, _along: Vector3) -> Dictionary:
	var still_one := {"way": Vector3.RIGHT, "side": Vector3.BACK, "winner": Vector3.ZERO,
			"loser": Vector3.RIGHT * REACH}
	return Poses.striker(float(END), height, still_one, height)
