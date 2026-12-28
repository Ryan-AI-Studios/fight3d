# How far Shihou's finished model strays from his stand-in, and how far each part
# goes between ticks, in every move and action, as either player. Needs the
# private art: godot --headless --path godot --script res://tests/measure_shihou.gd
# [-- --fine=0.1] [--moves=Lazy Swing] Not part of verify.
extends SceneTree

const Kit := preload("res://tests/sim_kit.gd")
const Shot := preload("res://tests/shot_shihou_model.gd")
const MatchView := preload("res://view/match_view.gd")
const Units := preload("res://view/units.gd")
const Wrist := preload("res://view/model/wrist.gd")

const COLUMNS: Array[String] = ["rhand", "lhand", "sole", "staff", "head", "floor", "knee", "elbow", "wrist", "loff", "sdoff"]
## Parts whose jumps are measured, on the model and on the stand-in.
const PARTS: Array[String] = ["hips", "rfoot", "lfoot", "rhand", "lhand", "end", "butt", "head"]
## A step of the model this much longer than the stand-in's own is listed, in cm.
const EXTRA: float = 3.0
## Feet, hands and staff ends further than this are listed, in cm.
const ALLOWED: float = 3.0

var _view: MatchView
var _kit: Kit
var _fine: float = 0.1
var _rows: Dictionary = {}
var _jumps: Dictionary = {}
## Per case, the tick the wrist is bent most, and how far.
var _bent: Dictionary = {}
var _tick: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var only: PackedStringArray = []
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--fine="):
			_fine = float(arg.get_slice("=", 1))
		elif arg.begins_with("--moves="):
			only = arg.get_slice("=", 1).split(",", false)
	await process_frame
	for side: int in 2:
		var pair: Array[String] = ["shihou", "itsuki"]
		if side == 1:
			pair = ["itsuki", "shihou"]
		_kit = Kit.new(pair)
		_view = MatchView.new()
		root.add_child(_view)
		_view.build(_kit.rules)
		if _view.model(side) == null:
			print("SKIPPED: the private art is not here, so nothing was measured or checked")
			quit()
			return
		var moves: Dictionary = _kit.rules.fighters[side].moves
		var cases: Array = Array(only) if not only.is_empty() else moves.keys() + Shot.STATES.keys()
		for name: String in cases:
			_case(side, name, moves.get(name, {}))
		_view.queue_free()
		await process_frame
	_report()
	quit()


func _state(side: int, name: String, move: Dictionary, tick: int) -> Dictionary:
	var state: Dictionary = _kit.state.duplicate(true)
	state.tick += tick
	var apart: int = int(move.reach) + 2000 if not move.is_empty() else 27000
	for i: int in 2:
		state.fighters[i].x = apart if i == 1 else 0
		state.fighters[i].z = 0
		state.fighters[i].facing = 0 if i == 0 else int(Units.TURN) >> 1
	var fighter: Dictionary = state.fighters[side]
	fighter.action_tick = tick
	if not move.is_empty():
		fighter.action = "attack"
		fighter.attack = name
		fighter.attack_tick = tick
		if move.direction == "air":
			fighter.y = 6000
		elif move.direction == "up" and tick >= int(_kit.rules.combat.up_off_ground_from) \
				and tick <= int(move.start) + int(move.live) - 1:
			fighter.y = _kit.rules.combat.up_height
		return state
	fighter.action = name
	if name in ["walk", "run", "dash"]:
		# Both go, so that neither passes through the other.
		var gone: int = (tick if side == 0 else -tick) * (450 if name == "walk" else 1100)
		state.fighters[0].x += gone
		state.fighters[1].x += gone
	if name == "air":
		fighter.y = int(sin(PI * tick / 31.0) * 6000.0)
	return state


func _case(side: int, name: String, move: Dictionary) -> void:
	var total: int = int(move.total) if not move.is_empty() else int(Shot.STATES[name])
	var model: Node3D = _view.model(side)
	model.set_process(false)
	_view.model(1 - side).set_process(false) if _view.model(1 - side) != null else null
	model.reset()
	var older: Dictionary = _state(side, name, move, 1)
	var last: Array = []
	var last_tick: Array = []
	var steps: int = roundi(1.0 / _fine)
	for tick: int in range(1, total + 1):
		var state: Dictionary = _state(side, name, move, tick)
		_tick = tick
		for n: int in range(1, steps + 1):
			_view.draw_between(older, state, float(n) / steps)
			model.settle(_fine / 60.0)
			var now: Array = _measure(side, name)
			if not last.is_empty():
				_jump(name, 0, last, now)
			last = now
		if not last_tick.is_empty():
			_jump(name, 1, last_tick, last)
		last_tick = last
		older = state


# The model's and the stand-in's places of each part, in the fighter's space, and
# the worst of the columns noted.
func _measure(side: int, name: String) -> Array:
	var model: Node3D = _view.model(side)
	var rig: RefCounted = model.retarget.rig
	var joints: Dictionary = _view.body(side).call("joints")
	var floor_at: float = -model.position.y
	var placed: Transform3D = joints.staff
	var along: Vector3 = placed.basis.x.normalized()
	var half: float = float(joints.tip) + (joints.grips as Vector2).x
	var right: Vector3 = (joints.sword as Transform3D).origin
	# Where the stand-in draws its left claw: short of the grip when its arm is.
	var left: Vector3 = joints.off_hand
	var staff: Transform3D = model.staff.transform
	var ends: Array = [staff * Vector3(0.0, -0.9, 0.0), staff * Vector3(0.0, 0.9, 0.0)]
	var on_staff: float = 0.0
	if joints.free <= 0.0:
		var near: Vector3 = Geometry3D.get_closest_point_to_segment(rig.at("WeaponL"),
				placed.origin - along * half, placed.origin + along * half)
		on_staff = rig.at("WeaponL").distance_to(near) * 100.0
	var found: Array = [rig.at("WeaponR").distance_to(right) * 100.0,
			rig.at("WeaponL").distance_to(left) * 100.0, 0.0,
			maxf((ends[0] as Vector3).distance_to(placed.origin + along * half),
					(ends[1] as Vector3).distance_to(placed.origin - along * half)) * 100.0,
			rig.at("Head").distance_to((joints.head as Transform3D).origin) * 100.0, 0.0, 0.0, 0.0, 0.0, on_staff, 0.0]
	if joints.free <= 0.0:
		var shown: Vector3 = joints.off_hand
		found[10] = shown.distance_to(Geometry3D.get_closest_point_to_segment(shown,
				placed.origin - along * half, placed.origin + along * half)) * 100.0
	var mine: Array = []
	var theirs: Array = []
	for i: int in 2:
		var side_name: String = "Left" if i == 0 else "Right"
		var foot: Basis = (joints.feet[i] as Basis).orthonormalized()
		var sole: Vector3 = rig.at(side_name + "Foot") - foot.y * float(rig.rest(side_name + "Foot").y)
		found[2] = maxf(found[2], sole.distance_to((joints.ankles[i] as Vector3) - foot.y * 0.031) * 100.0)
		var thigh: Vector3 = rig.at(side_name + "LowerLeg") - rig.at(side_name + "UpperLeg")
		var shin: Vector3 = rig.at(side_name + "Foot") - rig.at(side_name + "LowerLeg")
		found[6] = maxf(found[6], rad_to_deg(thigh.signed_angle_to(shin, rig.turned(side_name + "UpperLeg").z)))
		# How far round from the stand-in's the elbow has bent, where both bend.
		var from: Vector3 = rig.at(side_name + "UpperArm")
		var to: Vector3 = rig.at(side_name + "Hand")
		var line: Vector3 = (to - from).normalized()
		var bent: Vector3 = rig.at(side_name + "LowerArm") - from
		bent -= line * bent.dot(line)
		var hand_shown: Vector3 = joints.off_hand if i == 0 else right
		var shown: Vector3 = (joints.elbows[i] as Vector3) - ((joints.shoulders[i] as Vector3) + hand_shown) * 0.5
		shown -= line * shown.dot(line)
		if bent.length() > 0.06 and shown.length() > 0.06:
			found[7] = maxf(found[7], rad_to_deg(bent.angle_to(shown)))
		var fingers: Vector3 = rig.at(side_name + "MiddleProximal") - to
		var wrist_bend: float = rad_to_deg((to - rig.at(side_name + "LowerArm")).angle_to(fingers))
		found[8] = maxf(found[8], wrist_bend)
		if wrist_bend > (_bent.get(name, Vector2.ZERO) as Vector2).x:
			_bent[name] = Vector2(wrist_bend, _tick)
	for bone: int in rig.skeleton.get_bone_count():
		var named: String = rig.skeleton.get_bone_name(bone)
		if named == "Root":
			continue
		var low: float = (floor_at - rig.at(named).y) * 100.0
		found[5] = maxf(found[5], low)
		if low > 2.0:
			var bones: Dictionary = _rows.get_or_add("low bones", {})
			var key: String = "%s %s" % [name, named]
			bones[key] = maxf(bones.get(key, 0.0), snappedf(low, 0.1))
	for end: Vector3 in ends:
		found[5] = maxf(found[5], (floor_at - end.y) * 100.0)
	var row: Array = _rows.get_or_add(name, [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0])
	for i: int in COLUMNS.size():
		row[i] = maxf(row[i], found[i])
	var lift: Vector3 = Vector3.UP * model.position.y
	mine = [rig.at("Hips"), rig.at("RightFoot"), rig.at("LeftFoot"), rig.at("WeaponR"),
			rig.at("WeaponL"), ends[0], ends[1], rig.at("Head")]
	theirs = [(joints.hips as Transform3D).origin, joints.ankles[1], joints.ankles[0], right,
			left, placed.origin + along * half,
			placed.origin - along * half, (joints.head as Transform3D).origin]
	for i: int in PARTS.size():
		mine[i] += lift
		theirs[i] += lift
	return [mine, theirs]


# The longest step of each part, fine (kind 0) or a whole tick (kind 1).
func _jump(name: String, kind: int, from: Array, to: Array) -> void:
	var row: Dictionary = _jumps.get_or_add(name, {})
	for i: int in PARTS.size():
		var key: String = "%s %s" % ["fine" if kind == 0 else "tick", PARTS[i]]
		var worst: Vector2 = row.get(key, Vector2.ZERO)
		row[key] = Vector2(maxf(worst.x, (from[0][i] as Vector3).distance_to(to[0][i]) * 100.0),
				maxf(worst.y, (from[1][i] as Vector3).distance_to(to[1][i]) * 100.0))


func _report() -> void:
	print("cm (knee and elbow and wrist in degrees), worst of both players. elbow: turned from the stand-in's")
	print("%-18s %s" % ["", " ".join(COLUMNS.map(func(c: String) -> String: return "%6s" % c))])
	for name: String in _rows:
		if name == "low bones":
			continue
		var cells: PackedStringArray = []
		for value: float in _rows[name]:
			cells.append("%6.1f" % value)
		print("%-18s %s" % [name, " ".join(cells)])
	var worst: Array = _bent.keys().filter(func(n: String) -> bool: return _bent[n].x > 100.0)
	print("wrists over 100 degrees (degrees at tick): ", ", ".join(worst.map(func(n: String) -> String:
		return "%s %.0f at %d" % [n, _bent[n].x, _bent[n].y])))
	print("bones more than 2 cm under the floor: ", _rows.get("low bones", {}))
	for i: int in 4:
		var over: int = _rows.keys().filter(func(n: String) -> bool:
			return n != "low bones" and _rows[n][i] > ALLOWED).size()
		print("cases with %s more than %.0f cm off: %d of %d" % [COLUMNS[i], ALLOWED, over,
				_rows.size() - (1 if _rows.has("low bones") else 0)])
	print("steps longer than the stand-in's by more than %.0f cm (model/stand-in, cm):" % EXTRA)
	for name: String in _jumps:
		var found: PackedStringArray = []
		for key: String in _jumps[name]:
			var step: Vector2 = _jumps[name][key]
			if step.x > step.y + EXTRA:
				found.append("%s %.0f/%.0f" % [key, step.x, step.y])
		if not found.is_empty():
			print("  %s: %s" % [name, ", ".join(found)])
