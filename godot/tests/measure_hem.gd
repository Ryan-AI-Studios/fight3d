# How often the trousers' front hem flies above the knee, and the back hem lies
# on the floor, over the run, dash, jump and every move. Needs the private art:
# godot --headless --path godot --script res://tests/measure_hem.gd
# Not part of verify.
extends SceneTree

const Kit := preload("res://tests/sim_kit.gd")
const Strike := preload("res://tests/strike_kit.gd")
const InputWord := preload("res://sim/input_word.gd")
const MatchView := preload("res://view/match_view.gd")

var _view: MatchView
## Per row: frames, frames with a front hem above its knee, frames with a back hem
## on the floor.
var _rows: Dictionary = {}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var kit := Kit.new()
	_view = MatchView.new()
	root.add_child(_view)
	_view.build(kit.rules)
	if _view.model(0) == null:
		print("SKIPPED: the private art is not here, so nothing was measured")
		quit()
		return
	_view.model(0).set_process(false)
	for scripted: Array in [["run", [[Kit.R, 80]]], ["dash", [[0, 10], [InputWord.UP, 1], [0, 30]]],
			["jump", [[0, 10], [Kit.J, 1], [0, 50]]], ["run, jump", [[Kit.R, 30], [Kit.R | Kit.J, 1], [Kit.R, 45]]]]:
		kit.reset()
		kit.place(0, -27000, 0)
		kit.place(1, 27000, 0)
		_view.model(0).cloth.reset()
		for part: Array in scripted[1]:
			for tick: int in int(part[1]):
				var older: Dictionary = kit.state.duplicate(true)
				kit.hold(part[0])
				_view.draw_between(older, kit.state, 1.0)
				_count(scripted[0])
	var strike := Strike.new()
	for name: String in strike.moves:
		strike.begin(name, 16000)
		_view.model(0).cloth.reset()
		for tick: int in int(strike.moves[name].total):
			var older: Dictionary = strike.k.state.duplicate(true)
			strike.k.hold(0, 0)
			_view.draw_between(older, strike.k.state, 1.0)
			_count(name)
	var all: Array = [0, 0, 0]
	print("%-18s %7s %12s %12s" % ["", "frames", "front high", "back down"])
	for name: String in _rows:
		var row: Array = _rows[name]
		for i: int in 3:
			all[i] += row[i]
		print("%-18s %7d %12d %12d" % [name, row[0], row[1], row[2]])
	print("%-18s %7d %12d %12d" % ["all", all[0], all[1], all[2]])
	quit()


func _count(name: String) -> void:
	var model: Node3D = _view.model(0)
	model.cloth.update(1.0 / 60.0, 0.0)
	var row: Array = _rows.get_or_add(name, [0, 0, 0])
	row[0] += 1
	var high: bool = false
	var down: bool = false
	for chain: RefCounted in model.cloth.chains:
		var bone: String = model.skeleton.get_bone_name(chain.bones[0])
		var hem: Vector3 = chain.points[-1]
		if bone.contains("HakamaFront"):
			var knee: Vector3 = model.skeleton.global_transform \
					* model.skeleton.get_bone_global_pose(chain.knee).origin
			high = high or hem.y > knee.y
		elif bone.contains("HakamaBack"):
			down = down or hem.y < 0.06
	row[1] += 1 if high else 0
	row[2] += 1 if down else 0
