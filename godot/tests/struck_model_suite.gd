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
const Surface := preload("res://tests/struck_surface.gd")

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
## The ticks at which no part of the staff may be in him at all, by the model's
## own surface: before them the hand is still coming to it, after them it is the
## stance's own hold.
const CLEAR := Vector2i(2, 14)
const ARM: Array[String] = ["RightUpperArm", "RightLowerArm"]
## How far from the butt the arm is looked for: nearer the hand it is in the fist.
const PAST_HAND: float = 0.55
## The most the wrist of the carrying hand bends, and its fist's grip lies off
## the staff, in degrees.
const WRIST: float = 75.0
const GRIP: float = 25.0
## What he may be doing as the blow finds him: standing light on his feet, in
## the stance behind Guard, and walking. The hand is looked at out of each.
const MET: Array[String] = ["idle", "guard", "step"]


# A body that strikes with whatever it is told to.
class Striker extends Node3D:
	var at := Vector3.ZERO

	func strikers(_move: Dictionary) -> Array:
		return [[at, at]]


func run(t: Check) -> void:
	if Art.manifest("itsuki").is_empty() or Art.manifest("shihou").is_empty():
		t.skip("art", "no private art, nothing to draw")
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
		var surfaces: Array = []
		if model.staff != null:
			surfaces = [Surface.new(model), Surface.new(model, ARM)]
			var none: Array[String] = []
			t.ok(is_inf(Surface.new(model, none).deepest(Vector3.ZERO, Vector3.UP, 0.02).x),
					"a surface with nothing to measure does not say clear")
		var moves: Dictionary = rules.fighters[1 - who].moves
		for blow: String in moves:
			var move: Dictionary = moves[blow]
			if move.on_hit != "stagger" or move.kind in ["beam", "projectile"] \
					or int(move.get("scene", 0)) > 0:
				continue
			for way: float in [1.0, -1.0]:
				_blow(t, rules, who, blow, way, body, model, striker, surfaces)
		body.queue_free()
		model.queue_free()
		striker.free()
		await tree.process_frame


func _blow(t: Check, rules: Dictionary, who: int, blow: String, way: float, body: Node3D,
		model: ModelFighter, striker: Striker, surfaces: Array) -> void:
	var move: Dictionary = rules.fighters[1 - who].moves[blow]
	Struck.still = true
	if not surfaces.is_empty():
		for met: String in MET:
			var first: Array = _drawn(rules, who, blow, way, body, model, striker, [], met, 2)
			var taken := Vector2.ZERO
			for one: Dictionary in first:
				taken = taken.max(one.hand)
			t.ok(taken.x <= WRIST and taken.y <= GRIP, "%s on %s out of %s: the wrist %.0f, the grip %.0f at 0 and 1"
					% [blow, rules.fighters[who].name, met, taken.x, taken.y])
	var without: Array = _drawn(rules, who, blow, way, body, model, striker, [])
	Struck.still = false
	var with: Array = _drawn(rules, who, blow, way, body, model, striker, surfaces)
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
	if not surfaces.is_empty():
		var deep := Vector2(-1.0, -1.0)
		for tick: int in range(CLEAR.x, mini(CLEAR.y + 1, with.size())):
			deep = deep.max(with[tick].surface)
		var held := Vector2.ZERO
		for tick: int in mini(CLEAR.y + 1, with.size()):
			held = held.max(with[tick].hand)
		# Far from him at some ticks, but not at all of them.
		for surface: RefCounted in surfaces:
			t.ok(surface.measured > 0, label + ": nothing of him was found to measure")
			surface.measured = 0
		t.ok(held.x <= WRIST and held.y <= GRIP,
				"%s: the wrist %.0f, the grip %.0f off the staff" % [label, held.x, held.y])
		t.ok(deep.x <= INSIDE and deep.y <= INSIDE,
				"%s: the staff %.1f cm into him, %.1f into his arm" % [label, deep.x * 100.0, deep.y * 100.0])
	t.ok(with[0].bouncing, label + ": the bounce is going as it lands")
	if move.height != "high" or Struck.RISING.has(blow):
		return
	var turned: Basis = (with[0].head as Basis) * (without[0].head as Basis).inverse()
	var yaw: float = rad_to_deg(turned.get_euler().y)
	t.ok(yaw * way < -8.0, "%s: the head %.0f round on the first tick" % [label, yaw])


# What is drawn at every tick of the stagger, after standing a while.
func _drawn(rules: Dictionary, who: int, blow: String, way: float, body: Node3D,
		model: ModelFighter, striker: Striker, surfaces: Array, met: String = "idle",
		ticks: int = -1) -> Array:
	var fighter: Dictionary = Match.new_state(rules).fighters[who]
	fighter.facing = 0
	var other := {"who": 1 - who, "attack": "", "attack_tick": 0, "long": 0}
	model.retarget.reset()
	model.bouncing.bounce.reset()
	fighter.action = met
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
	for tick: int in (int(fighter.stun) if ticks < 0 else ticks):
		fighter.action_tick = tick
		_draw(rules, fighter, other, float(tick), float(STOOD + tick), body, model, striker)
		out.append(_measured(model, surfaces if tick >= CLEAR.x and tick <= CLEAR.y else []))
	return out


func _draw(rules: Dictionary, fighter: Dictionary, other: Dictionary, time: float,
		clock: float, body: Node3D, model: ModelFighter, striker: Striker) -> void:
	body.call("pose", fighter, rules, time, 0.0, {})
	model.retarget.lunge.see(fighter, time, other, striker, rules)
	model.follow(body.call("joints"), fighter, {}, clock, 0.0)


func _measured(model: ModelFighter, surfaces: Array) -> Dictionary:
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
	# The butt is the end the hand is nearer to the other side of.
	var hand: Vector3 = at.call("WeaponR")
	var butt: Vector3 = a if hand.distance_to(a) < hand.distance_to(b) else b
	var tip: Vector3 = b if butt == a else a
	var carried := Vector2.ZERO
	if model.staff != null:
		var across: Vector3 = at.call("RightIndexProximal") - at.call("RightLittleProximal")
		var off: float = across.angle_to(tip - butt)
		carried = Vector2(rad_to_deg((at.call("RightMiddleProximal") - at.call("RightHand")).angle_to(
				at.call("RightHand") - at.call("RightLowerArm"))), rad_to_deg(minf(off, PI - off)))
	var surface := Vector2(-1.0, -1.0)
	if not surfaces.is_empty():
		var radius: float = minf(box.size.x, box.size.z) * 0.5
		surface = Vector2(surfaces[0].deepest(butt, tip, radius).x,
				surfaces[1].deepest(butt, butt.lerp(tip, PAST_HAND / butt.distance_to(tip)), radius).x)
	return {"parts": parts, "head": head, "surface": surface, "hand": carried,
			"bouncing": model.bouncing.moved != Transform3D.IDENTITY}
