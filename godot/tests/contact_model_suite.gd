# On the finished models, a blow's burst lies on the body struck, no farther from
# what strikes than that comes to the body. With the private art only.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Lie := preload("res://tests/lie_rest_suite.gd")
const Art := preload("res://view/model/art.gd")
const MatchView := preload("res://view/match_view.gd")
const ModelContact := preload("res://view/model_contact.gd")
const Attacks := preload("res://sim/attacks.gd")

## The most a burst may miss by, in meters.
const MOST: float = 0.08
const SAMPLES: int = 40
## The drawn figure as bone to bone, and how thick.
const BODY: Array = [["Hips", "Spine", 0.15], ["Spine", "UpperChest", 0.15], ["UpperChest", "Neck", 0.12],
	["Neck", "Head", 0.09], ["Head", "Head", 0.13],
	["LeftUpperLeg", "LeftLowerLeg", 0.09], ["RightUpperLeg", "RightLowerLeg", 0.09],
	["LeftLowerLeg", "LeftFoot", 0.06], ["RightLowerLeg", "RightFoot", 0.06],
	["LeftUpperArm", "LeftLowerArm", 0.05], ["RightUpperArm", "RightLowerArm", 0.05],
	["LeftLowerArm", "LeftHand", 0.05], ["RightLowerArm", "RightHand", 0.05]]
const LEGS: Array = [["LeftLowerLeg", "LeftFoot"], ["LeftFoot", "LeftToes"],
	["RightLowerLeg", "RightFoot"], ["RightFoot", "RightToes"]]
## Who strikes, the move and with what. The first five were farthest out while the
## spot was read off the plain figures.
const CASES: Array = [["itsuki", "Reed Cutter", "weapon"], ["shihou", "Skyhook", "weapon"],
	["itsuki", "Rising Moon", "weapon"], ["shihou", "Shoulder Roll", "trunk"],
	["itsuki", "Heel", "legs"], ["itsuki", "First Wind", "weapon"],
	["itsuki", "Heaven Splitter", "weapon"], ["shihou", "Lazy Swing", "weapon"],
	["shihou", "Scratch", "arms"], ["itsuki", "Lee Side", "elbows"],
	["shihou", "Elbow Room", "elbows"], ["itsuki", "Threshold", "knees"],
	["shihou", "Knock Knock", "knees"], ["shihou", "Stub", "end"],
	["itsuki", "Short Answer", "pommel"]]

var _game: Node


func run(t: Check) -> void:
	if Art.manifest("itsuki").is_empty() or Art.manifest("shihou").is_empty():
		t.skip("art", "no private art, nothing to draw")
		return
	var before: bool = MatchView.models
	MatchView.models = true
	for case: Array in CASES:
		await _case(t, case[0], case[1], case[2])
	MatchView.models = before


func _case(t: Check, attacker: String, name: String, with: String) -> void:
	var other: String = "shihou" if attacker == "itsuki" else "itsuki"
	var scene := Lie.new()
	var close: bool = name in ["Lee Side", "Elbow Room", "Threshold", "Knock Knock", "Stub", "Short Answer"]
	await scene._open([attacker, other], 0.8 if close else 1.2)
	_game = scene._game
	var fighters: Array = _game.session.state.fighters
	var move: Dictionary = _game.session.rules.fighters[0].moves[name]
	Attacks.begin(fighters[0], fighters[1], name, true)
	var burst := Vector3.INF
	for i: int in int(move.total) + 5:
		await _tick()
		if _game.effects.last_kinds.any(func(k: String) -> bool: return k in ["hit", "counter", "launch"]):
			burst = _burst()
			break
	t.ok(burst.is_finite(), "%s lands and bursts" % name)
	if burst.is_finite():
		var on: float = _off_body(burst)
		t.ok(on <= MOST, "%s: the burst %.0f cm off the body struck" % [name, on * 100.0])
		var apart: float = INF
		var comes: float = INF
		var striking: Array = _striking(with)
		for part: Array in striking:
			apart = minf(apart, burst.distance_to(
					Geometry3D.get_closest_point_to_segment(burst, part[0], part[1])))
			for i: int in SAMPLES + 1:
				comes = minf(comes, maxf(_off_body((part[0] as Vector3).lerp(part[1], float(i) / SAMPLES)), 0.0))
		# With nothing to measure from, both stay at INF and would pass.
		t.ok(not striking.is_empty() and is_finite(apart) and is_finite(comes),
				"%s: what strikes is found" % name)
		t.ok(apart <= comes + MOST, "%s: the burst %.0f cm from what strikes, which comes to %.0f"
				% [name, apart * 100.0, comes * 100.0])
	await scene._close()


func _tick() -> void:
	var older: Dictionary = _game.session.state.duplicate(true)
	var none: Array[int] = [0, 0]
	_game.step(none)
	var state: Dictionary = _game.session.state
	_game.view.observe(state)
	_game.view.draw_between(older, state, 1.0)
	for i: int in 2:
		_game.view.model(i).set_process(false)
		_game.view.model(i).settle(1.0 / 60.0)
	_game.effects.frame(1.0 / 60.0, false, state, _game.session.rules)
	await (Engine.get_main_loop() as SceneTree).process_frame


# The small star on the spot.
func _burst() -> Vector3:
	for layer: RefCounted in _game.effects.effects.layers._pools["rich"]:
		if layer.active and layer.age <= 0.04 and int(layer.values.kind) == 0:
			return layer.node.global_position
	return Vector3.INF


func _bone(who: int, name: String) -> Vector3:
	var skeleton: Skeleton3D = _game.view.model(who).skeleton
	var id: int = skeleton.find_bone(name)
	if id < 0:
		return Vector3.INF
	return skeleton.global_transform * skeleton.get_bone_global_pose(id).origin


func _off_body(point: Vector3) -> float:
	var least: float = INF
	for limb: Array in BODY:
		var from: Vector3 = _bone(1, limb[0])
		var to: Vector3 = _bone(1, limb[1]) + Vector3.UP * (0.08 if limb[0] == limb[1] else 0.0)
		if from.is_finite() and to.is_finite():
			least = minf(least, point.distance_to(
					Geometry3D.get_closest_point_to_segment(point, from, to)) - float(limb[2]))
	return least


func _striking(with: String) -> Array:
	var bones: Array = []
	match with:
		"weapon":
			var blade: Array = _game.effects._blades[0]
			return [[blade[0].global_position, blade[1].global_position]]
		"end":
			var staff: Array = _game.effects._blades[0]
			var near: Vector3 = staff[0].global_position
			var far: Vector3 = staff[1].global_position
			return [[near, near], [far, far]]
		"pommel":
			var sword: Array = _game.effects._blades[0]
			var hilt: Vector3 = sword[0].global_position
			var back: Vector3 = (hilt - (sword[1].global_position as Vector3)).normalized()
			return [[hilt, hilt + back * ModelContact.POMMEL]]
		"legs":
			bones = LEGS
		"trunk":
			bones = [["Hips", "Spine"], ["Spine", "UpperChest"]]
		"arms":
			bones = [["LeftLowerArm", "LeftHand"], ["RightLowerArm", "RightHand"]]
		"elbows":
			bones = [["LeftLowerArm", "LeftLowerArm"], ["RightLowerArm", "RightLowerArm"]]
		"knees":
			bones = [["LeftLowerLeg", "LeftLowerLeg"], ["RightLowerLeg", "RightLowerLeg"]]
	var parts: Array = []
	for pair: Array in bones:
		var from: Vector3 = _bone(0, pair[0])
		var to: Vector3 = _bone(0, pair[1]) + Vector3.UP * (0.01 if pair[0] == pair[1] else 0.0)
		if from.is_finite() and to.is_finite():
			parts.append([from, to])
	return parts
