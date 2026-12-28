# The staff fighter's finished pose, tail and sash follow his stand-in. The
# skeleton here is made up: no art is needed. The real model is checked by
# measure_shihou.gd, with the art.
extends RefCounted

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
	_high_arm(t, model, rig)
	holder.free()
	stand.free()
	await tree.process_frame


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
