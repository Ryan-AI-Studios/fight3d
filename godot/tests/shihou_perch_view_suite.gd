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
const MatchView := preload("res://view/match_view.gd")
const MatchSounds := preload("res://view/sound/match_sounds.gd")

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
	_long(t)
	_sounds(t)
	_mirror(t)
	_heads(t)
	_sweep(t)
	_long_arms(t)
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
	for part: float in [0.0, 0.5, 0.99]:
		var struck: Dictionary = _fighter()
		struck.merge({"action": "fall", "off_perch": 40}, true)
		_body.call("pose", struck, _rules, part, 0.0, {})
		var joints: Dictionary = _body.call("joints")
		var half: float = float(joints.tip) + (joints.grips as Vector2).x
		var staff: Transform3D = joints.staff
		var top: Vector3 = staff * Vector3(half, 0.0, 0.0)
		if (staff * Vector3(-half, 0.0, 0.0)).y > top.y:
			top = staff * Vector3(-half, 0.0, 0.0)
		for foot: Vector3 in joints.ankles:
			t.ok(Vector2(foot.x - top.x, foot.z - top.z).length() <= 0.25 and foot.y >= top.y - 0.05
					and foot.y <= top.y + 0.2, "frozen at %.2f, his foot %v is on the tip %v" % [part, foot, top])
	var landed: int = int(_rules.combat.fall_ticks) - 5
	t.ok(absf(lofts[landed]) <= 0.01 and absf(lofts[-1]) <= 0.01,
			"on the floor, not under it, by the time it is heard")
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
			t.ok(move.height != "low" or at.y <= 0.7, "%s lands low: %.2f m" % [move.name, at.y])
			t.ok(flash.get("on_staff", false) and Vector2(at.x, at.z).length() <= 0.05
					and at.y > 0.1 and at.y <= 1.71, "%s's %s flashes on the staff at %v" % [who, move.name, at])


# Felled Tree, from the seat to its end, keeps his head under the health bars.
func _heads(t: Check) -> void:
	var view := MatchView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	view.build(_rules)
	var state: Dictionary = Match.new_state(_rules)
	state.fighters[0].x = -10000
	state.fighters[1].x = 10000
	state.fighters[0].merge({"action": "perch", "action_tick": 40, "perch": 40}, true)
	for tick: int in 60:
		state.tick = tick
		view.observe(state)
		view.draw_between(state, state, 1.0)
	var highest: float = 1.0
	var at: int = 0
	for tick: int in range(1, int(_rules.fighters[0].moves["Felled Tree"].total) + 1):
		var older: Dictionary = state.duplicate(true)
		state.tick += 1
		state.fighters[0].merge({"action": "attack", "attack": "Felled Tree", "attack_tick": tick,
				"action_tick": tick, "perch": 40 + tick}, true)
		view.observe(state)
		view.draw_between(older, state, 1.0)
		var head: Transform3D = (view.body(0).call("joints") as Dictionary).head
		var crown: Vector3 = view.body(0).transform * head.origin + Vector3.UP * 0.2
		var camera: Camera3D = view.camera()
		var toward: Vector3 = camera.transform.affine_inverse() * crown
		var down: float = (1.0 + toward.y / toward.z / tan(deg_to_rad(camera.fov) * 0.5)) * 0.5
		if down < highest:
			highest = down
			at = tick
	# The bars end about 0.09 down the picture; the names under them reach 0.12.
	t.ok(highest > 0.1, "his head stays under the bars: %.3f down the picture at tick %d" % [highest, at])
	view.free()


# The same through the match's own effects, where a blow is placed again on the
# drawn blade and body: a sweep still shows low on the staff.
func _sweep(t: Check) -> void:
	var scene: Node = (load("res://modes/versus.tscn") as PackedScene).instantiate()
	scene.fighters.assign(["shihou", "itsuki"])
	(Engine.get_main_loop() as SceneTree).root.add_child(scene)
	scene.set_physics_process(false)
	scene.set_process(false)
	var rules: Dictionary = scene.session.rules
	var state: Dictionary = scene.session.state
	state.phase = "fight"
	state.tick = 100
	state.freeze = 8
	state.fighters[0].merge({"x": 0, "action": "fall", "off_perch": 40}, true)
	var name: String = rules.fighters[1].by_input["down H"]
	state.fighters[1].merge({"x": 15000, "action": "attack", "attack": name,
			"attack_tick": int(rules.fighters[1].moves[name].start)}, true)
	scene.effects.observe([{"id": 910001, "tick": 100, "kind": "hit", "who": 1, "x": 0, "y": 7750,
			"z": 0, "strength": 45, "move": name}], state, rules)
	var waiting: Array = scene.effects.get("_landing")
	t.equal(waiting.size(), 1, "the sweep's flash waits for the drawn bodies")
	var event: Dictionary = waiting[0][0]
	scene.view.observe(state)
	scene.view.draw_between(state, state, 1.0)
	scene.effects.frame(0.0, false, state, rules)
	var at: Vector3 = event.position
	t.ok(waiting.is_empty() and event.get("on_staff", false) and at.y > 0.1 and at.y <= 0.7
			and Vector2(at.x, at.z).length() <= 0.05, "%s shows low on the staff: %v" % [name, at])
	scene.free()


# Long Staff strikes with the front arm long and the rear elbow low.
func _long_arms(t: Check) -> void:
	for move: Dictionary in _rules.fighters[0].moves.values():
		if not move.has("long"):
			continue
		var tick: int = int(move.long.start)
		var fighter: Dictionary = _attacking(move.name, tick, 0)
		fighter.long = 1
		_body.call("pose", fighter, _rules, float(tick), float(tick) - 1.0,
				{"chest": Vector3(3.0, 1.2, 0.0)})
		var joints: Dictionary = _body.call("joints")
		var front: float = (joints.off_hand as Vector3).distance_to(joints.shoulders[0])
		var elbow: float = (joints.elbows[1] as Vector3).y - (joints.shoulders[1] as Vector3).y
		t.ok(front >= 0.6, "%s: the front arm is long, %.2f m" % [move.name, front])
		# Mountain Fall lands bent double, head down: its shoulders are lower than its hands.
		t.ok(elbow <= 0.02 or move.name == "Mountain Fall",
				"%s: the rear elbow is low, %.2f m by the shoulder" % [move.name, elbow])


# Without the art the staff still grows at both ends, from the same grip.
func _long(t: Check) -> void:
	var move: Dictionary = _rules.fighters[0].moves["Lazy Swing"]
	var halves: Array[float] = []
	for long: int in 2:
		var tick: int = 22 + long * int(_rules.fighters[0].long_staff.start_ticks)
		var fighter: Dictionary = _attacking("Lazy Swing", tick, 0)
		fighter.long = long
		_body.call("pose", fighter, _rules, float(tick), float(tick) - 1.0,
				{"chest": Vector3(1.5, 1.2, 0.0)})
		var joints: Dictionary = _body.call("joints")
		halves.append(float(joints.tip) + (joints.grips as Vector2).x)
	t.ok(move.has("long") and halves[1] >= halves[0] + 0.3,
			"the stand-in's staff grows: half %.2f against %.2f m" % [halves[1], halves[0]])


# Each of what he does with the staff asks for its own sound.
func _sounds(t: Check) -> void:
	var state: Dictionary = Match.new_state(_rules)
	for pair: Array in [["perch", "staff_climb"], ["hop_off", "staff_hop"],
			["false_step", "false_step"], ["staff_grow", "staff_grow"],
			["knocked_off", "staff_knocked"]]:
		var name: String = MatchSounds.name_of({"kind": pair[0], "who": 0}, state, _rules)
		t.ok(name == pair[1] and MatchSounds.PRIORITY.has(name), "%s sounds as %s" % [pair[0], name])


# In a mirror match one staff grows and the other does not.
func _mirror(t: Check) -> void:
	var names: Array[String] = ["shihou", "shihou"]
	var rules: Dictionary = Loader.load_rules(names).rules
	var view := MatchView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	view.build(rules)
	if view.model(0) != null:
		var state: Dictionary = Match.new_state(rules)
		state.fighters[0].merge({"action": "attack", "attack": "Lazy Swing", "attack_tick": 30,
				"action_tick": 30, "long": 1}, true)
		view.observe(state)
		view.draw_between(state, state, 1.0)
		var grew: Array[float] = []
		for i: int in 2:
			var paint := view.model(i).staff.material_override as ShaderMaterial
			var out: Variant = paint.get_shader_parameter("grow_down")
			grew.append(0.0 if out == null else float(out))
		t.ok(grew[0] > 0.3 and grew[1] == 0.0, "only the drawn-out staff grows: %s" % str(grew))
	view.free()
