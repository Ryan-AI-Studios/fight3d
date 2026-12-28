# A finished model follows its stand-in, and a fighter without art keeps the
# stand-in. The skeleton here is made up: no art is needed.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Strike := preload("res://tests/strike_kit.gd")
const Art := preload("res://view/model/art.gd")
const Rig := preload("res://view/model/rig.gd")
const Retarget := preload("res://view/model/retarget.gd")
const StandIn := preload("res://view/stand_in.gd")

## Bone, parent, where it rests: front +z, the left side +x.
const BONES: Array = [
	["Hips", "", 0.0, 0.96, 0.0], ["Spine", "Hips", 0.0, 1.07, 0.0], ["Chest", "Spine", 0.0, 1.19, 0.0],
	["UpperChest", "Chest", 0.0, 1.31, 0.0], ["Neck", "UpperChest", 0.0, 1.48, 0.0],
	["Head", "Neck", 0.0, 1.58, 0.0], ["Shoulder", "UpperChest", 0.03, 1.43, 0.0],
	["UpperArm", "Shoulder", 0.16, 1.43, 0.0], ["LowerArm", "UpperArm", 0.26, 1.2, -0.01],
	["Hand", "LowerArm", 0.35, 0.98, 0.02], ["Weapon", "Hand", 0.34, 0.91, 0.03],
	["UpperLeg", "Hips", 0.09, 0.91, 0.0], ["LowerLeg", "UpperLeg", 0.13, 0.5, 0.01],
	["Foot", "LowerLeg", 0.17, 0.08, -0.02],
]


func run(t: Check) -> void:
	t.ok(Art.manifest("nobody").is_empty(), "a fighter without art keeps its stand-in")
	var strike := Strike.new()
	var height: float = 1.75
	var stand := StandIn.new()
	stand.build(height, Color.WHITE)
	# A skeleton only works out its bones once it is in the tree.
	var tree := Engine.get_main_loop() as SceneTree
	await tree.process_frame
	var made: Skeleton3D = _skeleton()
	tree.root.add_child(made)
	var rig := Rig.new(made, 1.0)
	# The hilt crosses the palm, as in a real grip.
	var model := Retarget.new(rig, height, Basis(Vector3.RIGHT, -PI * 0.5), {})
	stand.pose(strike.k.fighter(0), strike.k.rules, 0.0, 0.0)
	var joints: Dictionary = stand.joints()
	model.apply(joints, 0.0)
	var sword: Transform3D = joints.sword
	t.ok((model.grip as Vector3).distance_to(sword.origin) < 0.03, "the main hand is on the sword")
	t.ok((model.point as Vector3).is_equal_approx(sword.origin + sword.basis.x.normalized()
			* float(joints.tip)), "the point is the stand-in's")
	t.ok(rig.at("WeaponL").distance_to((model.grip as Vector3)
			- sword.basis.x.normalized() * Retarget.GRIP) < 0.05, "the other hand is behind it")
	for i: int in 2:
		var side: String = "Left" if i == 0 else "Right"
		var ankle: Vector3 = rig.at(side + "Foot")
		t.ok(absf((ankle.y - 0.08) - ((joints.ankles[i] as Vector3).y - 0.031)) < 0.03,
				side + " sole is where the stand-in's is")
		var line: Vector3 = (ankle + rig.at(side + "UpperLeg")) * 0.5
		t.ok(rig.at(side + "LowerLeg").x > line.x, side + " knee bends forward")
		t.ok((rig.at(side + "Foot").z < 0.0) == (i == 0), side + " is on the stand-in's " + side)
	for name: String in strike.moves:
		strike.begin(name, 16000)
		for tick: int in int(strike.moves[name].total):
			strike.k.hold(0, 0)
			var fighter: Dictionary = strike.k.fighter(0)
			stand.pose(fighter, strike.k.rules, float(fighter.action_tick), float(fighter.attack_tick))
			model.apply(stand.joints(), -100.0)
		t.ok(rig.at("Head").is_finite() and rig.at("RightHand").is_finite(), name + " gives a pose")
	stand.free()
	rig.skeleton.free()


static func _skeleton() -> Skeleton3D:
	var skeleton := Skeleton3D.new()
	var rests: Dictionary = {}
	for side: String in ["", "Left", "Right"]:
		for bone: Array in BONES:
			var paired: bool = ["Shoulder", "UpperArm", "LowerArm", "Hand", "Weapon", "UpperLeg",
					"LowerLeg", "Foot"].has(bone[0])
			if paired == (side == ""):
				continue
			var name: String = side + bone[0] if bone[0] != "Weapon" else "Weapon" + side.left(1)
			var parent: String = bone[1]
			if parent != "" and not rests.has(parent):
				parent = side + parent
			var at := Vector3(bone[2] * (-1.0 if side == "Right" else 1.0), bone[3], bone[4])
			var index: int = skeleton.add_bone(name)
			var above: Vector3 = Vector3.ZERO
			if parent != "":
				skeleton.set_bone_parent(index, skeleton.find_bone(parent))
				above = rests[parent]
			skeleton.set_bone_rest(index, Transform3D(Basis.IDENTITY, at - above))
			skeleton.set_bone_pose_position(index, at - above)
			rests[name] = at
	return skeleton
