# The ruler the reach suites measure with tells inside from outside at any depth:
# points set 5, 10 and 15 cm in and out from the outer skin of a chest and a head, and
# points that must not flip. Held against the winding number, worked out from the
# same triangles the slow way. With the private art only.
extends RefCounted

const Kit := preload("res://tests/reach_kit.gd")
const Art := preload("res://view/model/art.gd")
const MatchView := preload("res://view/match_view.gd")

const NAMES: Array[String] = ["itsuki", "shihou"]


func run(t: RefCounted) -> void:
	if Art.manifest("itsuki").is_empty() or Art.manifest("shihou").is_empty():
		t.skip("art", "nothing to measure")
		return
	var models: bool = MatchView.models
	MatchView.models = true
	var kit := Kit.new()
	await kit.open(NAMES)
	kit.reset(2.0)
	for seat: int in 2:
		_figure(t, kit, seat)
	await kit.close()
	MatchView.models = models


func _figure(t: RefCounted, kit: Kit, seat: int) -> void:
	var who: String = NAMES[seat]
	var model: Node3D = kit.scene.view.model(seat)
	var faces: PackedVector3Array = kit.figure(model).faces
	var parts: Array[String] = Kit.HEAD + Kit.TRUNK
	var wrong: Array[String] = []
	var short: Array[String] = []
	var deepest: float = 0.0
	for bone: String in ["Chest", "Head"]:
		var from: Vector3 = kit.bone(model, bone) + (Vector3(0.0, 0.05, 0.0) if bone == "Head" else Vector3.ZERO)
		var found: int = 0
		for way: Array in [["front", Vector3.RIGHT], ["back", Vector3.LEFT], ["one side", Vector3.BACK],
				["other side", Vector3.FORWARD]]:
			var skin: float = _skin_along(faces, from, way[1])
			# Shihou's head is open at the back, under the hair.
			if skin < 0.03:
				continue
			found += 1
			for k: int in [-15, -10, -5, 5, 10, 15]:
				var p: Vector3 = from + (way[1] as Vector3) * (skin + k / 100.0)
				var held: bool = absf(_winding(faces, p)) > 0.5
				var got: float = kit.gap([p], model, parts)
				if held and k == -5:
					short.append_array([] if got <= -0.025 and got >= -0.055 else
							["%s %s reads %.1f" % [bone, way[0], got * 100.0]])
				if held and k == -10:
					deepest = minf(deepest, got)
				# Right at the skin of a fold too little is left to judge. Held
				# from the far side of the skin, it is in another part: an arm
				# or a tail, which these parts read as outside.
				if absf(got) > 0.015 and (got < 0.0) != held and not (held and k > 0):
					wrong.append("%s %s %+d reads %.1f" % [bone, way[0], k, got * 100.0])
		t.ok(found >= 3, "%s: the skin of the %s is found %d ways" % [who, bone, found])
	t.ok(wrong.is_empty(), "%s: inside and outside are told apart; %s" % [who, wrong])
	t.ok(short.is_empty(), "%s: a point 5 cm in reads 2.5 to 5.5; %s" % [who, short])
	# A chest is some 18 cm through and a head less, so 10 cm in from one side is
	# nearer the other: no point in them is much more than 10 cm from the skin.
	t.ok(deepest <= -0.09 and deepest >= -0.105,
			"%s: the deepest of the points 10 cm in reads %.1f" % [who, deepest * 100.0])
	for side: String in ["Left", "Right"]:
		var arm: Vector3 = kit.bone(model, side + "UpperArm")
		var elbow: Vector3 = kit.bone(model, side + "LowerArm")
		var between: Vector3 = arm.lerp(elbow, 0.6).lerp(kit.bone(model, "Chest"), 0.3)
		var got: float = kit.gap([between], model, parts)
		t.ok((got < 0.0) == (absf(_winding(faces, between)) > 0.5),
				"%s: between the %s arm and the trunk reads %.1f" % [who, side, got * 100.0])
		# Inside the figure, but the way out is not through the head or trunk.
		var thigh: Vector3 = kit.bone(model, side + "UpperLeg").move_toward(kit.bone(model, side + "LowerLeg"), 0.25)
		got = kit.gap([thigh], model, parts)
		t.ok(got > 0.0, "%s: in the %s thigh the head and trunk read %.1f" % [who, side, got * 100.0])
		var over: float = kit.gap([kit.bone(model, "Head") + Vector3(0.0, 0.4, 0.0)], model, parts)
		t.ok(over > 0.05, "%s: well over the head reads %.1f" % [who, over * 100.0])
	# In an arm is not in the trunk that it hangs from.
	for side: String in ["Left", "Right"]:
		var bone: Vector3 = kit.bone(model, side + "LowerArm").lerp(kit.bone(model, side + "Hand"), 0.5)
		var got: float = kit.gap([bone], model, Kit.TRUNK)
		t.ok(got > 0.0, "%s: in the %s forearm the trunk reads %.1f" % [who, side, got * 100.0])
		bone = kit.bone(model, side + "UpperArm").lerp(kit.bone(model, side + "LowerArm"), 0.6)
		got = kit.gap([bone], model, Kit.TRUNK)
		t.ok(got > 0.0, "%s: in the %s upper arm the trunk reads %.1f" % [who, side, got * 100.0])
	# Round the head and shoulders, clear of the skin: beside, before, behind.
	var held: Array[String] = []
	for dx: int in [-15, 0, 15]:
		for dy: int in [-15, -5, 5]:
			for dz: int in [-20, -15, 15, 20]:
				var p: Vector3 = kit.bone(model, "Head") + Vector3(dx, dy, dz) / 100.0
				var got: float = kit.gap([p], model, parts)
				if got < -0.01 and absf(_winding(faces, p)) < 0.5:
					held.append("(%d %d %d) %.1f" % [dx, dy, dz, got * 100.0])
	t.ok(held.is_empty(), "%s: nothing round the head is taken for inside; %s" % [who, held])
	# Over the open edge of the trunk, the neck is inside and is the head's.
	var neck: Vector3 = kit.bone(model, "Neck").lerp(kit.bone(model, "Head"), 0.3)
	var head: float = kit.gap([neck], model, Kit.HEAD)
	var trunk: float = kit.gap([neck], model, Kit.TRUNK)
	t.ok(minf(head, trunk) < -0.02, "%s: the middle of the neck reads %.1f" % [who, minf(head, trunk) * 100.0])


# How far out from a bone the outermost skin is, one way.
static func _skin_along(faces: PackedVector3Array, from: Vector3, way: Vector3) -> float:
	var farthest: float = 0.0
	for t: int in faces.size() / 3:
		var hit: Variant = Geometry3D.ray_intersects_triangle(from, way, faces[3 * t], faces[3 * t + 1], faces[3 * t + 2])
		if hit != null and from.distance_to(hit) < 0.2:
			farthest = maxf(farthest, from.distance_to(hit))
	return farthest


static func _winding(faces: PackedVector3Array, p: Vector3) -> float:
	var total: float = 0.0
	for t: int in faces.size() / 3:
		var a: Vector3 = faces[3 * t] - p
		var b: Vector3 = faces[3 * t + 1] - p
		var c: Vector3 = faces[3 * t + 2] - p
		var la: float = a.length()
		var lb: float = b.length()
		var lc: float = c.length()
		total += 2.0 * atan2(a.dot(b.cross(c)), la * lb * lc + a.dot(b) * lc + b.dot(c) * la + c.dot(a) * lb)
	return total / (4.0 * PI)
