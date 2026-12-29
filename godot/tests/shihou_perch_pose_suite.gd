# Smaller things of the drawn Perch: what strikes from the top, the count once
# he is off it, the free hand as he is knocked off, how close Dive Kick aims and
# the camera's room above him when the moment changes.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Loader := preload("res://data/loader.gd")
const Match := preload("res://sim/match.gd")
const Bodies := preload("res://view/bodies.gd")
const MatchView := preload("res://view/match_view.gd")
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
	_camera(t)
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
