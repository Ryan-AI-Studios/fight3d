# The front hand does not snap round on the staff through the heavy drops: its
# largest turn in one tick, the staff's own swing taken out. Needs the art.
extends RefCounted

const Tool := preload("res://tests/make_arm_turns.gd")
const TickClock := preload("res://tests/tick_clock.gd")
const Strike := preload("res://tests/strike_kit.gd")
const MatchView := preload("res://view/match_view.gd")
const Art := preload("res://view/model/art.gd")

## In degrees: for each strike the larger of what it did before the heavy drops
## were wound behind the crown and what it does now, rounded up.
## Root and Branch by name: its long grip, as posed, turns 72.5 at tick 8.
const MOST: Dictionary = {"Felled Tree": 100.0, "Mountain Fall": 38.0,
		"Five Finger Mountain": 39.0, "Root and Branch": 73.0, "Air Smash": 55.0,
		"Double Drop": 54.0}


func run(t: RefCounted) -> void:
	if Art.manifest("shihou").is_empty():
		t.skip("art", "no art here, so no hand to watch")
		return
	var models: bool = MatchView.models
	MatchView.models = true
	var strike := Strike.new(["shihou", "itsuki"])
	var view := MatchView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	view.build(strike.k.rules)
	view._clock = TickClock.new()
	for name: String in MOST:
		var worst: Vector2 = _worst(view, Tool._ticks(strike, name))
		t.ok(worst.x <= float(MOST[name]), "%s: the front hand turns %.1f degrees at tick %d, %.0f at most"
				% [name, worst.x, int(worst.y), MOST[name]])
	view.queue_free()
	MatchView.models = models


# The largest turn from one tick to the next and the attack tick it ends on.
static func _worst(view: Node, draws: Array) -> Vector2:
	var model: Node3D = view.model(0)
	model.reset()
	view.draw_between(draws[0][0], draws[0][0], 1.0)
	var was: Array = _read(model)
	var worst := Vector2.ZERO
	for draw: Array in draws:
		view.draw_between(draw[0], draw[1], 1.0)
		if not draw[3]:
			continue
		var now: Array = _read(model)
		var swung := Basis(Quaternion(was[1], now[1])) * (was[0] as Basis)
		var turn: Quaternion = ((now[0] as Basis) * swung.inverse()).get_rotation_quaternion().normalized()
		var by: float = rad_to_deg(2.0 * acos(minf(absf(turn.w), 1.0)))
		if by > worst.x:
			worst = Vector2(by, float(draw[2]))
		was = now
	return worst


# The front hand's turn and the way the staff runs.
static func _read(model: Node3D) -> Array:
	var skeleton: Skeleton3D = model.skeleton
	var hand: Basis = (skeleton.global_transform * skeleton.get_bone_global_pose(
			skeleton.find_bone("LeftHand"))).basis.orthonormalized()
	var box: AABB = model.staff.mesh.get_aabb()
	var along := Vector3.ZERO
	along[box.get_longest_axis_index()] = 1.0
	return [hand, (model.staff.global_transform.basis * along).normalized()]
