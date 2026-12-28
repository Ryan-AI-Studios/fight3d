# How far a finished model strays from its stand-in, move by move and state by
# state. Needs the private art:
# godot --headless --path godot --script res://tests/measure_model.gd
extends SceneTree

const Strike := preload("res://tests/strike_kit.gd")
const MatchView := preload("res://view/match_view.gd")
const Lying := preload("res://view/model/lying.gd")

## States that need no move, and how many ticks of each are posed.
const STATES: Array = [["guard", 12], ["duck", 12], ["blockstun", 12], ["takeoff", 4],
		["air", 40], ["land", 6], ["stagger", 24], ["launched", 30], ["fall", 24], ["lie", 12],
		["roll", 30], ["rise", 30]]
const COLUMNS: int = 6

var _view: MatchView
var _strike := Strike.new()
var _rows: Dictionary = {}
var _low: Dictionary = {}
## Per row: ticks with the second hand free, and all ticks.
var _free: Dictionary = {}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	_view = MatchView.new()
	root.add_child(_view)
	_view.build(_strike.k.rules)
	if _view.model(0) == null:
		print("No art: nothing to measure")
		quit()
		return
	for name: String in _strike.moves:
		var move: Dictionary = _strike.moves[name]
		_strike.begin(name, 16000)
		for tick: int in int(move.total):
			var older: Dictionary = _strike.k.state.duplicate(true)
			_strike.k.hold(0, 0)
			_view.draw_between(older, _strike.k.state, 1.0)
			var on: int = int(_strike.k.fighter(0).attack_tick)
			_measure(name, on >= int(move.start) and on < int(move.start) + int(move.live))
	for state: Array in STATES:
		_strike.k.reset()
		for tick: int in int(state[1]):
			var newer: Dictionary = _strike.k.state.duplicate(true)
			newer.fighters[0].action = state[0]
			newer.tick += tick
			newer.fighters[0].action_tick = tick + 1
			_view.draw_between(newer, newer, 1.0)
			_measure(state[0], false)
	print("centimeters. short: the point from where it should reach, on live ticks and at worst."
			+ " floor: bone below it. joint: knee or elbow folded backward, degrees")
	print(("%-18s %7s %7s %7s %7s %7s %7s" % ["", "short", "worst", "hand2", "sole", "floor", "joint"]) + "   free")
	for name: String in _rows:
		var w: Array = _rows[name]
		print("%-18s %7.1f %7.1f %7.1f %7.1f %7.1f %7.1f %6d%%" % [name, w[0], w[1], w[2], w[3], w[4], w[5],
				int(_free[name][0]) * 100 / int(_free[name][1])])
	print("bones under the floor: ", _low)
	quit()


func _measure(name: String, live: bool) -> void:
	var model: Node3D = _view.model(0)
	var rig: RefCounted = model.retarget.rig
	var joints: Dictionary = _view.body(0).call("joints")
	var found: Array = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
	found[1] = float(model.retarget.missing) * 100.0
	found[0] = found[1] if live else 0.0
	# While it holds, how far the second hand is off the end of the hilt.
	if not model.retarget.off_hand.free:
		found[2] = float(model.retarget.off_hand.gap) * 100.0
	Lying.ease_in(joints, model.retarget.lying)
	var share: Array = _free.get_or_add(name, [0, 0])
	share[0] += 1 if model.retarget.off_hand.free else 0
	share[1] += 1
	for i: int in 2:
		var side: String = "Left" if i == 0 else "Right"
		var foot: Basis = (joints.feet[i] as Basis).orthonormalized()
		var sole: Vector3 = rig.at(side + "Foot") - foot.y * float(rig.rest(side + "Foot").y)
		var stand: Vector3 = (joints.ankles[i] as Vector3) - foot.y * 0.031
		found[3] = maxf(found[3], sole.distance_to(stand) * 100.0)
		# A knee folds with its shin going back from the thigh, as the hips face.
		var thigh: Vector3 = rig.at(side + "LowerLeg") - rig.at(side + "UpperLeg")
		var shin: Vector3 = rig.at(side + "Foot") - rig.at(side + "LowerLeg")
		var across: Vector3 = rig.turned(side + "UpperLeg").z
		var bend: float = thigh.signed_angle_to(shin, across)
		found[5] = maxf(found[5], rad_to_deg(bend))
	for bone: int in rig.skeleton.get_bone_count():
		var named: String = rig.skeleton.get_bone_name(bone)
		# Cloth and hair hang by their own rules, not by the pose.
		if named.containsn("Hakama") or named.containsn("Coat") or named.containsn("Cord") \
				or named.containsn("Lock") or named.containsn("Ponytail"):
			continue
		var at: Vector3 = rig.at(named)
		if -(at.y + model.position.y) > 0.02:
			_low[named] = maxf(_low.get(named, 0.0), -(at.y + model.position.y) * 100.0)
		found[4] = maxf(found[4], -(at.y + model.position.y) * 100.0)
	var row: Array = _rows.get_or_add(name, [0.0, 0.0, 0.0, 0.0, 0.0, 0.0])
	for i: int in COLUMNS:
		row[i] = maxf(row[i], found[i])
