# How far a drawn blow is from the other's skin, on the finished models. Not a suite.
extends RefCounted

const Match := preload("res://sim/match.gd")
const Attacks := preload("res://sim/attacks.gd")
const InputWord := preload("res://sim/input_word.gd")
const FlashScene := preload("res://tests/flash_scene.gd")

## What a blow may be aimed at: arms and hands are no target.
const BODY: Array[String] = ["Hips", "Spine", "Chest", "UpperChest", "Neck", "Head",
		"LeftShoulder", "RightShoulder", "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg",
		"RightLowerLeg", "LeftFoot", "RightFoot"]
const HEAD: Array[String] = ["Head", "Neck"]
const TRUNK: Array[String] = ["Hips", "Spine", "Chest", "UpperChest", "LeftShoulder",
		"RightShoulder"]
## The most striking points and the most ticks looked at.
const POINTS: int = 150
const TICKS: int = 130
## Ticks stood before a blow, for what hangs from them to come to rest.
const SETTLE: int = 30

var scene: Node
var _tree: SceneTree
## Each mesh surface as read once: points, normals, bones, weights and the
## dominant bone of each vertex.
var _read: Dictionary = {}


func open(names: Array) -> void:
	_tree = Engine.get_main_loop() as SceneTree
	scene = (load("res://modes/versus.tscn") as PackedScene).instantiate()
	scene.fighters.assign(names)
	_tree.root.add_child(scene)
	scene.session.rules.combat.endless = 1
	scene.set_physics_process(false)
	while scene.effects.warming:
		await _tree.process_frame
	scene.set_process(false)
	for i: int in 2:
		var model: Node3D = scene.view.model(i)
		model.set_process(false)
		model.call("reset")


## Both this far apart again, as if the fight had just begun, and stood a little.
func reset(gap: float) -> void:
	scene.effects.clear()
	scene.session.state = placed(gap)
	scene._older = scene.session.state.duplicate(true)
	for i: int in 2:
		scene.view.model(i).call("reset")
	for i: int in SETTLE:
		tick()


func close() -> void:
	scene.queue_free()
	await _tree.process_frame


## Both this far apart, the fight begun.
func placed(gap: float) -> Dictionary:
	var state: Dictionary = Match.new_state(scene.session.rules)
	state.phase = "fight"
	var half: int = roundi(gap * 5000.0)
	state.fighters[0].x = -half
	state.fighters[1].x = half
	return state


func begin(state: Dictionary, seat: int, name: String, own: Array) -> void:
	if own.is_empty():
		Attacks.begin(state.fighters[seat], state.fighters[1 - seat], name, true)


func words(own: Array, tick: int, seat: int) -> Array:
	var out: Array = [0, 0]
	out[seat] = FlashScene._word(own, tick, seat == 1)
	return out


## The farthest it lands from, by the rules alone, to 5 cm; -1 if never.
func edge(seat: int, name: String, own: Array) -> float:
	var gap: float = 4.0
	while gap > 0.8 and not _lands(gap, seat, name, own):
		gap -= 0.25
	if gap <= 0.8:
		return -1.0
	for more: float in [0.2, 0.15, 0.1, 0.05]:
		if gap + more <= 4.0 and _lands(gap + more, seat, name, own):
			return gap + more
	return gap


func _lands(gap: float, seat: int, name: String, own: Array) -> bool:
	var state: Dictionary = placed(gap)
	begin(state, seat, name, own)
	for i: int in TICKS:
		if hit(Match.advance(state, scene.session.rules, words(own, i, seat)), seat):
			return true
	return false


static func hit(events: Array, seat: int) -> bool:
	return events.any(func(event: Dictionary) -> bool:
			return event.kind in ["hit", "counter", "launch"] and int(event.who) == seat)


# A tick of the match as it is drawn, with no picture made and none waited for.
func tick(input: Array = [0, 0]) -> Array:
	var events: Array = Match.advance(scene.session.state.duplicate(true), scene.session.rules, input)
	scene.step(input)
	scene.view.draw_between(scene._older, scene.session.state, 1.0)
	for i: int in 2:
		scene.view.model(i).call("settle", 1.0 / 60.0)
	return events


func bone(model: Node3D, name: String) -> Vector3:
	var skeleton: Skeleton3D = model.get("skeleton")
	return skeleton.to_global(skeleton.get_bone_global_pose(skeleton.find_bone(name)).origin)


## The angle at the right knee, in degrees; 180 is a straight leg.
func knee(model: Node3D) -> float:
	var at: Vector3 = bone(model, "RightLowerLeg")
	return rad_to_deg((bone(model, "RightUpperLeg") - at).angle_to(bone(model, "RightFoot") - at))


## The points that do the striking: a sword's blade, the skin about the knee, or
## the skin of the named bones.
func strikers(model: Node3D, parts: Array) -> Array[Vector3]:
	var out: Array[Vector3] = []
	if parts == ["blade"]:
		var held: RefCounted = model.get("retarget")
		for i: int in 60:
			out.append(model.to_global((held.grip as Vector3).lerp(held.point, i / 59.0)))
		return out
	var about: bool = parts == ["knee"]
	var middle: Vector3 = bone(model, "RightLowerLeg") if about else Vector3.ZERO
	for one: Array in skinned(model, ["RightLowerLeg", "RightUpperLeg"] if about else parts):
		if not about or (one[0] as Vector3).distance_to(middle) < 0.12:
			out.append(one[0])
	return out


## How far the nearest of the points is from the skin of the named bones, in
## meters; negative is inside. 9 when nothing is near.
func gap(points: Array[Vector3], target: Node3D, parts: Array[String]) -> float:
	var skin: Array = skinned(target, parts)
	var middle := Vector3.ZERO
	for p: Vector3 in points:
		middle += p / points.size()
	var nearest: float = INF
	for one: Array in skin:
		nearest = minf(nearest, middle.distance_to(one[0]))
	skin = skin.filter(func(one: Array) -> bool: return middle.distance_to(one[0]) < nearest + 0.6)
	var best: float = 9.0
	for i: int in range(0, points.size(), maxi(1, points.size() / POINTS)):
		best = minf(best, _from(points[i], skin))
	return best


# The five nearest of the skin say which side of it the point is on.
func _from(p: Vector3, skin: Array) -> float:
	var far := PackedFloat32Array()
	var found: Array = []
	for one: Array in skin:
		var away: float = p.distance_squared_to(one[0])
		if found.size() == 5 and away >= far[4]:
			continue
		var j: int = far.bsearch(away)
		far.insert(j, away)
		found.insert(j, one)
		if found.size() > 5:
			far.resize(5)
			found.pop_back()
	if found.is_empty():
		return 9.0
	var out: float = sqrt(far[0])
	if out >= 0.08:
		return out
	var sides: Array = found.map(func(one: Array) -> float: return (p - (one[0] as Vector3)).dot(one[1]))
	sides.sort()
	return -out if sides[sides.size() / 2] < 0.0 else out


## [point, normal] of the drawn skin whose first bone is in parts, hair left out.
func skinned(model: Node3D, parts: Array) -> Array:
	var skeleton: Skeleton3D = model.get("skeleton")
	var out: Array = []
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var skin: Skin = mesh.skin
		if skin == null or not mesh.is_visible_in_tree() or str(mesh.name).contains("Hair"):
			continue
		var poses: Array[Transform3D] = []
		var names: Array[String] = []
		for i: int in skin.get_bind_count():
			var at: int = skin.get_bind_bone(i)
			if at < 0:
				at = skeleton.find_bone(skin.get_bind_name(i))
			names.append(skeleton.get_bone_name(at))
			poses.append(skeleton.global_transform * skeleton.get_bone_global_pose(at) * skin.get_bind_pose(i))
		for surface: int in mesh.mesh.get_surface_count():
			var key: String = "%d %d" % [mesh.mesh.get_instance_id(), surface]
			if not _read.has(key):
				var arrays: Array = mesh.mesh.surface_get_arrays(surface)
				var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
				var shares: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
				_read[key] = [arrays[Mesh.ARRAY_VERTEX], arrays[Mesh.ARRAY_NORMAL], bones, shares,
						_most(bones, shares, bones.size() / (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())]
			var points: PackedVector3Array = _read[key][0]
			var normals: PackedVector3Array = _read[key][1]
			var index: PackedInt32Array = _read[key][2]
			var weights: PackedFloat32Array = _read[key][3]
			var most: PackedInt32Array = _read[key][4]
			var per: int = index.size() / points.size()
			for v: int in points.size():
				if not names[most[v]] in parts:
					continue
				var at := Vector3.ZERO
				var facing := Vector3.ZERO
				for k: int in range(v * per, v * per + per):
					if weights[k] > 0.0:
						at += weights[k] * (poses[index[k]] * points[v])
						facing += weights[k] * (poses[index[k]].basis * normals[v])
				out.append([at, facing.normalized()])
	return out


static func _most(index: PackedInt32Array, weights: PackedFloat32Array, per: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	for v: int in index.size() / per:
		var most: int = v * per
		for k: int in range(v * per, v * per + per):
			if weights[k] > weights[most]:
				most = k
		out.append(index[most])
	return out
