# The calm camera: whatever the two do, both stay in the picture with the margin
# at every drawn moment; an ordinary jump leaves it where it stands; its rise
# moves by the match's ticks alone and does not jump after a match gone back.
extends RefCounted

const Check := preload("res://tests/check.gd")
const FightCamera := preload("res://view/fight_camera.gd")
const Units := preload("res://view/units.gd")

## How far a fighter's middle may stand from the side of the picture, in meters
## at its depth: the camera's own margin, a little under for the tilt.
const BESIDE: float = FightCamera.MARGIN * 0.5 - 0.02


func run(t: Check) -> void:
	var camera := FightCamera.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(camera)
	_wander(t, camera)
	_still(t, camera)
	_ticks(t, camera)
	_placed(t, camera)
	_raised_then(t, camera)
	camera.queue_free()


# Two fighters put by their place along the line and their height, in meters.
static func _state(tick: int, one: Vector2, two: Vector2, freeze: int = 0,
		phase: String = "fight") -> Dictionary:
	var fighters: Array = []
	for at: Vector2 in [one, two]:
		fighters.append({"x": roundi(at.x * Units.METER), "y": roundi(at.y * Units.METER), "z": 0})
	return {"tick": tick, "fighters": fighters, "freeze": freeze, "phase": phase, "scene_left": 0}


static func _points(state: Dictionary) -> Array:
	return state.fighters.map(func(f: Dictionary) -> Vector3: return Units.point(f.x, f.y, f.z))


# How near a fighter comes to the side, the top and the floor of the picture.
func _draw(camera: Camera3D, older: Dictionary, newer: Dictionary, blend: float) -> Array:
	var from: Array = _points(older)
	var to: Array = _points(newer)
	var first: Vector3 = (from[0] as Vector3).lerp(to[0], blend)
	var second: Vector3 = (from[1] as Vector3).lerp(to[1], blend)
	camera.call("frame", first, second, 0.0, 0.0, float(older.tick) + blend)
	return _measure(camera, first, second)


func _measure(camera: Camera3D, first: Vector3, second: Vector3) -> Array:
	var size: Vector2 = camera.get_viewport().get_visible_rect().size
	var slope: float = tan(deg_to_rad(camera.fov) * 0.5)
	var beside: float = INF
	var high: float = -INF
	var low: float = INF
	for point: Vector3 in [first, second]:
		var at: Vector3 = camera.transform.affine_inverse() * (point + Vector3.UP * 0.9)
		beside = minf(beside, -at.z * slope * size.x / size.y - absf(at.x))
		var head: Vector3 = camera.transform.affine_inverse() * (point + Vector3.UP * FightCamera.CROWN)
		high = maxf(high, head.y / (-head.z * slope))
		var feet: Vector3 = camera.transform.affine_inverse() * point
		low = minf(low, feet.y / (-feet.z * slope))
	return [beside, high, low]


# The same moment framed afresh, as the camera did before it was calm.
func _afresh(camera: Camera3D, older: Dictionary, newer: Dictionary, blend: float) -> Array:
	var from: Array = _points(older)
	var to: Array = _points(newer)
	var other := FightCamera.new()
	camera.get_viewport().add_child(other)
	other.place((from[0] as Vector3).lerp(to[0], blend), (from[1] as Vector3).lerp(to[1], blend),
			0.0, camera.get_viewport().get_visible_rect().size)
	var seen: Array = _measure(other, (from[0] as Vector3).lerp(to[0], blend),
			(from[1] as Vector3).lerp(to[1], blend))
	other.free()
	camera.make_current()
	return seen


# Walking, dashing, jumping and being launched about, from a fixed seed.
func _wander(t: Check, camera: Camera3D) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 7
	var at: Array = [Vector2(-1.5, 0.0), Vector2(1.5, 0.0)]
	var pace: Array = [0.0, 0.0]
	var rise: Array = [0.0, 0.0]
	var older: Dictionary = _state(0, at[0], at[1])
	camera.call("follow", older)
	var worst: Array = [0.0, 0.0, 0.0]
	for tick: int in range(1, 3000):
		for i: int in 2:
			if tick % 20 == 0:
				pace[i] = random.randf_range(-0.12, 0.12)
			if (at[i] as Vector2).y <= 0.0 and random.randi_range(0, 90) == 0:
				# Now and then a launch, far higher than a jump.
				rise[i] = 0.2 if random.randi_range(0, 4) == 0 else 0.11
			var next: Vector2 = at[i]
			next.x = clampf(next.x + float(pace[i]), -7.0, 7.0)
			next.y = maxf(0.0, next.y + float(rise[i]))
			rise[i] = float(rise[i]) - 0.005 if next.y > 0.0 else 0.0
			at[i] = next
		var newer: Dictionary = _state(tick, at[0], at[1])
		camera.call("follow", newer)
		for blend: float in [0.25, 1.0]:
			var seen: Array = _draw(camera, older, newer, blend)
			var was: Array = _afresh(camera, older, newer, blend)
			# How much worse than framed afresh, where that leaves less than
			# the margin or the picture's edge.
			worst = [maxf(worst[0], minf(was[0], BESIDE) - seen[0]),
					maxf(worst[1], seen[1] - maxf(was[1], 0.95)),
					maxf(worst[2], minf(was[2], -0.98) - seen[2])]
		older = newer
	t.ok(worst[0] <= 0.14, "beside them %.2f m less than the margin, at the most" % worst[0])
	t.ok(worst[1] <= 0.001, "a head %.2f higher in the picture than it may be" % worst[1])
	t.ok(worst[2] <= 0.001, "feet %.2f lower in the picture than framed afresh" % worst[2])


func _still(t: Check, camera: Camera3D) -> void:
	var older: Dictionary = _state(1000, Vector2(-1.2, 0.0), Vector2(1.2, 0.0))
	camera.call("follow", older)
	_draw(camera, older, older, 1.0)
	var was: float = camera.transform.origin.y
	var moved: float = 0.0
	for tick: int in range(1001, 1041):
		var up: float = 0.9 * sin((tick - 1000) * PI / 40.0)
		var newer: Dictionary = _state(tick, Vector2(-1.2, maxf(0.0, up)), Vector2(1.2, 0.0))
		camera.call("follow", newer)
		_draw(camera, older, newer, 1.0)
		moved = maxf(moved, absf(camera.transform.origin.y - was))
		older = newer
	t.ok(moved < 0.01, "an ordinary jump does not raise the camera: %.3f m" % moved)


# Up high for a while and down again: the camera rose and is on its way back.
static func _launch() -> Array:
	var states: Array = []
	for tick: int in 90:
		var up: float = maxf(0.0, 4.0 * sin(tick * PI / 60.0)) if tick < 60 else 0.0
		states.append(_state(2000 + tick, Vector2(-1.2, up), Vector2(1.2, 0.0)))
	return states


func _ticks(t: Check, camera: Camera3D) -> void:
	var states: Array = _launch()
	var seen: Array = []
	for draws: int in [1, 4]:
		camera.call("follow", _state(0, Vector2.ZERO, Vector2.ONE, 0, "opening"))
		var places: Array = []
		for i: int in range(1, states.size()):
			# As the view does: the older state and the newer, on every frame.
			for k: int in draws:
				camera.call("follow", states[i - 1])
				camera.call("follow", states[i])
				_draw(camera, states[i - 1], states[i], float(k + 1) / draws)
			places.append(camera.transform.origin)
		seen.append(places)
	var apart: float = 0.0
	for i: int in (seen[0] as Array).size():
		apart = maxf(apart, (seen[0][i] as Vector3).distance_to(seen[1][i]))
	t.ok(apart < 0.001, "drawn once a tick or four times, it moves alike: %.4f m" % apart)
	var last: Vector3 = camera.transform.origin
	# Back ten ticks and on again.
	for i: int in range(states.size() - 10, states.size()):
		camera.call("follow", states[i])
	_draw(camera, states[-2], states[-1], 1.0)
	t.ok(camera.transform.origin.distance_to(last) < 0.001, "and the same after a match gone back")
	# It is still coming down: a further tick moves it, one of a freeze does not.
	var on: Dictionary = states[-1].duplicate(true)
	on.tick = int(on.tick) + 1
	camera.call("follow", on)
	_draw(camera, states[-1], on, 1.0)
	t.ok(camera.transform.origin.distance_to(last) > 0.001, "it comes down after a launch")
	last = camera.transform.origin
	var held: Dictionary = states[-1].duplicate(true)
	held.tick = int(on.tick) + 1
	held.freeze = 5
	camera.call("follow", held)
	_draw(camera, on, held, 1.0)
	t.ok(camera.transform.origin.distance_to(last) < 0.001, "it does not ease in a freeze")


func _placed(t: Check, camera: Camera3D) -> void:
	var before: Dictionary = _state(3000, Vector2(2.0, 0.0), Vector2(7.0, 0.0))
	camera.call("follow", before)
	for case: Array in [["a round's start", _state(3001, Vector2(-0.9, 0.0), Vector2(0.9, 0.0), 0,
			"opening")], ["a reset", _state(3002, Vector2(-6.0, 0.0), Vector2(-4.2, 0.0))]]:
		var now: Dictionary = case[1]
		camera.call("follow", now)
		_draw(camera, now, now, 1.0)
		var at: Vector3 = camera.transform.origin
		var points: Array = _points(now)
		camera.place(points[0], points[1], 0.0, camera.get_viewport().get_visible_rect().size)
		t.ok(at.distance_to(camera.transform.origin) < 0.001, "%s: framed afresh" % case[0])


# The camera still raised by a launch, and then no movement to ease after: the
# end of a scene, and a practice reset, which starts the ticks over and may put
# both only a step from where they were.
func _raised_then(t: Check, camera: Camera3D) -> void:
	for name: String in ["a scene's end", "a practice reset"]:
		camera.call("follow", _state(0, Vector2.ZERO, Vector2.ONE, 0, "opening"))
		var before: Dictionary
		for tick: int in range(5000, 5040):
			before = _state(tick, Vector2(-1.2, minf(4.0, (tick - 5000) * 0.2)), Vector2(1.2, 3.0))
			camera.call("follow", before)
		var now: Dictionary = _state(0, Vector2(-0.9, 0.0), Vector2(0.9, 0.0))
		if name == "a scene's end":
			# Down in steps too small to count as a new placing, still raised.
			before = _state(5040, Vector2(-1.2, 2.5), Vector2(1.2, 1.5))
			camera.call("follow", before)
			before = _state(5041, Vector2(-1.2, 1.5), Vector2(1.2, 1.0))
			before.scene_left = 1
			camera.call("follow", before)
			now = _state(5042, Vector2(-0.9, 0.0), Vector2(0.9, 0.0))
		camera.call("follow", now)
		_draw(camera, now, now, 0.0)
		var at: Vector3 = camera.transform.origin
		var points: Array = _points(now)
		camera.place(points[0], points[1], 0.0, camera.get_viewport().get_visible_rect().size)
		t.ok(at.distance_to(camera.transform.origin) < 0.001, "%s: framed afresh" % name)
