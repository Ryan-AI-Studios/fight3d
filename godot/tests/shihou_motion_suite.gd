# Nothing of Shihou goes anywhere all at once: every move and action is stepped
# finely, between the ticks too, and into the guard that follows it.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Loader := preload("res://data/loader.gd")
const Match := preload("res://sim/match.gd")
const Bodies := preload("res://view/bodies.gd")
const Units := preload("res://view/units.gd")
const Gait := preload("res://view/gait.gd")

const PARTS: Array[String] = ["hips", "right foot", "left foot", "right hand", "left hand",
		"one end", "other end"]
const FINE: float = 0.02
## The most each part may go in a tick: a little over what the approved moves do.
const LIMITS: Array[float] = [0.45, 0.8, 0.8, 0.75, 0.75, 1.65, 1.65]
## The most hips and feet may go in a fiftieth of one: more is a jump.
const JUMP: float = 0.025
var _body: Node3D
var _rules: Dictionary
var _state: Dictionary


func run(t: Check) -> void:
	var names: Array[String] = ["shihou", "itsuki"]
	_rules = Loader.load_rules(names).rules
	_state = Match.new_state(_rules)
	_body = Bodies.make("Shihou", 1.55, 0)
	for name: String in _rules.fighters[0].moves:
		var reach: float = float(_rules.fighters[0].moves[name].reach) / Units.METER
		for far: float in [1.0, reach, reach + 0.2]:
			var where: String = "%s aimed %.1f m off" % [name, far]
			_check(t, where, _walk(name, far, 1.0), _walk(name, far, FINE), [JUMP, JUMP, JUMP])
	var combat: Dictionary = _rules.combat
	var lasts: Dictionary = {"takeoff": 4, "land": 4, "fall": combat.fall_ticks,
			"lie": combat.lie_ticks, "roll": combat.roll_ticks, "rise": combat.rise_ticks,
			"deflect": combat.deflect_rest, "hop_off": _rules.fighters[0].perch.hop_ticks,
			"false_step": _rules.fighters[0].false_step.ticks,
			"stone_echo": 40}
	for action: String in ["idle", "walk", "guard", "duck", "blockstun", "stagger", "takeoff", "air",
			"land", "launched", "fall", "lie", "roll", "rise", "dash", "run", "throw", "holding",
			"held", "toss", "broke", "deflect", "perch", "hop_off", "false_step",
			"stone_echo"]:
		var long: int = lasts.get(action, 20)
		# A Deflect that caught nothing drops at once.
		_check(t, action, _walk_action(action, long, 1.0), _walk_action(action, long, FINE),
				[] if action == "deflect" else [JUMP, JUMP, JUMP])
	_body.free()
	await (Engine.get_main_loop() as SceneTree).process_frame


func _check(t: Check, where: String, tick: Array, fine: Array, jumps: Array) -> void:
	for i: int in PARTS.size():
		var most: Vector2 = tick[i]
		t.ok(most.x <= LIMITS[i], "%s: %s goes %.2f m in the tick from %.0f" % [where, PARTS[i], most.x, most.y])
		most = fine[i]
		if i < jumps.size():
			t.ok(most.x <= float(jumps[i]), "%s: %s jumps %.3f m at %.2f" % [where, PARTS[i], most.x, most.y])


# What a match passes for one standing still, and where the other's chest is.
func _stance(chest: Vector3) -> Dictionary:
	var out: Dictionary = {"hip": Gait.STAND_HIP, "lean": Gait.STAND_LEAN, "feet": [
			Vector3(Gait.REST[0].x, Gait.ANKLE, Gait.REST[0].y),
			Vector3(Gait.REST[1].x, Gait.ANKLE, Gait.REST[1].y)]}
	if chest != Vector3.INF:
		out.chest = chest
	return out


# Where each part is at a time of a move, in the match's space.
func _at(name: String, time: float, far: float) -> Array[Vector3]:
	var move: Dictionary = _rules.fighters[0].moves[name]
	var fighter: Dictionary = _state.fighters[0]
	var tick: int = int(floorf(time))
	fighter.action = "attack"
	fighter.attack = name
	fighter.attack_tick = mini(tick + 1, int(move.total))
	fighter.action_tick = fighter.attack_tick
	fighter.y = _lift(move, fighter.attack_tick)
	_body.position = Vector3.UP * lerpf(float(_lift(move, tick)), float(_lift(move, tick + 1)),
			time - tick) / Units.METER
	# A match hands an attacking body no walking feet, only what it aims at.
	_body.call("pose", fighter, _rules, time, time, {"chest": Vector3(far, 1.2, 0.0)})
	return _parts()


func _lift(move: Dictionary, tick: int) -> int:
	if move.direction == "air":
		return 6000
	var up: bool = move.direction == "up" and tick >= int(_rules.combat.up_off_ground_from) \
			and tick <= int(move.start) + int(move.live) - 1
	return int(_rules.combat.up_height) if up else 0


func _parts() -> Array[Vector3]:
	var joints: Dictionary = _body.call("joints")
	var staff: Transform3D = joints.staff
	var out: Array[Vector3] = [(joints.hips as Transform3D).origin, joints.ankles[0],
			joints.ankles[1], (joints.sword as Transform3D).origin, joints.off_hand,
			staff * Vector3(0.9, 0.0, 0.0), staff * Vector3(-0.9, 0.0, 0.0)]
	for i: int in out.size():
		out[i] += _body.position
	return out


# The furthest each part goes in one step, and when.
func _most(samples: Array, step: float) -> Array:
	var most: Array = []
	for i: int in PARTS.size():
		var worst := Vector2.ZERO
		for n: int in samples.size() - 1:
			var gone: float = (samples[n][i] as Vector3).distance_to(samples[n + 1][i])
			if gone > worst.x:
				worst = Vector2(snappedf(gone, 0.001), snappedf(n * step, 0.01))
		most.append(worst)
	return most


func _walk(name: String, far: float, step: float) -> Array:
	var move: Dictionary = _rules.fighters[0].moves[name]
	var total: int = move.total
	var samples: Array = []
	# An air move's last frame is the jump's own pose again, as Itsuki's is.
	var air: bool = move.direction == "air"
	for n: int in roundi(total / step) + (0 if air else 1):
		samples.append(_at(name, n * step, far))
	# Then the guard, as the move leaves him. An air move ends by landing.
	if not air:
		var fighter: Dictionary = _state.fighters[0]
		# One made from the top of the staff leaves him sitting on it.
		var sat: bool = int(move.keeps_perch) != 0
		var rest: int = int(_rules.fighters[0].perch.enter_ticks) if sat else 0
		fighter.action = "perch" if sat else "idle"
		fighter.action_tick = rest
		fighter.attack = ""
		fighter.y = 0
		_body.position = Vector3.ZERO
		# Up there the match hands it no walking feet.
		var given: Dictionary = {"chest": Vector3(far, 1.2, 0.0)} if sat \
				else _stance(Vector3(far, 1.2, 0.0))
		_body.call("pose", fighter, _rules, float(rest), 0.0, given)
		samples.append(_parts())
	return _most(samples, step)


func _walk_action(action: String, long: int, step: float) -> Array:
	var fighter: Dictionary = _state.fighters[0]
	fighter.action = action
	fighter.attack = ""
	fighter.y = 0
	_body.position = Vector3.ZERO
	var samples: Array = []
	for n: int in roundi(long / step) + 1:
		fighter.action_tick = int(n * step)
		_body.call("pose", fighter, _rules, n * step, 0.0,
				_stance(Vector3.INF) if action in ["idle", "walk", "guard"] else {})
		samples.append(_parts())
	return _most(samples, step)
