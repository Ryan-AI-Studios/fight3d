# The staff fighter's finished pose, tail and sash follow his stand-in. The
# skeleton here is made up: no art is needed. The real model is checked by
# measure_shihou.gd, with the art.
extends RefCounted

## An arm just past where a shoulder starts to rise, in radians.
const LIFTED: float = 0.9
const Check := preload("res://tests/check.gd")
const ModelSuite := preload("res://tests/model_suite.gd")
const Loader := preload("res://data/loader.gd")
const Match := preload("res://sim/match.gd")
const Bodies := preload("res://view/bodies.gd")
const Rig := preload("res://view/model/rig.gd")
const StaffPose := preload("res://view/monkey/model_staff.gd")
const Tail := preload("res://view/monkey/model_tail.gd")
const Sash := preload("res://view/monkey/model_sash.gd")


func run(t: Check) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var rules: Dictionary = Loader.load_rules(["shihou", "itsuki"] as Array[String]).rules
	var state: Dictionary = Match.new_state(rules)
	var stand: Node3D = Bodies.make("Shihou", 1.55, 0)
	var holder := Node3D.new()
	var inner := Node3D.new()
	var skeleton: Skeleton3D = _skeleton()
	tree.root.add_child(holder)
	holder.add_child(inner)
	inner.add_child(skeleton)
	await tree.process_frame
	var rig := Rig.new(skeleton, 1.0)
	var hold := Basis(Vector3.RIGHT, -PI * 0.5)
	var model := StaffPose.new(rig, 1.55, hold, {}, hold)
	var tail := Tail.new(rig)
	var fighter: Dictionary = state.fighters[0]
	for action: String in ["idle", "guard", "duck", "fall", "lie"]:
		fighter.action = action
		model.reset()
		tail.reset()
		for tick: int in range(1, 25):
			fighter.action_tick = tick
			stand.call("pose", fighter, rules, float(tick), 0.0, {})
			var joints: Dictionary = stand.call("joints")
			model.state(action, float(tick), {}, float(tick))
			model.apply(joints, 0.0)
			tail.settle(joints, 1.0 / 60.0, 0.0)
			Sash.lay(skeleton, 0.0)
		var joints: Dictionary = stand.call("joints")
		var placed: Transform3D = joints.staff
		var along: Vector3 = placed.basis.x.normalized()
		t.ok(model.staff.origin.distance_to(placed.origin) < 0.001
				and (-model.staff.basis.y.normalized()).dot(along) > 0.999,
				action + ": the staff lies where the stand-in's does")
		var half: float = float(joints.tip) + (joints.grips as Vector2).x
		# Lying, the made-up arms are too short for the far hand.
		var hands: Array = ["WeaponR"] if action in ["fall", "lie"] else ["WeaponL", "WeaponR"]
		for bone: String in hands:
			var near: Vector3 = Geometry3D.get_closest_point_to_segment(rig.at(bone),
					placed.origin - along * half, placed.origin + along * half)
			t.ok(rig.at(bone).distance_to(near) < 0.03, "%s: %s is on the staff" % [action, bone])
		# The bones themselves, not only the points asked of them.
		var low: float = 1.0
		for i: int in range(1, 16):
			var at: Vector3 = rig.at("Tail%d" % (i + 1))
			low = minf(low, at.y)
			t.ok(at.distance_to(tail.points[i]) < 0.005,
					"%s: tail bone %d is where its point is" % [action, i + 1])
		t.ok(low > 0.0, action + ": the tail stays off the floor")
		for i: int in range(1, 5):
			t.ok(rig.at("SashEnd%d" % i).y > -0.01, "%s: sash end %d is not under the floor" % [action, i])
	_low_knee(t, model, rig, stand, fighter, rules)
	_tail_edges(t)
	_high_arm(t, model, rig)
	holder.free()
	stand.free()
	await tree.process_frame


# A stand-in crouched until its knee is under the floor does not take him with it.
func _low_knee(t: Check, model: StaffPose, rig: Rig, stand: Node3D, fighter: Dictionary,
		rules: Dictionary) -> void:
	fighter.action = "idle"
	stand.call("pose", fighter, rules, 1.0, 0.0, {})
	var joints: Dictionary = stand.call("joints")
	var hips: Array[float] = []
	for under: float in [0.0, 0.1]:
		if under > 0.0:
			joints.knees[1] = Vector3((joints.knees[1] as Vector3).x, -under, (joints.knees[1] as Vector3).z)
		model.reset()
		model.state("idle", 1.0, {}, 1.0)
		model.apply(joints, 0.0)
		hips.append(rig.at("Hips").y)
	t.ok(hips[1] - hips[0] > 0.07, "he stops at the floor: hips up %.3f" % (hips[1] - hips[0]))


# A bone that starts on or just outside a leg or the staff keeps its length and
# does not go in, and one brought off the floor keeps its length too.
func _tail_edges(t: Check) -> void:
	var start := Vector3(-1.0, 0.0, 0.0)
	var end := Vector3(1.0, 0.0, 0.0)
	# Pushed back onto its own start, and pushed to where the way there leads in.
	for case: Array in [[Vector3(0.0, 0.1, 0.0), Vector3(0.0, 0.05, 0.0), 0.05],
			[Vector3(0.0, 0.105, 0.0), Vector3(0.0, 0.03, 0.03), 0.02]]:
		var from: Vector3 = case[0]
		var got: Vector3 = Tail._around(from, case[1], case[2], start, end, 0.1)
		t.ok(absf(got.distance_to(from) - float(case[2])) < 0.001, "a tail bone by a leg keeps its length")
		t.ok(Vector2(got.y, got.z).length() > 0.099, "a tail bone by a leg stays outside it")
	var low: Vector3 = Tail._above(Vector3.ZERO, Vector3(0.0, -0.1, 0.0), 0.1, 0.02, Vector3.UP)
	t.ok(absf(low.length() - 0.1) < 0.001 and low.y > 0.019, "a tail bone hung straight down keeps its length")


# An arm held high takes its shoulder up with it, and the palm stays put.
func _high_arm(t: Check, model: StaffPose, rig: Rig) -> void:
	var shoulders: Array[float] = []
	var palms: Array[Vector3] = []
	# Upright again after the last pose.
	for bone: String in ["Hips", "Spine", "Chest", "UpperChest", "RightShoulder"]:
		rig.turn(bone, Basis.IDENTITY)
	var asked: Vector3 = rig.at("RightUpperArm") + Vector3(0.1, 0.4, 0.0)
	for rise: float in [0.0, deg_to_rad(24.0)]:
		model.arms.rise = rise
		palms.append(model.arms.place(1, asked, Basis.IDENTITY, Basis.IDENTITY))
		shoulders.append(rig.at("RightUpperArm").y)
	t.ok(shoulders[1] - shoulders[0] > 0.02, "a shoulder rises with a high arm")
	t.ok(palms[1].distance_to(palms[0]) < 0.02, "the palm stays where it was as the shoulder rises")
	var out := Vector3(sin(LIFTED), -cos(LIFTED), 0.0) * rig.rest("RightUpperArm") \
			.distance_to(rig.rest("RightHand"))
	model.arms.place(1, rig.at("RightUpperArm") + out + rig.rest("WeaponR") - rig.rest("RightHand"),
			Basis.IDENTITY, Basis.IDENTITY)
	var up: float = (rig.at("RightLowerArm") - rig.at("RightUpperArm")).angle_to(Vector3.DOWN)
	t.ok(up > PI / 6.0 and absf(rig.at("RightUpperArm").y - shoulders[0]) < 0.0005,
			"an arm barely lifted, %.0f degrees, raises nothing" % rad_to_deg(up))
	# Struck or guarding, his arms are not up by his own will: no rise.
	for action: String in ["stagger", "blockstun", "guard", "idle"]:
		model.arms.mind(action, 0.0, {})
		model.arms.place(1, asked, Basis.IDENTITY, Basis.IDENTITY)
		var by: float = rig.at("RightUpperArm").y - shoulders[0]
		t.ok(by > 0.02 if action == "idle" else by < 0.005, "the shoulder's rise in %s: %.3f" % [action, by])
	model.arms.mind("attack", 0.0, {"name": "Long Thrust"})
	model.arms.place(1, asked, Basis.IDENTITY, Basis.IDENTITY)
	t.ok(rig.at("RightUpperArm").y - shoulders[0] < 0.005, "nor does a thrust raise it")
	model.arms.mind("idle", 0.0, {})
	model.arms.place(1, asked, Basis.IDENTITY, Basis.IDENTITY)
	# Left risen, it would be read by the next pose's trunk and second hand.
	var joint: int = rig.id("RightShoulder")
	model.arms.rise = 0.0
	model.arms.place(1, asked, Basis.IDENTITY, Basis.IDENTITY)
	var bare: Quaternion = rig.skeleton.get_bone_pose_rotation(joint)
	model.arms.rise = deg_to_rad(24.0)
	model.arms.mind("idle", 0.0, {})
	model.arms.place(1, asked, Basis.IDENTITY, Basis.IDENTITY)
	model.arms.mind("idle", 0.0, {})
	t.ok(rig.skeleton.get_bone_pose_rotation(joint).angle_to(bare) < 0.001,
			"a pose starts with its shoulders not risen")
	model.arms.place(1, asked, Basis.IDENTITY, Basis.IDENTITY)
	# A reset forgets the last rise: it puts nothing back over the next pose.
	model.arms.reset()
	rig.turn("RightShoulder", Basis(Vector3.RIGHT, 0.2))
	var posed: Quaternion = rig.skeleton.get_bone_pose_rotation(joint)
	model.arms.mind("idle", 0.0, {})
	t.ok(rig.skeleton.get_bone_pose_rotation(joint).angle_to(posed) < 0.001,
			"after a reset no old shoulder is put back")
	# Drawn many times a tick, a rise still gathers from nothing.
	for draw: int in 30:
		model.arms.mind("idle", 0.0, {}, 0.05)
		model.arms.place(1, asked, Basis.IDENTITY, Basis.IDENTITY)
	t.ok(rig.at("RightUpperArm").y - shoulders[0] > 0.01, "a rise in small steps gathers")
	model.arms.mind("idle", 0.0, {})
	model.arms.place(1, asked, Basis.IDENTITY, Basis.IDENTITY)
	# And a tick changes it only so far: struck with his arm up, it comes down.
	model.arms.mind("stagger", 0.0, {}, 1.0)
	model.arms.place(1, asked, Basis.IDENTITY, Basis.IDENTITY)
	var left: float = rig.at("RightUpperArm").y - shoulders[0]
	t.ok(left > 0.02 and left < shoulders[1] - shoulders[0] - 0.005,
			"a shoulder comes down a tick's worth: %.3f" % left)


# The swordsman's made-up skeleton with knuckles, a tail and a sash end.
func _skeleton() -> Skeleton3D:
	var skeleton: Skeleton3D = ModelSuite._skeleton()
	for side: String in ["Left", "Right"]:
		var sign_of: float = 1.0 if side == "Left" else -1.0
		_chain(skeleton, side + "Hand", [side + "MiddleProximal"],
				Vector3(sign_of * 0.36, 0.89, 0.03), Vector3.DOWN * 0.03)
	var names: Array = []
	for i: int in 16:
		names.append("Tail%d" % (i + 1))
	_chain(skeleton, "Hips", names, Vector3(0.0, 0.98, -0.09), Vector3(0.0, -0.02, -0.07))
	_chain(skeleton, "Hips", ["SashEnd1", "SashEnd2", "SashEnd3", "SashEnd4"],
			Vector3(-0.1, 1.07, 0.14), Vector3(0.0, -0.14, 0.01))
	return skeleton


# Bones one under another, the first at a place and each next one step on.
func _chain(skeleton: Skeleton3D, parent: String, names: Array, from: Vector3,
		step: Vector3) -> void:
	var above: int = skeleton.find_bone(parent)
	var at: Vector3 = from - skeleton.get_bone_global_rest(above).origin
	for name: String in names:
		var index: int = skeleton.add_bone(name)
		skeleton.set_bone_parent(index, above)
		skeleton.set_bone_rest(index, Transform3D(Basis.IDENTITY, at))
		skeleton.set_bone_pose_position(index, at)
		above = index
		at = step
