# Turns the bones of a humanoid skeleton toward places given in a stand-in's
# space: front +x, the fighter's right +z. The model's front is +z. Bones have the
# names of Godot's SkeletonProfileHumanoid.
extends RefCounted

## Takes the model's front to the stand-in's.
const QUARTER := Basis(Vector3(0.0, 0.0, -1.0), Vector3(0.0, 1.0, 0.0), Vector3(1.0, 0.0, 0.0))

var skeleton: Skeleton3D
## Model meters to stand-in meters.
var scale: float
var _ids: Dictionary = {}
var _rests: Dictionary = {}


func _init(found: Skeleton3D, model_scale: float) -> void:
	skeleton = found
	scale = model_scale


func id(bone: String) -> int:
	if not _ids.has(bone):
		_ids[bone] = skeleton.find_bone(bone)
	return _ids[bone]


## Where a bone rests, in the stand-in's space.
func rest(bone: String) -> Vector3:
	# The rest pose never changes, and an arm asks for it many times a picture.
	if not _rests.has(bone):
		_rests[bone] = QUARTER * skeleton.get_bone_global_rest(id(bone)).origin * scale
	return _rests[bone]


## Where a bone is now, in the stand-in's space.
func at(bone: String) -> Vector3:
	return QUARTER * skeleton.get_bone_global_pose(id(bone)).origin * scale


## How far a bone is turned from its rest, in the stand-in's space.
func turned(bone: String) -> Basis:
	var index: int = id(bone)
	return QUARTER * (skeleton.get_bone_global_pose(index).basis
			* skeleton.get_bone_global_rest(index).basis.inverse()).orthonormalized() * QUARTER.inverse()


## Turns a bone by this much from its rest. Parents are turned before children.
func turn(bone: String, by: Basis) -> void:
	var index: int = id(bone)
	if index < 0:
		return
	var parent: int = skeleton.get_bone_parent(index)
	var above := Basis.IDENTITY
	if parent >= 0:
		above = skeleton.get_bone_global_pose(parent).basis.orthonormalized()
	var wanted: Basis = QUARTER.inverse() * by * QUARTER * skeleton.get_bone_global_rest(index).basis
	skeleton.set_bone_pose_rotation(index, (above.inverse() * wanted).get_rotation_quaternion())


## Turns a bone to an orientation of its own space, given in the stand-in's.
func turn_to(bone: String, wanted: Basis) -> void:
	turn(bone, wanted * skeleton.get_bone_global_rest(id(bone)).basis.inverse() * QUARTER.inverse())


func place(bone: String, point: Vector3) -> void:
	var index: int = id(bone)
	var parent: int = skeleton.get_bone_parent(index)
	var above := Transform3D.IDENTITY
	if parent >= 0:
		above = skeleton.get_bone_global_pose(parent)
	skeleton.set_bone_pose_position(index, above.affine_inverse() * (QUARTER.inverse() * point / scale))


## Bends a limb of two bones so that its end reaches target as nearly as it can,
## the middle joint going toward pole. rest_pole is where that joint bends to
## with the model at rest. Returns where the end got to.
func reach(upper: String, lower: String, end: String, target: Vector3, pole: Vector3,
		rest_pole: Vector3) -> Vector3:
	var first: Vector3 = rest(lower) - rest(upper)
	var second: Vector3 = rest(end) - rest(lower)
	var a: float = first.length()
	var b: float = second.length()
	var root: Vector3 = at(upper)
	var to: Vector3 = target - root
	var span: float = clampf(to.length(), absf(a - b) + 0.001, a + b - 0.0005)
	var along: Vector3 = to.normalized() if to.length() > 0.001 else Vector3.DOWN
	var bend: Vector3 = pole - along * pole.dot(along)
	if bend.length() < 0.001:
		bend = Vector3.BACK - along * Vector3.BACK.dot(along)
	bend = bend.normalized()
	var angle: float = acos(clampf((a * a + span * span - b * b) / (2.0 * a * span), -1.0, 1.0))
	var middle: Vector3 = along * cos(angle) * a + bend * sin(angle) * a
	var hinge: Vector3 = along.cross(bend)
	turn(upper, _frame(middle, hinge) * _frame(first, first.cross(rest_pole)).inverse())
	turn(lower, _frame(along * span - middle, hinge) * _frame(second, second.cross(rest_pole)).inverse())
	return root + along * span


# x along the bone, y the hinge made square to it.
static func _frame(along: Vector3, hinge: Vector3) -> Basis:
	var x: Vector3 = along.normalized()
	var y: Vector3 = hinge - x * hinge.dot(x)
	if y.length() < 0.001:
		y = x.cross(Vector3.RIGHT if absf(x.x) < 0.9 else Vector3.BACK)
	y = y.normalized()
	return Basis(x, y, x.cross(y))
