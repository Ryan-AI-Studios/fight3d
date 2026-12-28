# The stand-in bodies: nothing sinks into the floor in a reaction, and the body
# and the attack each follow their own tick.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Kit := preload("res://tests/sim_kit.gd")
const LegIk := preload("res://view/leg_ik.gd")
const StandIn := preload("res://view/stand_in.gd")
const BodyPose := preload("res://view/body_pose.gd")
const MatchView := preload("res://view/match_view.gd")
const AttackPose := preload("res://view/attack_pose.gd")
const Mix := preload("res://view/pose_mix.gd")
const Units := preload("res://view/units.gd")
const Shapes := preload("res://view/shapes.gd")

## How far under the floor a part may reach, in meters.
const SINK: float = 0.05
## The highest a rolling body may reach.
const LOW: float = 0.7
## The most a blade may turn in one tick of an attack, in degrees.
const TURN: float = 75.0

var k := Kit.new()


func run(t: Check) -> void:
	_floor(t)
	_two_times(t)
	_moves(t)
	_folds(t)
	_blade(t)
	_arms(t)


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


# No part of the body or the sword goes under the floor in any attack.
func _moves(t: Check) -> void:
	var body := StandIn.new()
	body.build(float(k.rules.fighters[0].height) / Units.METER, Color.BLUE)
	var fighter: Dictionary = k.fighter(0)
	for move: Dictionary in k.rules.fighters[0].moves.values():
		var lowest: float = INF
		var at: float = 0.0
		fighter.action = "attack"
		fighter.attack = move.name
		var turn: float = 0.0
		var before: Vector3 = Vector3.ZERO
		var facing: float = 0.0
		var neck: float = 0.0
		for half: int in int(move.total) * 2 + 1:
			body.pose(fighter, k.rules, half * 0.5, half * 0.5)
			neck = maxf(neck, absf(angle_difference(facing, body._head.rotation.y)) if half > 0 else 0.0)
			facing = body._head.rotation.y
			# The blade as drawn, a whole tick apart, after any lifting.
			if half % 2 == 0:
				if before != Vector3.ZERO:
					turn = maxf(turn, rad_to_deg(before.angle_to(body.blade_direction())))
				before = body.blade_direction()
			# An up attack is as far off the floor as the rules then have it.
			var time: float = half * 0.5
			var up: bool = move.direction == "up" and time >= int(k.rules.combat.up_off_ground_from) \
					and time <= int(move.start) + int(move.live) - 1
			var low: float = _span(body, Transform3D.IDENTITY).x \
					+ (float(k.rules.combat.up_height) / Units.METER if up else 0.0)
			if low < lowest:
				lowest = low
				at = half * 0.5
		t.ok(lowest > -SINK, "%s stays above the floor, lowest %.3f at %.1f" % [move.name, lowest, at])
		t.ok(neck < 0.8, "%s: the head turns %.2f rad in half a tick" % [move.name, neck])
		t.ok(turn < TURN, "%s: the drawn blade turns %.0f degrees in a tick" % [move.name, turn])
	body.free()


# A leg folding from straight to as short as it goes turns neither bone about
# itself: no axis of either jumps between two small steps.
func _folds(t: Check) -> void:
	var body := StandIn.new()
	body.build(1.75, Color.BLUE)
	var thigh: Node3D = body._thighs[1]
	var shin: Node3D = body._shins[1]
	var upper: float = -shin.position.y
	var lower: float = -body._feet[1].position.y
	var pole := Vector3(1.0, 0.0, 0.0)
	var last: Array = []
	var worst: float = 0.0
	for i: int in 201:
		var span: float = lerpf(upper + lower, absf(upper - lower), i / 200.0)
		LegIk.solve(thigh, shin, thigh.position + Vector3(0.3, -1.0, 0.1).normalized() * span, pole)
		var whole: Basis = thigh.basis * shin.basis
		var axes: Array = [thigh.basis.x, thigh.basis.z, whole.x, whole.z]
		for n: int in last.size():
			worst = maxf(worst, (axes[n] as Vector3).angle_to(last[n]))
		last = axes
	t.ok(worst < 0.5, "neither bone of a folding leg jumps round, %.2f rad in a step" % worst)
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
					else maxf((mesh as CylinderMesh).top_radius, (mesh as CylinderMesh).bottom_radius)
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
	fighter.action_tick = 13
	# In the air, so the floor does not move the legs.
	fighter.y = 8000
	fighter.attack_tick = int(moves[fighter.attack].total) + 1
	view.draw_between(state, state, 0.0)
	var wanted: Vector2 = BodyPose.of("air", 12.0, k.rules, 1.75).legs[0]
	var thigh: Node3D = view._bodies[0].get("_thighs")[0]
	t.ok(is_equal_approx(thigh.rotation.z, wanted.x), "the legs are at the jump's own tick")
	view.free()


# The blade turns through an arc at its full length and never whips round.
func _blade(t: Check) -> void:
	var moves: Dictionary = k.rules.fighters[0].moves
	for move: Dictionary in moves.values():
		var short: float = INF
		var long: float = -INF
		var turn: float = 0.0
		var measured: int = 0
		for quarter: int in int(move.total) * 4 + 1:
			var now: Vector3 = AttackPose.at(move, quarter * 0.25, 1.75).blade
			var next: Vector3 = AttackPose.at(move,
					minf(quarter * 0.25 + 1.0, float(move.total)), 1.75).blade
			measured += 1
			short = minf(short, now.length())
			long = maxf(long, now.length())
			turn = maxf(turn, rad_to_deg(now.angle_to(next)))
		t.ok(measured > 0 and short > 0.95 and long < 1.05 and turn < TURN,
				"%s: blade %.2f to %.2f long, %.0f degrees a tick" % [move.name, short, long, turn])
	var lowest: float = INF
	# The wind-up only: the swing leaves it four ticks before the move's start.
	for tick: int in int(moves["Rising Moon"].start) - 4:
		var pose: Dictionary = AttackPose.at(moves["Rising Moon"], tick, 1.75)
		lowest = minf(lowest, pose.hand.y + pose.blade.y * (0.1 + float(pose.length)))
	t.ok(lowest > -SINK, "the rising wind-up keeps the point off the floor, %.3f" % lowest)
	var opposite: Dictionary = AttackPose.guard(1.75)
	var other: Dictionary = AttackPose.guard(1.75)
	for axis: Vector3 in [Vector3.RIGHT, Vector3.UP, Vector3.BACK]:
		opposite.blade = axis
		other.blade = -axis
		var middle: Vector3 = Mix.blend(opposite, other, 0.5).blade
		t.ok(is_equal_approx(middle.length(), 1.0) and absf(middle.dot(axis)) < 0.01,
				"opposite blades turn by way of a side: %s" % middle)
	# No kick today reaches far enough to show a sword scaled to it.
	var kick: Dictionary = moves["Back Heel"].duplicate()
	kick.reach = 30000
	t.equal(AttackPose.at(kick, float(kick.start), 1.75).length, AttackPose.BLADE,
			"a kick does not lengthen the sword")


func _arms(t: Check) -> void:
	var tube := MeshInstance3D.new()
	for gap: Vector3 in [Vector3.ZERO, Vector3(0.0, 0.00001, 0.0), Vector3(0.004, 0.0, 0.0)]:
		Shapes.stretch(tube, Vector3.ONE, Vector3.ONE + gap)
		var basis: Basis = tube.transform.basis
		t.ok(is_equal_approx(basis.x.length(), 1.0) and is_equal_approx(basis.z.length(), 1.0)
				and basis.y.length() > 0.009, "an arm with no span keeps its shape: %s" % gap)
	tube.free()
