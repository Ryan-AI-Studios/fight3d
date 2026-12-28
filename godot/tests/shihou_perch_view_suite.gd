# Shihou on his staff as drawn: no snap from the seat into anything, hands that
# do not jump, the palm that keeps hold in Circling Kick, the fall from the top
# and the flash on the staff when he is struck off it.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Stance := preload("res://tests/stance_kit.gd")
const Loader := preload("res://data/loader.gd")
const Match := preload("res://sim/match.gd")
const Bodies := preload("res://view/bodies.gd")
const Contacts := preload("res://view/match_contacts.gd")

const PARTS: Array[String] = ["hips", "right foot", "left foot", "right hand", "left hand"]
## The most a part may go in a tick outside a strike, in meters.
const STEP: float = 0.21
const TOP_MOVES: Array[String] = ["Circling Kick", "Felled Tree", "Dive Kick"]

var _body: Node3D
var _rules: Dictionary


func run(t: Check) -> void:
	var names: Array[String] = ["shihou", "itsuki"]
	_rules = Loader.load_rules(names).rules
	_body = Bodies.make("Shihou", 1.55, 0)
	_leaving(t)
	_hands(t)
	_hold(t)
	_fall(t)
	_flash(t)
	_body.free()
	await (Engine.get_main_loop() as SceneTree).process_frame


func _fighter() -> Dictionary:
	return Match.new_state(_rules).fighters[0]


# Where the parts are, the body's lift included.
func _pose(fighter: Dictionary) -> Array[Vector3]:
	_body.call("pose", fighter, _rules, float(fighter.action_tick),
			float(fighter.attack_tick) - 1.0, {"chest": Vector3(1.5, 1.2, 0.0)})
	var joints: Dictionary = _body.call("joints")
	return [(joints.hips as Transform3D).origin, joints.ankles[0], joints.ankles[1],
			(joints.sword as Transform3D).origin, joints.off_hand]


func _attacking(name: String, tick: int, sat: int) -> Dictionary:
	var fighter: Dictionary = _fighter()
	fighter.merge({"action": "attack", "attack": name, "attack_tick": tick, "action_tick": tick,
			"perch": sat}, true)
	return fighter


# From the seat, however long he has sat, into the first tick of each way out.
func _leaving(t: Check) -> void:
	var worst: Dictionary = {}
	for sat: int in range(14, 165):
		var seated: Dictionary = _fighter()
		seated.merge({"action": "perch", "action_tick": sat, "perch": sat}, true)
		var from: Array[Vector3] = _pose(seated)
		var hop: Dictionary = _fighter()
		hop.merge({"action": "hop_off", "action_tick": 1, "off_perch": sat}, true)
		var ways: Dictionary = {"hop_off": _pose(hop)}
		for name: String in TOP_MOVES:
			ways[name] = _pose(_attacking(name, 1, sat + 1))
		for way: String in ways:
			for i: int in PARTS.size():
				var gone: float = from[i].distance_to(ways[way][i])
				var key: String = "%s, %s" % [way, PARTS[i]]
				worst[key] = maxf(worst.get(key, 0.0), gone)
	for key: String in worst:
		t.ok(worst[key] <= STEP, "out of the seat into %s: %.2f m" % [key, worst[key]])


# Felled Tree until the blow itself begins.
func _hands(t: Check) -> void:
	var move: Dictionary = _rules.fighters[0].moves["Felled Tree"]
	var before: Array[Vector3] = []
	var most: float = 0.0
	for tick: int in range(1, int(move.start) - 6):
		var now: Array[Vector3] = _pose(_attacking("Felled Tree", tick, 40 + tick))
		if not before.is_empty():
			most = maxf(most, maxf(before[3].distance_to(now[3]), before[4].distance_to(now[4])))
		before = now
	# The pull up out of the floor takes 10 ticks, at about 20 cm a tick.
	t.ok(most <= 0.23, "no hand jumps before Felled Tree strikes: %.2f m in a tick" % most)


func _hold(t: Check) -> void:
	var move: Dictionary = _rules.fighters[0].moves["Circling Kick"]
	var off: float = 0.0
	var arm: float = 0.0
	for tick: int in range(1, int(move.total) + 1):
		for far: float in [0.8, 1.7]:
			var fighter: Dictionary = _attacking("Circling Kick", tick, 40 + tick)
			_body.call("pose", fighter, _rules, float(tick), float(tick) - 1.0,
					{"chest": Vector3(far, 1.2, 0.0)})
			var joints: Dictionary = _body.call("joints")
			var half: float = float(joints.tip) + (joints.grips as Vector2).x
			var tip: Vector3 = (joints.staff as Transform3D) * Vector3(half, 0.0, 0.0)
			var palm: Vector3 = (joints.sword as Transform3D).origin
			off = maxf(off, palm.distance_to(tip))
			arm = maxf(arm, palm.distance_to(joints.shoulders[1]))
	t.ok(off <= 0.12, "the palm stays on the tip through Circling Kick: %.2f m off" % off)
	t.ok(arm <= 0.85, "and the arm reaches it: %.2f m from the shoulder" % arm)


func _fall(t: Check) -> void:
	var lofts: Array[float] = []
	for tick: int in int(_rules.combat.fall_ticks) + 1:
		var fighter: Dictionary = _fighter()
		fighter.merge({"action": "fall", "action_tick": tick, "off_perch": 40}, true)
		_body.call("pose", fighter, _rules, float(tick), 0.0, {})
		lofts.append(float((_body.call("joints") as Dictionary).get("lofted", 0.0)))
	t.ok(lofts[0] >= 1.7, "struck, he is still up there: %.2f m" % lofts[0])
	var landed: int = int(_rules.combat.fall_ticks) - 5
	t.ok(lofts[landed] <= 0.01 and lofts[-1] <= 0.01, "and down by the time the floor is heard")
	var steepest: float = 0.0
	for i: int in lofts.size() - 1:
		t.ok(lofts[i + 1] <= lofts[i] + 0.001, "he only falls, tick %d" % i)
		steepest = maxf(steepest, lofts[i] - lofts[i + 1])
	t.ok(steepest <= 0.3, "not all at once: %.2f m in a tick" % steepest)


# A low and a Vertical of either fighter against a perched one flash on the staff.
func _flash(t: Check) -> void:
	for who: String in ["itsuki", "shihou"]:
		var names: Array[String] = ["shihou", who]
		var rules: Dictionary = Loader.load_rules(names).rules
		for move: Dictionary in rules.fighters[1].moves.values():
			if not move.height == "low" and move.kind != "vertical":
				continue
			var state: Dictionary = Match.new_state(rules)
			var target: Dictionary = state.fighters[0]
			target.merge({"action": "fall", "off_perch": 40, "x": 0}, true)
			state.fighters[1].x = 15000
			var event: Dictionary = {"id": 1, "tick": 1, "kind": "hit", "who": 1, "x": 0,
					"y": 7750, "z": 0, "strength": 50, "move": move.name}
			var flash: Dictionary = Contacts.read([event], state, rules)[0]
			var at: Vector3 = flash.position
			t.ok(flash.get("on_staff", false) and Vector2(at.x, at.z).length() <= 0.05
					and at.y > 0.1 and at.y <= 1.71, "%s's %s flashes on the staff at %v" % [who, move.name, at])
