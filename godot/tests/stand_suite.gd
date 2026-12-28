# The stand-in bodies: nothing sinks into the floor in a reaction, and the body
# and the attack each follow their own tick.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Kit := preload("res://tests/sim_kit.gd")
const StandIn := preload("res://view/stand_in.gd")
const BodyPose := preload("res://view/body_pose.gd")
const MatchView := preload("res://view/match_view.gd")
const Units := preload("res://view/units.gd")

## How far under the floor a part may reach, in meters.
const SINK: float = 0.05
## The highest a rolling body may reach.
const LOW: float = 0.7

var k := Kit.new()


func run(t: Check) -> void:
	_floor(t)
	_two_times(t)


func _floor(t: Check) -> void:
	var height: float = float(k.rules.fighters[0].height) / Units.METER
	var body := StandIn.new()
	body.build(height, Color.BLUE)
	var combat: Dictionary = k.rules.combat
	var lengths: Dictionary = {"stagger": 40, "blockstun": 30, "launched": 60,
			"fall": combat.fall_ticks, "lie": combat.lie_ticks, "roll": combat.roll_ticks,
			"rise": combat.rise_ticks}
	var fighter: Dictionary = k.fighter(0)
	for action: String in lengths:
		fighter.action = action
		var lowest: float = INF
		var highest: float = -INF
		# Both ways of rolling, and every half tick.
		for side: int in [-1, 1]:
			fighter.vz = side * 100
			for half: int in int(lengths[action]) * 2 + 1:
				body.pose(fighter, k.rules, half * 0.5, 0.0)
				var span: Vector2 = _span(body, Transform3D.IDENTITY)
				lowest = minf(lowest, span.x)
				highest = maxf(highest, span.y)
		t.ok(lowest > -SINK, "%s stays above the floor, lowest %.3f" % [action, lowest])
		if action == "roll":
			t.ok(highest < LOW, "a roll stays low, highest %.3f" % highest)
	body.free()


# The lowest and highest points of every mesh under a node.
func _span(node: Node3D, at: Transform3D) -> Vector2:
	var span := Vector2(INF, -INF)
	for child: Node in node.get_children():
		var part := child as Node3D
		var here: Transform3D = at * part.transform
		var found: Vector2 = _span(part, here)
		var mesh: Mesh = (part as MeshInstance3D).mesh if part is MeshInstance3D else null
		if mesh is BoxMesh:
			var half: Vector3 = (mesh as BoxMesh).size * 0.5
			var reach: float = absf(here.basis.x.y) * half.x + absf(here.basis.y.y) * half.y \
					+ absf(here.basis.z.y) * half.z
			found = _wider(found, here.origin.y, reach)
		elif mesh is SphereMesh:
			found = _wider(found, here.origin.y, (mesh as SphereMesh).radius)
		elif mesh != null:
			var round_ends: bool = mesh is CapsuleMesh
			var radius: float = (mesh as CapsuleMesh).radius if round_ends \
					else (mesh as CylinderMesh).top_radius
			var half_axis: float = (mesh as CapsuleMesh).height * 0.5 - radius if round_ends \
					else (mesh as CylinderMesh).height * 0.5
			var axis: Vector3 = here.basis.y
			var lean: float = 1.0 if round_ends \
					else sqrt(maxf(1.0 - pow(axis.normalized().y, 2.0), 0.0))
			found = _wider(found, here.origin.y, absf(axis.y) * half_axis + radius * lean)
		span = Vector2(minf(span.x, found.x), maxf(span.y, found.y))
	return span


static func _wider(span: Vector2, middle: float, reach: float) -> Vector2:
	return Vector2(minf(span.x, middle - reach), maxf(span.y, middle + reach))


# An air attack that has finished in mid jump leaves the legs to the jump.
func _two_times(t: Check) -> void:
	var view := MatchView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	view.build(k.rules)
	var state: Dictionary = k.state.duplicate(true)
	var fighter: Dictionary = state.fighters[0]
	var moves: Dictionary = k.rules.fighters[0].moves
	for move: Dictionary in moves.values():
		if move.direction == "air":
			fighter.attack = move.name
	fighter.action = "air"
	fighter.action_tick = 30
	fighter.attack_tick = int(moves[fighter.attack].total) + 1
	view.draw_between(state, state, 0.0)
	var wanted: Vector2 = BodyPose.of("air", 29.0, k.rules, 1.75).legs[0]
	var thigh: Node3D = view._bodies[0].get("_thighs")[0]
	t.ok(is_equal_approx(thigh.rotation.z, wanted.x), "the legs are at the jump's own tick")
	view.free()
