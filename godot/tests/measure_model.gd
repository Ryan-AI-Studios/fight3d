# How far a finished model strays from its stand-in, move by move. Needs the
# private art: godot --headless --path godot --script res://tests/measure_model.gd
extends SceneTree

const Strike := preload("res://tests/strike_kit.gd")
const MatchView := preload("res://view/match_view.gd")

var _worst: Dictionary = {}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var strike := Strike.new()
	var view := MatchView.new()
	root.add_child(view)
	view.build(strike.k.rules)
	if view.model(0) == null:
		print("No art: nothing to measure")
		quit()
		return
	for name: String in strike.moves:
		strike.begin(name, 16000)
		for tick: int in int(strike.moves[name].total):
			var older: Dictionary = strike.k.state.duplicate(true)
			strike.k.hold(0, 0)
			view.draw_between(older, strike.k.state, 1.0)
			_measure(view, name)
	print("%-18s %7s %7s %7s %7s %7s  (centimeters; low: deepest bone under the floor)"
			% ["move", "hand", "hand2", "sole", "point", "low"])
	for name: String in _worst:
		var w: Array = _worst[name]
		print("%-18s %7.1f %7.1f %7.1f %7.1f %7.1f" % [name, w[0], w[1], w[2], w[3], w[4]])
	quit()


func _measure(view: MatchView, name: String) -> void:
	var model: Node3D = view.model(0)
	var rig: RefCounted = model.retarget.rig
	var joints: Dictionary = view.body(0).call("joints")
	var sword: Transform3D = joints.sword
	var along: Vector3 = sword.basis.x.normalized()
	var found: Array = [0.0, 0.0, 0.0, 0.0, 0.0]
	found[0] = (model.retarget.grip as Vector3).distance_to(sword.origin)
	var second: Vector3 = rig.at("WeaponL")
	found[1] = second.distance_to(joints.off_hand)
	for i: int in 2:
		var side: String = "Left" if i == 0 else "Right"
		var foot: Basis = (joints.feet[i] as Basis).orthonormalized()
		var sole: Vector3 = rig.at(side + "Foot") - foot.y * float(rig.rest(side + "Foot").y)
		var stand: Vector3 = (joints.ankles[i] as Vector3) - foot.y * 0.031
		found[2] = maxf(found[2], sole.distance_to(stand))
	found[3] = (model.retarget.point as Vector3).distance_to(sword.origin + along * float(joints.tip))
	for bone: int in rig.skeleton.get_bone_count():
		var at: Vector3 = rig.at(rig.skeleton.get_bone_name(bone))
		found[4] = maxf(found[4], -(at.y + model.position.y))
	var worst: Array = _worst.get_or_add(name, [0.0, 0.0, 0.0, 0.0, 0.0])
	for i: int in 5:
		worst[i] = maxf(worst[i], found[i] * 100.0)
