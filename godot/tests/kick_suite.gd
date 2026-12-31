# Kicks on the drawn body: the striking foot reaches the level the rules give
# called, no knee reaches the floor and the three heights look apart before
# they strike.
extends RefCounted

const CloseKnees := preload("res://tests/kick_close_checks.gd")
const AttackPose := preload("res://view/attack_pose.gd")
const Check := preload("res://tests/check.gd")
const Kit := preload("res://tests/sim_kit.gd")
const MatchView := preload("res://view/match_view.gd")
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
			func(move: Dictionary) -> bool: return move.kind == "kick" and not move.has("close"))
	t.equal(kicks.size(), 7, "every kick from afar is measured")
	CloseKnees.run(t, KNEE)
	for move: Dictionary in kicks:
		_heights(t, move)
	_ducks(t)
	_leaps(t)
	_driven(t)
	_to_the_chest(t)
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
		var foot: Vector3 = _body.ankle(1) - _socket(1)
		var out := Vector2(foot.x, foot.z)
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


# The sword stays off the floor and out of its owner all through the kicks that move it most.
func _clear_blade(t: Check) -> void:
	for name: String in ["Ankle Tap", "Flying Knee", "Air Kick"]:
		_clear_of(t, name)


func _clear_of(t: Check, name: String) -> void:
	var move: Dictionary = k.rules.fighters[0].moves[name]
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
	t.ok(lowest > 0.05, "%s: the sword stays above the floor, %.2f m" % [name, lowest])
	t.ok(nearest > 0.03, "and outside its owner, %.2f m clear" % nearest)
	print("%s: blade no lower than %.2f m, %.2f m clear of its owner" % [name, lowest, nearest])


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


# A sweep is a turn of the pelvis: it goes a long way round between the chamber
# and the finish, is well ahead of the leg early on, and the sitting foot only
# pivots where it is.
func _driven(t: Check) -> void:
	var move: Dictionary = k.rules.fighters[0].moves["Ankle Tap"]
	var start: float = float(move.start) - 1.0
	var wound: float = maxf(start - 5.0, floorf(start * 0.5))
	var end: float = start + float(move.live)
	var turns: Array[float] = []
	var legs: Array[float] = []
	for time: float in [wound, wound + 1.5, end]:
		_draw(move, time)
		var front: Vector3 = (_body._body.transform * _body._hips.transform).basis.x
		turns.append(atan2(-front.z, front.x))
		var out: Vector3 = _body.ankle(1) - _socket(1)
		legs.append(atan2(out.z, out.x))
	var turned: float = rad_to_deg(turns[2] - turns[0])
	t.ok(turned >= 60.0 and turned <= 90.0, "the pelvis goes %.0f degrees round" % turned)
	var hips_part: float = (turns[1] - turns[0]) / (turns[2] - turns[0])
	var leg_part: float = (legs[0] - legs[1]) / (legs[0] - legs[2])
	t.ok(hips_part > leg_part + 0.15, "the pelvis is ahead: %.2f of its way, the leg %.2f"
			% [hips_part, leg_part])
	var balls: Array[Vector3] = []
	var strayed: float = 0.0
	for half: int in range(int(wound * 2.0), int(end * 2.0) + 1):
		_draw(move, half * 0.5)
		var foot: Transform3D = (_body._body.transform * _body._hips.transform
				* _body._thighs[0].transform * _body._shins[0].transform * _body._feet[0].transform)
		balls.append(foot * Vector3(0.11, 0.0, 0.0))
		strayed = maxf(strayed, balls.back().distance_to(balls[0]))
	# Arms are drawn as long as it takes, so the hands must stay within reach.
	var longest: float = 0.0
	var worst: String = ""
	for half: int in int(move.total) * 2:
		_draw(move, half * 0.5)
		for side: int in 2:
			var length: float = _body._arms[side].transform.basis.y.length()
			if length > longest:
				longest = length
				worst = "arm %d at %.1f" % [side, half * 0.5]
	t.ok(longest < 0.8, "no arm is drawn longer than an arm, %.2f m, %s" % [longest, worst])
	t.ok(strayed < 0.02, "the sitting foot only pivots, %.3f m" % strayed)
	print("Sweep: hips turn %.0f degrees, the ball of the standing foot moves %.3f m" % [turned, strayed])


# The knee meets the middle of the other fighter's trunk, whichever of the two
# is taller, point blank or at the limit of the move. That height is the one the
# match's own view aims with.
func _to_the_chest(t: Check) -> void:
	var move: Dictionary = k.rules.fighters[0].moves["Flying Knee"]
	var up: float = float(k.rules.combat.up_height) / Units.METER
	var time: float = float(move.start) - 1.0
	var fighter: Dictionary = k.fighter(0)
	fighter.action = "attack"
	fighter.attack = move.name
	fighter.y = int(k.rules.combat.up_height)
	for who: int in 2:
		var body := StandIn.new()
		body.build(float(k.rules.fighters[who].height) / Units.METER, Color.BLUE)
		body.position.y = up
		for other: int in 2:
			var chest: float = MatchView.CHEST * float(k.rules.fighters[other].height) / Units.METER
			for apart: float in [0.8, float(move.reach) / Units.METER]:
				body.pose(fighter, k.rules, time, time, {"chest": Vector3(apart, chest - up, 0.0)})
				var knee: Vector3 = body.knee(1) + Vector3.UP * up
				t.ok(absf(knee.y - chest) < 0.08, "%d's knee at %.2f m finds %d's chest at %.2f m" % [
						who, knee.y, other, chest])
				t.ok(apart - knee.x > 0.0 and apart - knee.x < 0.3,
						"and gets to it from %.2f m, %.2f m short" % [apart, apart - knee.x])
		body.free()
	fighter.y = 0


# Where a hip joint is drawn.
func _socket(i: int) -> Vector3:
	return _body._body.transform * _body._hips.transform * _body._thighs[i].position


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
			for part: Node in _body._head.get_children():
				var mesh: Mesh = (part as MeshInstance3D).mesh
				if mesh is SphereMesh:
					var head: Transform3D = _body._body.transform * _body._hips.transform \
							* _body._spine.transform * _body._head.transform * (part as Node3D).transform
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
