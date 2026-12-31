# Smaller things of the drawn Perch: what strikes from the top, the count once
# he is off it, the free hand as he is knocked off, how close Dive Kick aims and
# the camera's room above him when the moment changes.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Loader := preload("res://data/loader.gd")
const Match := preload("res://sim/match.gd")
const Bodies := preload("res://view/bodies.gd")
const MatchView := preload("res://view/match_view.gd")
const MonkeyPose := preload("res://view/monkey/monkey_pose.gd")
const MonkeyStaff := preload("res://view/monkey/monkey_staff.gd")
const StaffThrown := preload("res://view/energy/staff_thrown.gd")
const MonkeyStrike := preload("res://view/monkey/monkey_strike.gd")
const MonkeyPerch := preload("res://view/monkey/monkey_perch.gd")

var _rules: Dictionary


func run(t: Check) -> void:
	var names: Array[String] = ["shihou", "itsuki"]
	_rules = Loader.load_rules(names).rules
	_strikes(t)
	_count(t)
	_free_hand(t)
	_dive(t)
	_circling(t)
	_camera(t)
	_long(t)
	_knocked_feet(t)
	_rewound(t)
	await (Engine.get_main_loop() as SceneTree).process_frame


func _strikes(t: Check) -> void:
	var moves: Dictionary = _rules.fighters[0].moves
	for case: Array in [["Circling Kick", "feet"], ["Felled Tree", "staff"], ["Dive Kick", "feet"]]:
		t.equal(MonkeyStrike.by(moves[case[0]]), case[1], "%s strikes with" % case[0])


func _count(t: Check) -> void:
	var body: Node3D = Bodies.make("Shihou", 1.55, 0)
	var fighter: Dictionary = Match.new_state(_rules).fighters[0]
	fighter.merge({"action": "hop_off", "action_tick": 2, "off_perch": 10}, true)
	for time: float in [1.95, 2.05]:
		body.call("pose", fighter, _rules, time, 0.0, {})
		t.equal(body.get("_sat"), 10.0, "off the staff the count stands at %.2f" % time)
	body.free()


# A shape without an off hand starts it where the other hand was, not where that
# hand has already gone.
func _free_hand(t: Check) -> void:
	var floored: float = float(_rules.combat.fall_ticks) - MonkeyPerch.FALL_EARLY
	var given: Dictionary = {"hip": 0.8, "lean": 0.0, "hand": Vector3(0.3, 0.9, 0.2)}
	var told: Dictionary = given.merged({"off_hand": given.hand})
	for shape: Dictionary in [given, told]:
		MonkeyPerch.knocked(shape, floored - 2.5, floored, 1.55)
	t.ok((given.off_hand as Vector3).is_equal_approx(told.off_hand),
			"the free hand blends from where it was: %v, %v" % [given.off_hand, told.off_hand])


func _dive(t: Check) -> void:
	var move: Dictionary = _rules.fighters[0].moves["Dive Kick"]
	var pose: Dictionary = MonkeyPerch.attack(move, float(move.start) - 1.0, 1.55,
			Vector3(0.0, 1.0, 0.0), 40.0)
	var sole: float = ((pose.feet[0] as Vector3).x + (pose.feet[1] as Vector3).x) * 0.5
	t.ok(sole > 0.1, "the dive lands ahead of where he sat: %.2f m" % sole)


# The body comes round over the whole wind-up, not in a whip at its end.
func _circling(t: Check) -> void:
	var move: Dictionary = _rules.fighters[0].moves["Circling Kick"]
	var chest := Vector3(1.2, 1.0, 0.0)
	var last: Vector3 = MonkeyPerch.attack(move, 0.0, 1.55, chest, 40.0).feet[0]
	var most: float = 0.0
	for time: int in range(1, int(move.start) + 1):
		var foot: Vector3 = MonkeyPerch.attack(move, float(time), 1.55, chest, 40.0).feet[0]
		most = maxf(most, foot.distance_to(last))
		last = foot
	t.ok(most <= 0.28, "Circling Kick's foot goes at most 0.28 m in a tick to the blow: %.2f m" % most)


func _camera(t: Check) -> void:
	var view := MatchView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	view.build(_rules)
	var state: Dictionary = Match.new_state(_rules)
	state.tick = 100
	view.draw_between(state, state, 1.0)
	view.set("_lofted", 0.9)
	view.set("_lofted_tick", 120.0)
	view.call("_loft", 0.0)
	t.equal(view.get("_lofted"), 0.0, "time gone back leaves no room behind")
	var opening: Dictionary = state.duplicate(true)
	opening.merge({"phase": "opening", "tick": 101}, true)
	view.set("_lofted", 0.9)
	view.set("_lofted_tick", 100.0)
	view.draw_between(state, opening, 1.0)
	t.equal(view.get("_lofted"), 0.0, "nor does a new round")
	view.free()


# Struck off the top, his feet leave the tip of the staff without a jump.
func _knocked_feet(t: Check) -> void:
	var body: Node3D = Bodies.make("Shihou", 1.55, 0)
	var fighter: Dictionary = Match.new_state(_rules).fighters[0]
	fighter.merge({"action": "perch", "perch": 40, "action_tick": 40}, true)
	body.call("pose", fighter, _rules, 40.0, 0.0, {})
	var before: Array = (body.call("joints") as Dictionary).ankles.duplicate()
	var most: float = 0.0
	for tick: int in range(1, 15):
		fighter.merge({"action": "fall", "action_tick": tick, "off_perch": 40}, true)
		body.call("pose", fighter, _rules, float(tick), 0.0, {})
		var ankles: Array = (body.call("joints") as Dictionary).ankles
		for i: int in before.size():
			var gone: Vector3 = ankles[i] - before[i]
			most = maxf(most, Vector2(gone.x, gone.z).length())
		before = ankles.duplicate()
	t.ok(most <= 0.15, "no foot jumps as he is knocked off: %.2f m aside in a tick" % most)
	body.free()


# A replay stepping back within a pebble's flight does not send it back to the palm.
func _rewound(t: Check) -> void:
	var view := MatchView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	view.build(_rules)
	var thrown := StaffThrown.new()
	view.add_child(thrown)
	var state: Dictionary = Match.new_state(_rules)
	view.draw_between(state, state, 1.0)
	var older: Dictionary = state.duplicate(true)
	for step: Array in [[10, 0], [20, 25000], [19, 22500]]:
		var next: Dictionary = _shot_at(older, step[0], step[1])
		view.older_drawn = older
		thrown.call("_shot", 0, next, _rules, view, Vector3.BACK)
		older = next
	t.equal(thrown.get("_thrown_at"), 10, "one tick back it is still the pebble thrown at 10")
	# Back a tick and ahead on the same line: that cannot be the same one.
	view.older_drawn = older
	thrown.call("_shot", 0, _shot_at(older, 18, 30000), _rules, view, Vector3.BACK)
	t.equal(thrown.get("_thrown_at"), 18, "a shot ahead after a step back is another one")
	view.free()


static func _shot_at(older: Dictionary, tick: int, x: int) -> Dictionary:
	var state: Dictionary = older.duplicate(true)
	state.tick = tick
	state.projectiles = [{"who": 0, "x": x, "y": 12000, "z": 0, "vx": 2500, "vz": 0}]
	return state


# Without the art the staff still grows at both ends, and the right hand stays
# where the pose has it.
func _long(t: Check) -> void:
	var body: Node3D = Bodies.make("Shihou", 1.55, 0)
	var fighter: Dictionary = Match.new_state(_rules).fighters[0]
	body.call("pose", fighter, _rules, 0.0, 0.0, {})
	var hands: Array[Vector3] = []
	var ahead: Array[float] = []
	var behind: Array[float] = []
	for long: int in 2:
		body.set("_grown", float(long))
		body.call("_hold", MonkeyPose.shown(MonkeyPose.guard(0.0), 1.55))
		var joints: Dictionary = body.call("joints")
		var half: float = float(joints.tip) + (joints.grips as Vector2).x
		hands.append((joints.sword as Transform3D).origin)
		ahead.append(half - (joints.grips as Vector2).x)
		behind.append(half + (joints.grips as Vector2).x)
	t.ok(hands[0].distance_to(hands[1]) < 0.001
			and is_equal_approx(ahead[1] - ahead[0], MonkeyStaff.FRONT)
			and is_equal_approx(behind[1] - behind[0], MonkeyStaff.REAR),
			"the stand-in's staff grows at both ends from the same hand: %s ahead, %s behind"
			% [ahead, behind])
	body.free()
