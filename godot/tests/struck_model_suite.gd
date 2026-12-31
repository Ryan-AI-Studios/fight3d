# On the finished models, with the bounce standing: a light blow to the face has
# the head turning from the first tick, and no light blow leaves a fighter's own
# weapon deeper in him than it would be without. With the private art only.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Loader := preload("res://data/loader.gd")
const Match := preload("res://sim/match.gd")
const Bodies := preload("res://view/bodies.gd")
const Art := preload("res://view/model/art.gd")
const ModelFighter := preload("res://view/model/model_fighter.gd")
const Struck := preload("res://view/model/struck.gd")
const Units := preload("res://view/units.gd")

## Neck and trunk as rods between two bones, and how thick.
const PARTS: Array = [["Hips", "Spine", 0.11], ["Spine", "Chest", 0.11],
		["Chest", "UpperChest", 0.11], ["UpperChest", "Neck", 0.09], ["Neck", "Head", 0.05],
		["UpperChest", "LeftUpperArm", 0.07], ["UpperChest", "RightUpperArm", 0.07]]
## The head as a ball over its bone.
const HEAD_UP: float = 0.09
const HEAD_ROUND: float = 0.095
## The most a weapon may be inside him, or past where it is without the blow.
const INSIDE: float = 0.01
const SPARE: float = 0.005
## Ticks standing first, long enough for the bounce to be going.
const STOOD: int = 40


# A body that strikes with whatever it is told to.
class Striker extends Node3D:
	var at := Vector3.ZERO

	func strikers(_move: Dictionary) -> Array:
		return [[at, at]]


func run(t: Check) -> void:
	if Art.manifest("itsuki").is_empty() or Art.manifest("shihou").is_empty():
		t.ok(true, "no private art, nothing to draw")
		return
	var tree := Engine.get_main_loop() as SceneTree
	var rules: Dictionary = Loader.load_rules(["itsuki", "shihou"] as Array[String]).rules
	for who: int in 2:
		var name: String = rules.fighters[who].name
		var height: float = float(rules.fighters[who].height) / Units.METER
		var body: Node3D = Bodies.make(name, height, who)
		var model := ModelFighter.new()
		var striker := Striker.new()
		tree.root.add_child(body)
		tree.root.add_child(model)
		# It is drawn by hand here: its own frames would go looking for a match.
		model.set_process(false)
		await tree.process_frame
		model.build(Art.manifest(name.to_lower()), height, Bodies.shade(name, who), who)
		var moves: Dictionary = rules.fighters[1 - who].moves
		for blow: String in moves:
			var move: Dictionary = moves[blow]
			if move.on_hit != "stagger" or move.kind in ["beam", "projectile"] \
					or int(move.get("scene", 0)) > 0:
				continue
			for way: float in [1.0, -1.0]:
				_blow(t, rules, who, blow, way, body, model, striker)
		body.queue_free()
		model.queue_free()
		striker.free()
		await tree.process_frame


func _blow(t: Check, rules: Dictionary, who: int, blow: String, way: float, body: Node3D,
		model: ModelFighter, striker: Striker) -> void:
	var move: Dictionary = rules.fighters[1 - who].moves[blow]
	Struck.still = true
	var without: Array = _drawn(rules, who, blow, way, body, model, striker)
	Struck.still = false
	var with: Array = _drawn(rules, who, blow, way, body, model, striker)
	var label: String = "%s on %s, way %d" % [blow, rules.fighters[who].name, way]
	var most: float = 0.0
	var where: String = ""
	for tick: int in with.size():
		var now: Dictionary = with[tick].parts
		for part: String in now:
			var over: float = float(now[part]) - maxf(INSIDE, float(without[tick].parts[part]))
			if over > most:
				most = over
				where = "%s at %d" % [part, tick]
	t.ok(most <= SPARE, "%s: the weapon %.1f cm further in, %s" % [label, most * 100.0, where])
	t.ok(with[0].bouncing, label + ": the bounce is going as it lands")
	if move.height != "high" or Struck.RISING.has(blow):
		return
	var turned: Basis = (with[0].head as Basis) * (without[0].head as Basis).inverse()
	var yaw: float = rad_to_deg(turned.get_euler().y)
	t.ok(yaw * way < -8.0, "%s: the head %.0f round on the first tick" % [label, yaw])


# What is drawn at every tick of the stagger, after standing a while.
func _drawn(rules: Dictionary, who: int, blow: String, way: float, body: Node3D,
		model: ModelFighter, striker: Striker) -> Array:
	var fighter: Dictionary = Match.new_state(rules).fighters[who]
	fighter.facing = 0
	var other := {"who": 1 - who, "attack": "", "attack_tick": 0, "long": 0}
	model.retarget.reset()
	model.bouncing.bounce.reset()
	for tick: int in STOOD:
		fighter.action_tick = tick
		_draw(rules, fighter, other, float(tick), float(tick), body, model, striker)
	other.attack = blow
	other.attack_tick = 1
	striker.at = Vector3(0.0, 1.5, 0.0)
	model.retarget.lunge.see(fighter, 0.0, other, striker, rules)
	other.attack_tick = 2
	striker.at = Vector3(0.0, 1.5, way)
	fighter.action = "stagger"
	fighter.stun = int(rules.fighters[1 - who].moves[blow].hit_stun)
	var out: Array = []
	for tick: int in int(fighter.stun):
		fighter.action_tick = tick
		_draw(rules, fighter, other, float(tick), float(STOOD + tick), body, model, striker)
		out.append(_measured(model))
	return out


func _draw(rules: Dictionary, fighter: Dictionary, other: Dictionary, time: float,
		clock: float, body: Node3D, model: ModelFighter, striker: Striker) -> void:
	body.call("pose", fighter, rules, time, 0.0, {})
	model.retarget.lunge.see(fighter, time, other, striker, rules)
	model.follow(body.call("joints"), fighter, {}, clock, 0.0)


func _measured(model: ModelFighter) -> Dictionary:
	var sk: Skeleton3D = model.skeleton
	var at := func(bone: String) -> Vector3:
		return sk.global_transform * sk.get_bone_global_pose(sk.find_bone(bone)).origin
	var weapon: MeshInstance3D = model.staff if model.staff != null else model.weapon
	var box: AABB = weapon.mesh.get_aabb()
	var axis: int = box.get_longest_axis_index()
	var a: Vector3 = box.get_center()
	var b: Vector3 = a
	a[axis] = box.position[axis]
	b[axis] = box.end[axis]
	a = weapon.global_transform * a
	b = weapon.global_transform * b
	var head: Basis = (sk.global_transform.basis
			* sk.get_bone_global_pose(sk.find_bone("Head")).basis).orthonormalized()
	var mid: Vector3 = at.call("Head") + head.y * HEAD_UP
	var rods: Array = [["head", mid, mid + head.y * 0.001, HEAD_ROUND]]
	for part: Array in PARTS:
		rods.append([part[0] + "-" + part[1], at.call(part[0]), at.call(part[1]), part[2]])
	var parts: Dictionary = {}
	for rod: Array in rods:
		var near: PackedVector3Array = Geometry3D.get_closest_points_between_segments(
				a, b, rod[1], rod[2])
		parts[rod[0]] = float(rod[3]) - near[0].distance_to(near[1])
	return {"parts": parts, "head": head, "bouncing": model.bouncing.moved != Transform3D.IDENTITY}
