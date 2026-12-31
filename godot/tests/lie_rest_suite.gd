# A fallen fighter lies heavy: on its back or its side the body rests on the
# floor, and on the way down or up nothing jumps or passes through it. The
# measuring needs the private art with its numbers for lying.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Front := preload("res://modes/front.gd")
const MatchMode := preload("res://modes/match_mode.gd")
const MatchView := preload("res://view/match_view.gd")
const Art := preload("res://view/model/art.gd")
const Daze := preload("res://view/final/daze.gd")
const Loader := preload("res://data/loader.gd")
const InputWord := preload("res://sim/input_word.gd")
const Attacks := preload("res://sim/attacks.gd")
const Units := preload("res://view/units.gd")

## Into the floor no further than this is into the cloth; meters.
const SUNK: float = -0.015
## The furthest a joint may go in a tick of its own easing; meters.
const EASED: float = 0.18
## The staff fighter's right hand in a roll: his arm's way in moves it 0.33 in one
## tick with the staff's side as he lies, smoothly at tenths of a tick.
const ROLLED: float = 0.34
## On the way, an arm or the weapon goes no deeper than this; an elbow rolled
## over is under for a few ticks.
const DIPPED: float = -0.15
## The bones whose travel in a tick would show as a jump.
const WATCHED: Array[String] = ["Hips", "Head", "LeftHand", "RightHand", "LeftFoot", "RightFoot",
		"LeftLowerArm", "RightLowerArm", "LeftLowerLeg", "RightLowerLeg"]

var _game: MatchMode
var _front: Front
var _words: Array[int] = [0, 0]


func run(t: Check) -> void:
	# The toppled one settles only once the scene has it on the floor.
	var rules: Dictionary = Loader.load_rules().rules
	t.ok(not Daze.falling(Daze.LANDS - 1.0, rules, 1.75).down
			and Daze.falling(Daze.LANDS, rules, 1.75).down, "down only once the fall has landed")
	for names: Array in [["shihou", "itsuki"], ["itsuki", "shihou"]]:
		if not Art.manifest(names[1]).has("lie"):
			t.skip("art", "no art with a lying pose to rest in")
			return
	var models: bool = MatchView.models
	MatchView.models = true
	for names: Array in [["shihou", "itsuki"], ["itsuki", "shihou"]]:
		# Rolled out of before it has settled, and after.
		for roll: int in [4, 30]:
			var plain: Dictionary = await _knockdown(t, names, roll, false)
			var rested: Dictionary = await _knockdown(t, names, roll, true)
			# Settling and leaving the floor add no jump to what the pose does.
			for action: String in rested:
				var most: float = maxf(float(plain.get(action, 0.0)) * 1.15,
						ROLLED if action == "roll hand" else EASED)
				t.ok(rested[action] <= most, "%s, roll at %d: no jump in %s: %.3f m a tick, as posed %.3f"
						% [names[1], roll, action, rested[action], plain.get(action, 0.0)])
		await _toppled(t, names)
	MatchView.models = models


static func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _open(names: Array, apart: float) -> void:
	_front = Front.new()
	_front.save_folder = "user://lie_rest"
	DirAccess.make_dir_recursive_absolute(_front.save_folder)
	_tree().root.add_child(_front)
	_front.fighters.chosen.assign(names)
	_front.start("two")
	_game = _front.running
	_game.set_physics_process(false)
	_words = [0, 0]
	while _game.effects.warming:
		await _tree().process_frame
	# Each tick is stepped and drawn here, so that the clock on the wall has no say.
	_game.set_process(false)
	_game.session.state.phase = "fight"
	for i: int in 30:
		await _tick()
	_game.session.state.fighters[0].x = int(Units.METER * apart * -0.5)
	_game.session.state.fighters[1].x = int(Units.METER * apart * 0.5)
	for i: int in 30:
		await _tick()


# This fighter takes the other's legs away: a slide still knocks down, where
# most strikes only stagger.
func _sweep(attacker: int) -> void:
	var mine: Dictionary = _game.session.state.fighters[attacker]
	var slide: String = "Slide" if _game.session.rules.fighters[attacker].moves.has("Slide") \
			else "Baseball Slide"
	Attacks.begin(mine, _game.session.state.fighters[1 - attacker], slide, true)


func _close() -> void:
	_tree().root.remove_child(_front)
	_front.queue_free()
	await _tree().process_frame


func _tick() -> void:
	var older: Dictionary = _game.session.state.duplicate(true)
	var press: Array[int] = [_words[0], _words[1]]
	_game.step(press)
	var state: Dictionary = _game.session.state
	_game.view.observe(state)
	_game.view.draw_between(older, state, 1.0)
	for i: int in 2:
		_game.view.model(i).set_process(false)
		_game.view.model(i).settle(1.0 / 60.0)
	await _tree().process_frame


# Returns, by action, the furthest any watched bone went in one tick, from the
# landing until it stands again. roll is the tick of lying at which it rolls.
func _knockdown(t: Check, names: Array, roll: int, rests: bool) -> Dictionary:
	await _open(names, 1.4)
	var model: Node3D = _game.view.model(1)
	# Struck on his feet Shihou crumples on to his side, which crumple_model_suite
	# measures. A launch still lays him on his back, so the crumple is taken away
	# here and that rest is measured from a strike.
	if model.get("_lie").crumple != null:
		model.get("_lie").crumple = null
	if not rests:
		model.set("_lie", null)
	_sweep(0)
	await _tick()
	var last: Array[Vector3] = []
	var most: Dictionary = {}
	var lain: bool = false
	var checked: bool = false
	var deepest: float = 0.0
	for i: int in 300:
		var me: Dictionary = _game.session.state.fighters[1]
		_words[1] = InputWord.UP if roll > 0 and me.action == "lie" and int(me.action_tick) >= roll else 0
		await _tick()
		me = _game.session.state.fighters[1]
		var now: Array[Vector3] = _joints(model)
		lain = lain or me.action == "lie"
		if lain and last.size() == now.size():
			for k: int in now.size():
				var of: String = me.action + (" hand" if names[1] == "shihou" and WATCHED[k] == "RightHand" else "")
				most[of] = maxf(most.get(of, 0.0), now[k].distance_to(last[k]))
		last = now
		if rests and lain and (me.action != "lie" or int(me.action_tick) <= 10):
			var low: Dictionary = _lowest(model)
			for part: String in ["weapon", "arm L", "arm R"]:
				deepest = minf(deepest, low.get(part, 0.0))
		if me.action == "lie" and int(me.action_tick) == 30:
			_on_back(t, names[1], _lowest(model), rests)
			checked = true
		if lain and me.action == "idle":
			break
	t.ok(lain, "%s was knocked down" % names[1])
	# Rolled out of before tick 30 there is no rest to measure.
	t.ok(checked or (roll > 0 and roll < 30), "%s, roll at %d: its rest was measured" % [names[1], roll])
	t.ok(deepest >= DIPPED, "%s, roll at %d: arms and weapon stay above the floor: %.3f"
			% [names[1], roll, deepest])
	await _close()
	return most


func _on_back(t: Check, who: String, low: Dictionary, rests: bool) -> void:
	if not rests:
		# The control: without the numbers it lies as the pose has it.
		var hips: Skeleton3D = _game.view.model(1).skeleton
		var height: float = (hips.global_transform * hips.get_bone_global_pose(
				hips.find_bone("Hips")).origin).y
		t.ok(absf(height - 0.15) < 0.005, "%s without numbers lies as before: %.3f" % [who, height])
		return
	for bound: Array in [["hips", 0.02], ["back", 0.02], ["head", 0.03], ["heel L", 0.02],
			["heel R", 0.02], ["arm L", 0.025], ["shoulder L", 0.035], ["arm R", 0.02],
			["weapon", 0.035]]:
		var found: float = low.get(bound[0], 9.0)
		t.ok(found >= SUNK and found <= bound[1],
				"%s on its back, %s rests on the floor: %.3f" % [who, bound[0], found])


# Let past the Final Stroke, the beaten one topples onto its side.
func _toppled(t: Check, names: Array) -> void:
	await _open(names, 1.5)
	var state: Dictionary = _game.session.state
	state.wins = [2, 2]
	var loser: Dictionary = state.fighters[1]
	loser.health = 1
	loser.action = "stagger"
	loser.stun = 60
	Attacks.begin(state.fighters[0], loser,
			_game.session.rules.fighters[state.fighters[0].who].by_input["V"], true)
	var last: Array[Vector3] = []
	var most: float = 0.0
	var over: int = 0
	var sampled: bool = false
	for i: int in 800:
		await _tick()
		var phase: String = _game.session.state.phase
		if phase in ["closing", "over"]:
			var now: Array[Vector3] = _joints(_game.view.model(1))
			# Only while it settles: before that the topple is the scene's pose.
			if _game.view.model(1).get("_lie").weight > 0.0:
				for k: int in last.size():
					sampled = true
					most = maxf(most, now[k].distance_to(last[k]))
			last = now
		over += 1 if phase == "over" else 0
		if over > 90:
			break
	t.ok(sampled, "%s: the settling was sampled" % names[1])
	t.ok(most <= EASED, "%s settles on its side without a jump: %.3f m a tick" % [names[1], most])
	var low: Dictionary = _lowest(_game.view.model(1))
	low.knee = minf(low.get("shin R", 9.0), low.get("thigh R", 9.0))
	for bound: Array in [["hips", 0.02], ["shoulder R", 0.02], ["knee", 0.02], ["heel R", 0.02],
			["head", 0.055], ["arm R", 0.025], ["weapon", 0.04]]:
		var found: float = low.get(bound[0], 9.0)
		t.ok(found >= SUNK and found <= bound[1],
				"%s on its side, %s is on the floor: %.3f" % [names[1], bound[0], found])
	await _close()


static func _joints(model: Node3D) -> Array[Vector3]:
	var sk: Skeleton3D = model.get("skeleton")
	var found: Array[Vector3] = []
	for bone: String in WATCHED:
		found.append(sk.global_transform * sk.get_bone_global_pose(sk.find_bone(bone)).origin)
	return found


static func _part(bone: String) -> String:
	var side: String = " L" if bone.begins_with("Left") else " R"
	if bone.contains("Ponytail") or bone.contains("Lock"):
		return "hair"
	if bone.contains("Shoulder") or bone.contains("UpperArm"):
		return "shoulder" + side
	for part: String in ["Spine", "Chest", "Neck"]:
		if bone.contains(part):
			return "back"
	if bone == "Head":
		return "head"
	if bone == "Hips":
		return "hips"
	for pair: Array in [["UpperLeg", "thigh"], ["LowerLeg", "shin"], ["Foot", "heel"], ["Toe", "heel"],
			["LowerArm", "arm"], ["Hand", "arm"], ["Thumb", "arm"], ["Index", "arm"], ["Middle", "arm"],
			["Ring", "arm"], ["Little", "arm"]]:
		if bone.contains(pair[0]):
			return pair[1] + side
	return "other"


# The lowest point of each part of the body and of the weapon, above the floor:
# every vertex by the bone that moves it most, skinned as the shader would.
static func _lowest(model: Node3D) -> Dictionary:
	var sk: Skeleton3D = model.get("skeleton")
	var low: Dictionary = {}
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if not mesh.is_visible_in_tree():
			continue
		var skin: Skin = mesh.skin
		if skin == null:
			if mesh.get_parent() is BoneAttachment3D:
				continue
			for surface: int in mesh.mesh.get_surface_count():
				for point: Vector3 in mesh.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:
					low.weapon = minf(low.get("weapon", 9.0), (mesh.global_transform * point).y)
			continue
		var parts: Array[String] = []
		# The chest is part of the back, and counted by itself too.
		var chest: Array[bool] = []
		var poses: Array[Transform3D] = []
		for i: int in skin.get_bind_count():
			var bone: int = skin.get_bind_bone(i)
			if bone < 0:
				bone = sk.find_bone(skin.get_bind_name(i))
			parts.append(_part(sk.get_bone_name(bone)))
			chest.append(sk.get_bone_name(bone).ends_with("Chest"))
			poses.append(sk.global_transform * sk.get_bone_global_pose(bone) * skin.get_bind_pose(i))
		for surface: int in mesh.mesh.get_surface_count():
			var arrays: Array = mesh.mesh.surface_get_arrays(surface)
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var index: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
			var per: int = index.size() / points.size()
			for v: int in points.size():
				var height: float = 0.0
				var total: float = 0.0
				var most: int = v * per
				for k: int in range(v * per, v * per + per):
					if weights[k] > 0.0:
						height += weights[k] * (poses[index[k]] * points[v]).y
						total += weights[k]
					if weights[k] > weights[most]:
						most = k
				var part: String = parts[index[most]]
				low[part] = minf(low.get(part, 9.0), height / total)
				if chest[index[most]]:
					low.chest = minf(low.get("chest", 9.0), height / total)
	return low
