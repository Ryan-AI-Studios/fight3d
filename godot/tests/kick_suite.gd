# Kicks on the drawn body: the striking foot reaches the level the rules give
# called, no knee reaches the floor and the three heights look apart before
# they strike.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Kit := preload("res://tests/sim_kit.gd")
const StandIn := preload("res://view/stand_in.gd")
const Units := preload("res://view/units.gd")

## Heights of the striking point by attack height, meters above the fighter's
## own floor.
const BANDS: Dictionary = {"high": [1.39, 1.46], "mid": [0.85, 1.2], "low": [0.0, 0.2]}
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
	_aimed(t)
	_readable(t)
	_body.free()


# Draws a tick of a move; time counts from the move's first tick as 0. An up
# attack is as high off the floor as the rules then have it.
func _draw(move: Dictionary, time: float) -> float:
	var fighter: Dictionary = k.fighter(0)
	fighter.action = "air" if move.direction == "air" else "attack"
	fighter.attack = move.name
	_body.pose(fighter, k.rules, time, time)
	var tick: int = int(time) + 1
	var lifted: bool = move.direction == "up" and tick >= int(k.rules.combat.up_off_ground_from) \
			and tick <= int(move.start) + int(move.live) - 1
	_body.position.y = float(k.rules.combat.up_height) / Units.METER if lifted else 0.0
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
		var time: float = float(move.start) - 1.0 + float(move.live) * 0.5
		var tips: Array[float] = []
		for target: Vector3 in [Vector3.INF, chest]:
			_body.pose(fighter, k.rules, 12.0, time, {"chest": target})
			var tip: float = _body.ankle(1).y if name == "Air Kick" \
					else (_body._body.transform * _body._sword.transform
					* Vector3(1.0, 0.0, 0.0)).y
			tips.append(tip + up)
		print("Aimed %s: %.2f m above the floor, %.2f m unaimed" % [name, tips[1], tips[0]])
		t.ok(tips[1] < tips[0] - 0.3, "%s comes down toward the chest" % name)
		t.ok(tips[1] < 1.75, "%s is no higher than a standing head, %.2f m" % [name, tips[1]])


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
