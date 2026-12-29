# What is seen in the Final Stroke's held scene, Last Line, worked out from how
# far the scene has got, as ultimate_scene.gd does. He steps in and makes one
# slow cut in the air; the picture tears along it, and he is left standing before
# the ink with his back to us. Ticks below count from the scene's first.
extends RefCounted

const Ultimate := preload("res://sim/ultimate.gd")
const Units := preload("res://view/units.gd")
const ScenePose := preload("res://view/scene_pose.gd")
const BodyPose := preload("res://view/body_pose.gd")

const STEP_FROM: int = 6
const STEP_TO: int = 36
const RAISE: int = 72
const CUT_FROM: int = 72
const CUT_TO: int = 114
## After a silence in which nothing moves, the halves slide apart, then the ink
## pours.
const TEAR: int = 132
const INK: int = 170
## The ink covers everything, and behind it he is seen from the back, in the
## middle of the arena: there is no picture left to say where he was, and no wall
## comes between him and what he stands before.
const TURN: int = 207
const SHEATHE: int = 232
const CLICK: int = 285

## Half the distance between the two as the cut is made, in metres.
const APART: float = 0.95
## The beaten one stays where they fell.
const GONE: bool = false
const SOUNDS: Array = [[4, "last_line_breath"], [CUT_FROM, "last_line_cut"],
		[TEAR, "last_line_tear"], [INK, "last_line_ink"], [SHEATHE, "last_line_sheathe"],
		[CLICK, "last_line_click"]]
## How far the backdrop is behind him, and the other behind that.
const BEHIND: float = 0.9


static func playing(state: Dictionary) -> bool:
	return int(state.get("scene_left", 0)) > 0 and state.scene_by.has(Ultimate.FINAL)


static func striker(state: Dictionary) -> int:
	return state.scene_by.find(Ultimate.FINAL)


static func time(state: Dictionary, rules: Dictionary, blend: float) -> float:
	var length: int = rules.fighters[state.fighters[striker(state)].who].final_ticks
	return maxf(float(length - int(state.scene_left)) - 1.0 + blend, 0.0)


## {"winner", "loser", "from", "side", "way", "middle"}: where he ends up, where
## the other stands, where he steps from, the way from him to the other, the way
## from the two to the camera and the point between them. The side is the fight
## camera's, told by the state and so the same on every frame.
static func places(state: Dictionary, rules: Dictionary, winner: int = -1) -> Dictionary:
	# Once the scene is over the state no longer tells who struck.
	var who: int = striker(state) if winner < 0 else winner
	var mine: Dictionary = state.fighters[who]
	var theirs: Dictionary = state.fighters[1 - who]
	var a: Vector3 = Units.point(mine.x, 0, mine.z)
	var b: Vector3 = Units.point(theirs.x, 0, theirs.z)
	var way: Vector3 = b - a
	way = way.normalized() if way.length() > 0.001 else Vector3.RIGHT
	var middle: Vector3 = (a + b) * 0.5
	# Room for both, clear of the wall.
	var limit: float = float(rules.arena.radius) / Units.METER - APART - 0.6
	if middle.length() > limit:
		middle = middle.normalized() * limit
	var side := Vector3(-way.z, 0.0, way.x)
	var angle: float = Units.radians(state.view)
	if side.dot(Vector3(-sin(angle), 0.0, cos(angle))) < 0.0:
		side = -side
	return {"winner": middle - way * APART, "loser": middle + way * APART,
			"from": middle - way * (APART + 0.5), "way": way, "side": side, "middle": middle}


## As ultimate_scene.gd's bodies, with "glow" for how much Energy shows.
static func bodies(t: float, state: Dictionary, rules: Dictionary, heights: Array[float],
		mouth: Vector3, along: Vector3) -> Dictionary:
	var who: int = striker(state)
	var spots: Dictionary = places(state, rules)
	var way: Vector3 = spots.way
	var side: Vector3 = spots.side
	var yaw: float = atan2(-way.z, way.x)
	var at: Array[Vector3] = [spots.loser, spots.loser]
	var turned: Array[float] = [yaw + PI, yaw + PI]
	var pose: Array[Dictionary] = [{}, {}]
	var face: Array[String] = ["pain", "pain"]
	at[who] = (spots.from as Vector3).lerp(spots.winner, smoothstep(float(STEP_FROM), float(STEP_TO), t))
	turned[who] = yaw
	face[who] = "angry" if t >= float(RAISE) and t < float(CUT_TO) else "neutral"
	if t >= float(TURN):
		turned[who] = atan2(side.z, -side.x)
		at[who] = Vector3.ZERO
		at[1 - who] = -side * (BEHIND + 2.0)
	pose[who] = _striking(t, heights[who], mouth, along)
	pose[1 - who] = BodyPose.of("stagger", 8.0, rules, heights[1 - who])
	pose[1 - who].merge({"lean": 0.25, "hip": heights[1 - who] * 0.42, "slack": true}, true)
	return {"at": at, "yaw": turned, "pose": pose, "face": face, "who": who, "glow": 0.0,
			"final": true, "sheathed": smoothstep(float(SHEATHE), float(CLICK), t)}


static func _striking(t: float, height: float, mouth: Vector3, along: Vector3) -> Dictionary:
	var calm: Dictionary = ScenePose.key(height, Vector3(0.3, 0.5, 0.08), Vector3(0.7, -0.7, 0.1), 0.45,
			0.05, 0.0, Vector2(0.2, -0.3), Vector2(-0.12, -0.2))
	var stepped: Dictionary = ScenePose.key(height, Vector3(0.3, 0.52, 0.08), Vector3(0.75, -0.55, 0.1),
			0.42, 0.1, 0.0, Vector2(0.55, -0.6), Vector2(-0.4, -0.25))
	var high: Dictionary = ScenePose.key(height, Vector3(0.06, 1.08, 0.06), Vector3(-0.45, 0.89, 0.0), 0.44,
			-0.08, 0.0, Vector2(0.5, -0.5), Vector2(-0.35, -0.2))
	var level: Dictionary = ScenePose.key(height, Vector3(0.48, 0.68, 0.02), Vector3(0.95, 0.3, 0.0), 0.41,
			0.14, 0.0, Vector2(0.65, -0.7), Vector2(-0.45, -0.25))
	var low: Dictionary = ScenePose.key(height, Vector3(0.4, 0.36, 0.02), Vector3(0.7, -0.71, 0.0), 0.37,
			0.3, 0.0, Vector2(0.85, -1.1), Vector2(-0.55, -0.35))
	var upright: Dictionary = ScenePose.key(height, Vector3.ZERO, along * -1.0, 0.45, 0.02, 0.0,
			Vector2(0.14, -0.2), Vector2(-0.1, -0.16))
	# The hilt comes down the scabbard's own line.
	upright.hand = mouth + along * ScenePose.SLIDE * (1.0 - smoothstep(float(SHEATHE), float(CLICK), t))
	# The other hand holds the scabbard's mouth.
	upright.merge({"off_hand": mouth, "balance": 1.0}, true)
	if t < float(STEP_FROM):
		return calm
	if t < float(STEP_TO):
		return ScenePose.mix(calm, stepped, smoothstep(float(STEP_FROM), float(STEP_TO), t))
	if t < float(CUT_FROM):
		return ScenePose.mix(stepped, high, smoothstep(float(STEP_TO), float(RAISE), t))
	# Slow all the way, only easing at the two ends.
	var down: float = smoothstep(float(CUT_FROM), float(CUT_TO), t)
	if t < float(TURN):
		return ScenePose.mix(high, level, down * 2.0) if down < 0.5 \
				else ScenePose.mix(level, low, down * 2.0 - 1.0)
	return ScenePose.mix(low, upright, smoothstep(float(TURN), float(SHEATHE), t))


## {"from", "to", "fov"}: from the side, close, for the step, the cut and the
## tear, pushing in until the cut and then still; after that, behind him.
static func camera(t: float, spots: Dictionary) -> Dictionary:
	var side: Vector3 = spots.side
	if t < float(TURN):
		var near: float = lerpf(3.5, 3.15, smoothstep(0.0, float(CUT_FROM), t))
		var middle: Vector3 = spots.middle
		return {"from": middle + side * near + Vector3.UP * 1.2, "to": middle + Vector3.UP * 1.12,
				"fov": 35.0}
	var his := Vector3.ZERO
	var back: float = lerpf(2.9, 3.2, clampf((t - TURN) / 60.0, 0.0, 1.0))
	return {"from": his + side * back + Vector3.UP * 1.25, "to": his + Vector3.UP * 0.95, "fov": 35.0}


## As camera(), asked as every fighter's scene is.
static func shot(t: float, state: Dictionary, rules: Dictionary,
		_heights: Array[float]) -> Dictionary:
	return camera(t, places(state, rules))


## Which way the winner faces once it is over: as the fight has him.
static func ease_yaw(_state: Dictionary, _rules: Dictionary, _winner: int, facing: float) -> float:
	return facing


## How he stands once it is over, as the scene left him: the sword put away, his
## hand still on the hilt.
static func at_ease(height: float, mouth: Vector3, along: Vector3) -> Dictionary:
	return _striking(float(CLICK), height, mouth, along)
