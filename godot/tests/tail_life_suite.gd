# The life of the staff fighter's tail: how much it moves while he stands, what
# leaves it alone, how it shows his state and answers his body. No art is needed.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Loader := preload("res://data/loader.gd")
const Match := preload("res://sim/match.gd")
const Bodies := preload("res://view/bodies.gd")
const ShihouModel := preload("res://tests/shihou_model_suite.gd")
const Rig := preload("res://view/model/rig.gd")
const Life := preload("res://view/monkey/tail_life.gd")
const SceneView := preload("res://view/energy/scene_view.gd")
const Tail := preload("res://view/monkey/tail.gd")
const ModelTail := preload("res://view/monkey/model_tail.gd")

const LENGTH: float = 1.1
const THICK: float = 0.045
## The pose's three numbers and the root's height in the actions he stands in.
const POSES: Dictionary = {"idle": [Vector3(-0.3, 0.3, 1.7), 0.85],
		"step": [Vector3(-0.3, 0.3, 1.7), 0.85], "guard": [Vector3(-0.5, 0.0, 1.2), 0.82],
		"duck": [Vector3(0.0, 0.8, 0.8), 0.55]}


func run(t: Check) -> void:
	_amounts(t)
	_floor(t)
	_left_alone(t)
	_on_staff(t)
	_state(t)
	_answer(t)
	await _still(t)


static func _fighter(action: String, more: Dictionary = {}) -> Dictionary:
	var fighter := {"action": action, "attack": "", "attack_tick": 0, "health": 1000,
			"energy": 100, "y": 0}
	fighter.merge(more, true)
	return fighter


static func _hips(height: float) -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(0.0, height, 0.0))


static func _points(life: Life, pose: Array) -> Array[Vector3]:
	return Tail.points(Vector3(0.0, pose[1], 0.0), Basis.IDENTITY, pose[0], LENGTH, 48,
			0.0, THICK, null, life)


# Per tick, the slope to the tail's middle in degrees, the tip's height and the
# furthest any point went since the tick before.
static func _watch(action: String, ticks: int, player: int = 0,
		more: Dictionary = {}) -> Array[Vector3]:
	var life := Life.new()
	life.player = player
	var seen: Array[Vector3] = []
	var past: Array[Vector3] = []
	for tick: int in ticks:
		life.see(_fighter(action, more), float(tick), {}, Transform3D.IDENTITY,
				_hips(0.8))
		var points: Array[Vector3] = _points(life, POSES[action])
		var middle: Vector3 = points[24] - points[0]
		var step: float = 0.0
		for k: int in past.size():
			step = maxf(step, points[k].distance_to(past[k]))
		past = points
		seen.append(Vector3(rad_to_deg(atan2(middle.y, -middle.x)), points[48].y, step))
	return seen


static func _spread(seen: Array[Vector3], from: int, to: int, axis: int) -> float:
	var low: float = INF
	var high: float = -INF
	for i: int in range(from, to):
		low = minf(low, seen[i][axis])
		high = maxf(high, seen[i][axis])
	return high - low


func _amounts(t: Check) -> void:
	for action: String in POSES:
		# Twenty seconds of each.
		var seen: Array[Vector3] = _watch(action, 1200)
		t.ok(_spread(seen, 0, 1200, 0) >= 28.0, "%s: the slope goes from low to high: %.0f deg"
				% [action, _spread(seen, 0, 1200, 0)])
		t.ok(_spread(seen, 0, 1200, 1) >= 0.25, "%s: the tip goes up and down: %.2f m"
				% [action, _spread(seen, 0, 1200, 1)])
		var least: float = INF
		for from: int in range(0, 1200 - 420, 30):
			least = minf(least, _spread(seen, from, from + 420, 0))
		t.ok(least >= 18.0, "%s: high and low within seven seconds: %.0f deg" % [action, least])
		var alike: float = INF
		for a: int in 10:
			for b: int in range(a + 1, 10):
				var apart: float = 0.0
				for i: int in 120:
					apart = maxf(apart, absf(seen[a * 120 + i].x - seen[b * 120 + i].x))
				alike = minf(alike, apart)
		t.ok(alike >= 4.0, "%s: no two seconds alike: %.1f deg" % [action, alike])
		var most: float = 0.0
		for at: Vector3 in seen:
			most = maxf(most, at.z)
		t.ok(most < 0.08, "%s: it never snaps: %.3f m a tick" % [action, most])
	var first: Array[Vector3] = _watch("idle", 600)
	var second: Array[Vector3] = _watch("idle", 600, 1)
	t.ok(first == _watch("idle", 600), "the same ticks give the same wave")
	t.ok(first != second, "two of him are not in step")


func _floor(t: Check) -> void:
	for player: int in 2:
		var life := Life.new()
		life.player = player
		var low: float = INF
		for tick: int in 1200:
			life.see(_fighter("duck", {"health": 1000 if tick < 600 else 100}), float(tick), {},
					Transform3D.IDENTITY, _hips(0.4))
			for at: Vector3 in _points(life, [Vector3(0.0, 0.8, 0.8), 0.35]):
				low = minf(low, at.y)
		t.ok(low >= THICK - 0.001, "crouched low it stays off the floor: %.3f" % low)


func _left_alone(t: Check) -> void:
	var posed := Vector2(0.4, -0.2)
	var stone := Life.new()
	t.ok(stone.bend(0.7, posed) == posed, "a tail nobody is seen with is as posed: stone")
	var scene := Life.new()
	var lying := Life.new()
	var low: float = 0.0
	var high: float = 0.0
	for tick: int in 300:
		scene.see(SceneView.idle(_fighter("run")), float(tick), {}, Transform3D.IDENTITY,
				_hips(1.0))
		lying.see(_fighter("lie"), float(tick), {}, Transform3D.IDENTITY, _hips(1.0))
		for along: float in [0.1, 0.5, 1.0]:
			t.ok(scene.bend(along, posed).distance_to(posed) < 0.0001, "nothing in a scene")
		low = maxf(low, lying.bend(0.5, posed).distance_to(posed))
		high = maxf(high, lying.bend(1.0, posed).x - posed.x)
	t.ok(low < 0.0001, "lying, all but the tip is as posed")
	t.ok(high > 0.2, "lying, the tip still stirs")
	stone.see(_fighter("idle"), 1.0, {}, Transform3D.IDENTITY, _hips(1.0))
	stone.reset()
	t.ok(stone.bend(0.7, posed) == posed, "forgotten, it is as posed again")


func _state(t: Check) -> void:
	var plain: Vector2 = _mean(_watch("idle", 1200))
	var full: Vector2 = _mean(_watch("idle", 1200, 0, {"energy": 300}))
	t.ok(full.y > plain.y + 0.02, "a full bar lifts it: %.2f over %.2f" % [full.y, plain.y])
	var life := Life.new()
	var heights := Vector2.ZERO
	for tick: int in 1800:
		life.see(_fighter("idle", {"health": 1000 if tick < 600 else 200}), float(tick), {},
				Transform3D.IDENTITY, _hips(1.0))
		var tip: float = _points(life, POSES.idle)[48].y
		if tick < 600:
			heights.x += tip / 600.0
		else:
			heights.y += tip / 1200.0
	t.ok(heights.y < heights.x - 0.05, "nearly beaten it hangs lower: %.2f under %.2f"
			% [heights.y, heights.x])


static func _mean(seen: Array[Vector3]) -> Vector2:
	var sum := Vector2.ZERO
	for at: Vector3 in seen:
		sum += Vector2(at.x, at.y) / seen.size()
	return sum


# The tail's end and middle from its root after running for a while at this many
# meters a tick, forward or back.
static func _run_at(speed: float) -> Array[Vector3]:
	var life := Life.new()
	var body := Transform3D.IDENTITY
	for tick: int in 90:
		body.origin.x += speed
		life.see(_fighter("run"), float(tick), {}, body, _hips(0.8))
	var points: Array[Vector3] = _points(life, POSES.idle)
	return [points[24] - points[0], points[48] - points[0]]


func _answer(t: Check) -> void:
	var on: Array[Vector3] = _run_at(0.087)
	var away: Array[Vector3] = _run_at(-0.057)
	t.ok(on[1].x < -0.7, "running on, it is stretched out behind: %.2f" % on[1].x)
	t.ok(away[1].x > on[1].x + 0.5 and away[0].y > on[0].y + 0.2,
			"running away, it is curled up over his back: %s for %s" % [away[1], on[1]])
	# A sway of the hips where he stands ripples it and no more.
	var life := Life.new()
	var most: float = 0.0
	for tick: int in 600:
		var round_to: float = TAU * tick / 28.0
		life.answer.see(_fighter("idle"), float(tick), Transform3D.IDENTITY,
				Vector3(0.065 * sin(round_to), 0.8 + 0.03 * sin(2.0 * round_to), 0.0))
		if tick > 200:
			most = maxf(most, absf(life.answer.at(1.0).x))
	t.ok(rad_to_deg(most) < 8.0, "a bounce only ripples it: %.1f deg" % rad_to_deg(most))


# Up on his staff it hangs, and swings most at its lower end.
func _on_staff(t: Check) -> void:
	var life := Life.new()
	var highest: float = -INF
	var low := Vector3(INF, INF, INF)
	var high := Vector3(-INF, -INF, -INF)
	var least := Vector3(INF, INF, INF)
	var most := Vector3(-INF, -INF, -INF)
	for tick: int in 1200:
		life.see(_fighter("perch", {"perch": tick + 1}), float(tick), {}, Transform3D.IDENTITY,
				_hips(1.0))
		var points: Array[Vector3] = Tail.points(Vector3(0.0, 2.0, 0.0), Basis.IDENTITY,
				Vector3(-1.25, 0.0, 1.0), LENGTH, 48, 0.0, THICK, null, life)
		for k: int in range(4, 49):
			highest = maxf(highest, points[k].y - points[0].y)
		low = low.min(points[16])
		high = high.max(points[16])
		least = least.min(points[48])
		most = most.max(points[48])
	t.ok(highest < -0.02, "on the staff it stays under his hips: %.2f" % highest)
	t.ok((most - least).length() > 2.0 * (high - low).length(),
			"its lower end moves most: %.2f against %.2f"
			% [(most - least).length(), (high - low).length()])


# A blow holds the match: the view's tick stops and nothing posed changes.
func _still(t: Check) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var rules: Dictionary = Loader.load_rules(["shihou", "itsuki"] as Array[String]).rules
	var fighter: Dictionary = Match.new_state(rules).fighters[0]
	var stand: Node3D = Bodies.make("Shihou", 1.55, 0)
	var holder := Node3D.new()
	var inner := Node3D.new()
	var model := ShihouModel.new()
	var skeleton: Skeleton3D = model._skeleton()
	tree.root.add_child(holder)
	holder.add_child(inner)
	inner.add_child(skeleton)
	await tree.process_frame
	var tail := ModelTail.new(Rig.new(skeleton, 1.0))
	stand.call("pose", fighter, rules, 1.0, 0.0, {})
	var joints: Dictionary = stand.call("joints")
	for tick: int in 40:
		tail.seen(joints, fighter, float(tick), {}, Transform3D.IDENTITY)
		tail.settle(joints, 1.0 / 60.0, 0.0)
	var held: Array[Vector3] = tail.points.duplicate()
	var bone: Vector3 = tail.rig.at("Tail16")
	for picture: int in 30:
		tail.settle(joints, 1.0 / 60.0, 0.0)
	t.ok(tail.points == held and tail.rig.at("Tail16").distance_to(bone) < 0.0001,
			"held by a blow, the tail stands still")
	for tick: int in range(40, 100):
		tail.seen(joints, fighter, float(tick), {}, Transform3D.IDENTITY)
		tail.settle(joints, 1.0 / 60.0, 0.0)
	t.ok(tail.points[16].distance_to(held[16]) > 0.02, "and moves on after it")
	holder.free()
	stand.free()
