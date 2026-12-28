# Kicks on the drawn body: the striking foot reaches the level the rules give
# called, no knee reaches the floor and the three heights look apart before
# they strike.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Kit := preload("res://tests/sim_kit.gd")
const LegIk := preload("res://view/leg_ik.gd")
const StandIn := preload("res://view/stand_in.gd")
const Units := preload("res://view/units.gd")

## Heights of the striking point by attack height, meters above the fighter's
## own floor.
const BANDS: Dictionary = {"high": [1.39, 1.46], "mid": [0.8, 1.2], "low": [0.0, 0.2]}
### A flying knee strikes at a standing chest.
const KNEE_STRIKE: Array = [1.2, 1.3]
## A knee lower than this would be touching.
const KNEE: float = 0.15

var k := Kit.new()
var _body := StandIn.new()


func run(t: Check) -> void:
	_body.build(float(k.rules.fighters[0].height) / Units.METER, Color.BLUE)
	var kicks: Array = k.rules.fighters[0].moves.values().filter(
			func(move: Dictionary) -> bool: return move.kind == "kick")
	t.equal(kicks.size(), 7, "every kick is measured")
	for move: Dictionary in kicks:
		_heights(t, move)
	_ducks(t)
	_leaps(t)
	_folds(t)
	_one_way(t)
	_clear_blade(t)
	_aimed(t)
	_readable(t)
	_body.free()


# Draws a tick of a move; time counts from the move's first tick as 0. An up
# attack is as high off the floor as the rules then have it.
func _draw(move: Dictionary, time: float) -> float:
	var fighter: Dictionary = k.fighter(0)
	fighter.action = "air" if move.direction == "air" else "attack"
	fighter.attack = move.name
	var tick: int = int(time) + 1
	var lifted: bool = move.direction == "up" and tick >= int(k.rules.combat.up_off_ground_from) \
			and tick <= int(move.start) + int(move.live) - 1
	fighter.y = int(k.rules.combat.up_height) if lifted else 0
	_body.pose(fighter, k.rules, time, time)
	_body.position.y = float(fighter.y) / Units.METER
	return _body.position.y


func _heights(t: Check, move: Dictionary) -> void:
	var lowest_knee: float = INF
	for half: int in int(move.total) * 2:
		var up: float = _draw(move, half * 0.5)
		lowest_knee = minf(lowest_knee, up + minf(_body.knee(0).y, _body.knee(1).y))
	var strikes: Array[float] = []
	for tick: int in range(int(move.start), int(move.start) + int(move.live)):
		var up: float = _draw(move, tick - 1)
		# A flying knee strikes with the knee, the rest with the foot.
		var point: Vector3 = _body.knee(1) if move.name == "Flying Knee" else _body.ankle(1)
		strikes.append(up + point.y)
		if move.direction == "down":
			var sit: float = _body.knee(0).y - _body._hips.position.y
			t.ok(sit > -0.02, "%s sits with its knee up at hip height, %.2f m from it" % [move.name, sit])
		if move.direction in ["down", "run"]:
			var hip: Vector3 = (_body._body.transform * _body._hips.transform
					* _body._thighs[1].transform).origin
			var reach: float = hip.distance_to(_body.ankle(1))
			t.ok(reach > 0.79, "%s sweeps with a straight leg, %.3f m hip to ankle" % [move.name, reach])
	var band: Array = KNEE_STRIKE if move.name == "Flying Knee" else BANDS[move.height]
	print("Kick %s (%s): strikes at %.2f to %.2f m, lowest knee %.2f m" % [move.name, move.height,
			strikes.min(), strikes.max(), lowest_knee])
	t.ok(strikes.min() >= band[0] and strikes.max() <= band[1],
			"%s strikes at %.2f to %.2f m" % [move.name, strikes.min(), strikes.max()])
	t.ok(lowest_knee > KNEE, "%s keeps both knees off the floor, %.2f m" % [move.name, lowest_knee])


# From the strike on, an extended sweeping leg only ever goes one way round, and
# a high kick does not come back the way it went.
func _one_way(t: Check) -> void:
	var move: Dictionary = k.rules.fighters[0].moves["Ankle Tap"]
	var last: float = INF
	var back: float = 0.0
	for half: int in range(int(move.start) * 2 - 6, int(move.total) * 2):
		_draw(move, half * 0.5)
		var foot: Vector3 = _body.ankle(1)
		var out := Vector2(foot.x, foot.z - 0.105)
		if out.length() > 0.5:
			back = maxf(back, out.angle() - last if last != INF else 0.0)
			last = out.angle()
	t.ok(back < 0.02, "the sweeping leg never travels back, %.3f rad" % back)
	for name: String in ["Heel", "Back Heel"]:
		move = k.rules.fighters[0].moves[name]
		var from: int = int(move.start) - 1 + int(move.live)
		_draw(move, from - int(move.live) - 3)
		var wound: Vector3 = _body.ankle(1)
		var nearest: float = INF
		for tick: int in range(from, int(move.total)):
			_draw(move, tick)
			nearest = minf(nearest, wound.distance_to(_body.ankle(1)))
		t.ok(nearest > 0.3, "%s does not come back through its wind-up, %.2f m" % [name, nearest])


# The sword stays off the floor and out of its owner all through the sweep.
func _clear_blade(t: Check) -> void:
	var move: Dictionary = k.rules.fighters[0].moves["Ankle Tap"]
	var lowest: float = INF
	var nearest: float = INF
	for half: int in int(move.total) * 2:
		_draw(move, half * 0.5)
		var sword: Transform3D = _body._body.transform * _body._sword.transform
		var hilt: Vector3 = sword * Vector3(0.1, 0.0, 0.0)
		var tip: Vector3 = sword * Vector3(0.1 + _body._blade.scale.x, 0.0, 0.0)
		lowest = minf(lowest, tip.y)
		var trunk: Transform3D = _body._body.transform * _body._hips.transform
		var spine: Transform3D = trunk * _body._spine.transform
		# Trunk and head, then each thigh and shin, with their thickness.
		var parts: Array = [[spine.origin, spine * Vector3(0.0, 0.75, 0.0), 0.15]]
		for i: int in 2:
			parts.append([trunk * _body._thighs[i].position, _body.knee(i), 0.08])
			parts.append([_body.knee(i), _body.ankle(i), 0.07])
		for part: Array in parts:
			var closest: PackedVector3Array = Geometry3D.get_closest_points_between_segments(
					hilt, tip, part[0], part[1])
			nearest = minf(nearest, closest[0].distance_to(closest[1]) - float(part[2]))
	t.ok(lowest > 0.05, "the sword stays above the floor, %.2f m" % lowest)
	t.ok(nearest > 0.0, "and outside its owner, %.2f m clear" % nearest)
	print("Sweep: blade no lower than %.2f m, %.2f m clear of its owner" % [lowest, nearest])


# At the top of a jump, what strikes in the air comes down toward an opponent
# standing on the floor.
func _aimed(t: Check) -> void:
	var up: float = float(k.rules.movement.jump_peak) / Units.METER
	var chest := Vector3(1.2, 1.22 - up, 0.0)
	for name: String in ["Air Kick", "Air Cut", "Air Drop"]:
		var move: Dictionary = k.rules.fighters[0].moves[name]
		var fighter: Dictionary = k.fighter(0)
		fighter.action = "air"
		fighter.attack = name
		var time: float = float(move.start) - 1.0 + float(move.live) - 0.5
		var tips: Array[float] = []
		for target: Vector3 in [Vector3.INF, chest]:
			_body.pose(fighter, k.rules, 12.0, time, {"chest": target})
			var tip: float = _body.ankle(1).y if name == "Air Kick" \
					else (_body._body.transform * _body._sword.transform
					* Vector3(1.0, 0.0, 0.0)).y
			tips.append(tip + up)
		print("Aimed %s: %.2f m above the floor, %.2f m unaimed" % [name, tips[1], tips[0]])
		t.ok(tips[1] < tips[0] - 0.3, "%s comes down toward the chest" % name)
		t.ok(tips[1] < 1.85, "%s is down at head height or lower, %.2f m" % [name, tips[1]])


# A leg folding from straight to as short as it goes turns neither bone about
# itself: no axis of either jumps between two small steps.
func _folds(t: Check) -> void:
	var thigh: Node3D = _body._thighs[1]
	var shin: Node3D = _body._shins[1]
	var upper: float = -shin.position.y
	var lower: float = -_body._feet[1].position.y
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


# A flying knee reads as a leap and not a kneel: the striking knee above the
# hips, the other leg long beneath and its toes pointing down.
func _leaps(t: Check) -> void:
	var move: Dictionary = k.rules.fighters[0].moves["Flying Knee"]
	_draw(move, float(move.start) - 1.0)
	var hips: Vector3 = _body._body.transform * _body._hips.position
	var socket: Vector3 = _body._body.transform * _body._hips.transform * _body._thighs[0].position
	var toes: Vector3 = (_body._body.transform * _body._hips.transform * _body._thighs[0].transform
			* _body._shins[0].transform * _body._feet[0].transform).basis.x
	t.ok(_body.knee(1).y > hips.y + 0.05, "the knee is driven above the hips")
	t.ok(socket.distance_to(_body.ankle(0)) > 0.72 and toes.y < -0.6, "the other leg hangs long")


# While the rules count a low kick as ducking, its drawn head is well
# under where high attacks are aimed.
func _ducks(t: Check) -> void:
	for name: String in ["Ankle Tap", "Slide"]:
		var move: Dictionary = k.rules.fighters[0].moves[name]
		var top: float = 0.0
		for tick: int in range(int(k.rules.combat.low_profile_from),
				int(move.start) + int(move.live)):
			_draw(move, tick - 1)
			for part: Node in _body._spine.get_children():
				var mesh: Mesh = (part as MeshInstance3D).mesh
				if mesh is SphereMesh:
					var head: Transform3D = _body._body.transform * _body._hips.transform \
							* _body._spine.transform * (part as Node3D).transform
					top = maxf(top, head.origin.y + (mesh as SphereMesh).radius)
		print("Kick %s: head no higher than %.2f m while ducking" % [name, top])
		t.ok(top < 1.3, "%s gets under a high cut, head at %.2f m" % [name, top])


# Halfway to the hit, before the leg is out, the outlines already differ.
func _readable(t: Check) -> void:
	var seen: Dictionary = {}
	for name: String in ["Heel", "Gate Kick", "Ankle Tap"]:
		var move: Dictionary = k.rules.fighters[0].moves[name]
		_draw(move, float(move.start) * 0.6)
		var head: Vector3 = _body._hips.transform * _body._spine.transform * Vector3(0.0, 0.7, 0.0)
		seen[name] = {"knee": _body.knee(1).y, "foot": _body.ankle(1).y, "hip": _body._hips.position.y,
				"head": head}
	t.ok(seen["Heel"].head.x < seen["Gate Kick"].head.x - 0.2, "a high kick leans away, a mid one does not")
	t.ok(seen["Heel"].foot > seen["Gate Kick"].foot + 0.2, "a high kick chambers the foot higher")
	t.ok(seen["Gate Kick"].knee > 1.0, "a mid kick brings the knee up to the chest")
	t.ok(seen["Ankle Tap"].hip < seen["Gate Kick"].hip - 0.3
			and seen["Ankle Tap"].foot < 0.2, "a low kick sits down with its leg along the floor")
