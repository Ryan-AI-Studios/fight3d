# The camera and the stage answering a blow: knock, step closer, cracks, low
# dust and a push of wind. Told the tiers of sound/weight.gd, and draws from the
# blow's tick, so that a match gone back takes back what had not happened yet.
extends Node3D

const Parts := preload("res://view/stage/parts.gd")
const Moves := preload("res://view/stage/camera_moves.gd")
const Marks := preload("res://view/stage/slam_marks.gd")
const Units := preload("res://view/units.gd")

## A slam lands without a freeze of its own: the camera holds this long.
const SLAM_HOLD: int = 6
## A landing that is no slam has the same dust at this much of its width and height.
const LANDING: float = 0.6
const WIND_FOR: Array[String] = ["slam", "last"]
## How fast the wind sends cloth and hair away, in meters a second.
const GUST: float = 3.5

var marks := Marks.new()
## {"id", "tick", "hold", "tier", "way", "seed"} for each blow still moving.
var _live: Array = []
var _phase: String = ""
var _now: int = 0


func _init() -> void:
	add_child(marks)


## Draws a slam's crack and dust once, so that the graphics card has them ready
## before the first slam: without it that picture stands for a fifth of a second.
## The caller hides the screen meanwhile. Without a screen there is nothing to do.
func warm_up() -> void:
	if DisplayServer.get_name() == "headless":
		return
	# The camera is placed by the first drawn frame.
	await get_tree().process_frame
	marks.crack(Vector3.ZERO, 0.0, _now)
	marks.dust(Vector3.ZERO, 0.0, _now, 1.0)
	marks.draw(_now)
	for i: int in 2:
		await get_tree().process_frame
	marks.clear()


## Takes a tick's state, before anything of that tick raises dust: what a match
## gone back has not yet seen goes, and a new round starts clean.
func turn(state: Dictionary) -> void:
	# The first tick too: loading draws one of every effect, dust among them.
	if _phase == "" or (state.phase == "opening" and _phase != "opening"):
		clear()
	_phase = state.phase
	_now = int(state.tick)
	_forget(int(state.tick))
	marks.forget(int(state.tick))


## Once for each tick, with its blows and the state after it. models are the two
## drawn fighters, null where there is no art.
func feel(blows: Array, state: Dictionary, models: Array = [null, null]) -> void:
	turn(state)
	# A scene aims the camera and sets its own stage.
	if int(state.scene_left) > 0:
		return
	for blow: Dictionary in blows:
		var tier: String = blow.tier
		if not Moves.KNOCK.has(tier) or _live.any(func(one: Dictionary) -> bool: return one.id == blow.id):
			continue
		var struck: Dictionary = state.fighters[blow.on]
		var striker: Dictionary = state.fighters[blow.by]
		var floor_at: Vector3 = Units.point(struck.x, 0, struck.z)
		var forward: Vector3 = floor_at - Units.point(striker.x, 0, striker.z)
		forward = forward.normalized() if forward.length() > 0.001 else Vector3.RIGHT
		var way: Vector3 = forward
		if tier == "launch":
			way = (forward * 0.4 + Vector3.UP).normalized()
		elif tier == "slam":
			way = Vector3.DOWN
		var seed: float = float(hash(blow.id) % 1000) / 1000.0
		var hold: int = SLAM_HOLD if tier == "slam" else int(state.freeze)
		_live.append({"id": blow.id, "tick": int(state.tick), "hold": hold, "tier": tier, "way": way,
				"seed": seed})
		if tier == "slam" and Parts.cracks:
			marks.crack(floor_at, seed, int(state.tick))
		if tier == "slam" and Parts.dust:
			marks.dust(floor_at, seed, int(state.tick), 1.0)
		if tier in WIND_FOR and Parts.wind:
			for model: Node3D in models:
				if model != null:
					blow_cloth(model.get("cloth"), floor_at)


## The dust of any other landing, and of a launcher's feet, in place of the
## blows' own.
func puff(at: Vector3, seed: float, strength: float) -> void:
	marks.dust(at, seed, _now, LANDING, strength)


## Sends a fighter's cloth and hair away from a spot on the floor, once: the
## swing and its return are the cloth's own.
static func blow_cloth(cloth: RefCounted, from: Vector3) -> void:
	if cloth == null:
		return
	for chain: Object in cloth.get("chains"):
		var points: Array = chain.get("points")
		var past: Array = chain.get("past")
		for k: int in range(1, past.size()):
			var away: Vector3 = (points[k] as Vector3) - from
			away.y = 0.0
			var gust: Vector3 = away.normalized() + Vector3.UP * 0.35
			past[k] -= gust * GUST / 60.0 * clampf(2.0 - away.length() * 0.4, 0.4, 1.0)


## Once for each drawn frame, after the camera is placed and shaken. old_shake is
## what was added to it, which a knock replaces. mid is between the fighters.
func frame(camera: Camera3D, state: Dictionary, old_shake: Vector2, mid: Vector3,
		reduced: bool) -> void:
	_forget(int(state.tick))
	marks.calm = reduced
	marks.draw(int(state.tick))
	if camera == null or int(state.scene_left) > 0:
		return
	var tick: int = state.tick
	var closer: float = 0.0
	var knock := Vector2.ZERO
	var amounts: Array = [0.0, 0.0]
	for one: Dictionary in _live:
		var age: float = tick - int(one.tick)
		if Moves.STEP.has(one.tier) and Parts.step and not reduced:
			closer = maxf(closer, float(Moves.STEP[one.tier]) * Moves.step(age, one.hold))
		var local: Vector3 = camera.basis.inverse() * (one.way as Vector3)
		var way: Vector2 = Vector2(local.x, local.y).normalized()
		var now: Vector2 = Moves.knock(age, one.hold, one.seed, way,
				float(Moves.FALL_BY.get(one.tier, Moves.FALL)))
		# The strongest at this moment, never the sum: three in a row do not pile up.
		if now.length() * float(Moves.KNOCK[one.tier][0]) > knock.length() * float(amounts[0]):
			knock = now
			amounts = Moves.KNOCK[one.tier]
	if closer > 0.0:
		var ahead: float = (mid - camera.position).dot(-camera.basis.z)
		camera.position -= camera.basis.z * ahead * closer
	if not Parts.knock or knock == Vector2.ZERO:
		return
	camera.position -= camera.basis.x * old_shake.x + camera.basis.y * old_shake.y
	# A quarter with reduced flash: at half, a lit burst moved across the picture
	# counted as one flash more.
	var strength: float = Parts.shake * (0.25 if reduced else 1.0)
	if Parts.turning:
		var turn: Vector2 = knock * deg_to_rad(float(amounts[1])) * strength
		camera.rotate_object_local(Vector3.UP, -turn.x)
		camera.rotate_object_local(Vector3.RIGHT, turn.y)
		camera.rotate_object_local(Vector3.BACK, turn.x * 0.5)
	else:
		var by: Vector2 = knock * float(amounts[0]) * strength
		camera.position += camera.basis.x * by.x + camera.basis.y * by.y


## A restart or a new round: nothing of the last fight stays.
func clear() -> void:
	_live.clear()
	marks.clear()


func _forget(tick: int) -> void:
	_live = _live.filter(func(one: Dictionary) -> bool:
		var age: int = tick - int(one.tick)
		# Whichever ends later, the knock or the step, which starts its way back
		# no sooner than it has arrived.
		var hold: float = one.hold
		return age >= 0 and age <= maxf(maxf(hold, Moves.IN) + Moves.BACK, hold + Moves.PAST))
