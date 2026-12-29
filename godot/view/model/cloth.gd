# Swings the cloth and hair bones, for looks only: a point per bone that keeps
# its speed, falls, is drawn toward its modelled place and stays out of the body.
extends RefCounted

const Turns := preload("res://view/model/cloth_turns.gd")

## How steeply hair and coat hang at the least: the drop per unit of length.
const DROOP: float = 0.35
## How much heavier the front of the trousers falls, and what it keeps of its speed.
const HEAVY: float = 2.5
const HEAVY_KEPT: float = 0.8
## The front hem stays this far under the knee, and the cloth above it may rise
## this far over it.
const HEM_UNDER: float = 0.05
const BILLOW: float = 0.12
## The back hem stays this far off the floor and behind the knee's line.
const HEM_CLEAR: float = 0.08
const CALF: float = 0.04
const STEP: float = 1.0 / 60.0
## A frame counts for no more than this, so a stall never flings anything.
const LONGEST: float = 0.05
## A root that moves further than this between frames was put there.
const JUMP: float = 0.5
const KEPT: float = 0.9
const GRAVITY := Vector3(0.0, -9.8, 0.0)
const FLOOR: float = 0.03
## The hips point at least this far up on a body that is on its feet.
const UPRIGHT: float = 0.5
## What a trouser leg keeps of its stiffness then.
const LIMP: float = 0.05
## A sash's long end lies lower, and on the floor slides out ahead, never under him.
const END_FLOOR: float = 0.014
const SLIDE: float = 0.006
const Kinds := preload("res://view/model/cloth_kinds.gd")
const KINDS: Array = Kinds.KINDS
const LIMBS: Dictionary = Kinds.LIMBS


class Chain:
	var bones: Array[int] = []
	var parent: int
	## Each bone to the next, as modelled; the last to the added end.
	var seg: Array[Vector3] = []
	var points: Array[Vector3] = []
	var past: Array[Vector3] = []
	var stiffness: float
	var carried: float
	## Hair and coat trail the swing but never stand out level.
	var hangs: bool
	## Where on the knee a trouser leg's cloth belongs: 1 in front, its hem kept
	## below the knee; -1 behind, kept off the floor and behind the calf.
	var side: int = 0
	var knee: int = -1
	var floor: float = FLOOR
	var slide: float = 0.0
	## For a lock of hair with limits of its own: how far each bone may turn.
	var held: Array = []
	var left: bool = false
	## A tail of hair, which stays behind its head.
	var tail: bool = false
	## [limb name, per point how near it may come]
	var limbs: Array = []


var skeleton: Skeleton3D
var chains: Array[Chain] = []
var _owed: float = 0.0
## How far up the hips point, from 1 upright to -1 upside down.
var _up: float = 1.0
## In flight, where a fallen trouser leg would leave the shin and boot alone.
var _aloft: bool = false
## How far every chain is held to its modelled shape, 0 to 1.
var _held: float = 0.0
var _placed: bool = false
var _root: Vector3
var _capsules: Dictionary = {}


func _init(found: Skeleton3D) -> void:
	skeleton = found
	for kind: Array in KINDS:
		for side: String in ["", "Left", "Right"]:
			_add(side, kind)


func _add(side: String, kind: Array) -> void:
	var chain := Chain.new()
	for k: int in int(kind[1]):
		var bone: int = skeleton.find_bone("%s%s%d" % [side, kind[0], k + 1])
		if bone >= 0:
			chain.bones.append(bone)
	if chain.bones.size() < 2:
		return
	chain.parent = skeleton.get_bone_parent(chain.bones[0])
	for k: int in chain.bones.size() - 1:
		chain.seg.append(_rest(chain.bones[k + 1]) - _rest(chain.bones[k]))
	chain.seg.append(chain.seg.back().normalized() * float(kind[4]))
	chain.stiffness = kind[2]
	chain.left = side == "Left"
	chain.tail = kind[0] == "Ponytail"
	chain.carried = kind[6]
	chain.hangs = String(kind[0]).begins_with("Coat") or kind[0] == "Ponytail"
	chain.side = 1 if kind[0] == "HakamaFront" else (-1 if kind[0] == "HakamaBack" else 0)
	if kind[0] == "SashEnd":
		chain.floor = END_FLOOR
		chain.slide = SLIDE
	if (kind[0] as String).begins_with("Hakama"):
		chain.knee = skeleton.find_bone(side + "LowerLeg")
	var names: Array = []
	var own: String = side.left(1)
	match String(kind[5]):
		"leg":
			names = ["thigh" + own, "shin" + own, "foot" + own]
		"coat":
			names = ["thighL", "thighR", "shinL", "shinR", "belly", "chest"]
		"body":
			names = ["belly", "chest"]
		"head":
			names = ["head", "chest", "belly"]
		"hips":
			names = ["belly", "thighL", "thighR"]
		"skirt":
			names = ["belly", "thighL", "thighR", "shinL", "shinR", "tail"]
	for limb: String in names:
		var ends: Array = LIMBS[limb]
		var a: int = skeleton.find_bone(ends[0])
		var b: int = skeleton.find_bone(ends[1])
		if a < 0 or b < 0:
			continue
		# Never pushed further out than it was modelled.
		var near: Array[float] = []
		var at: Vector3 = _rest(chain.bones[0])
		for seg: Vector3 in chain.seg:
			at += seg
			var closest: Vector3 = Geometry3D.get_closest_point_to_segment(at, _rest(a), _rest(b))
			near.append(minf(float(ends[2]) + float(kind[3]), at.distance_to(closest)))
		chain.limbs.append([limb, near])
	chains.append(chain)


func _rest(bone: int) -> Vector3:
	return skeleton.get_bone_global_rest(bone).origin


## The limits a head's art gives its locks, by chain name, as hair_limits.gd says.
func limit(hair: Dictionary) -> void:
	for name: String in hair:
		for chain: Chain in chains:
			if skeleton.get_bone_name(chain.bones[0]) == name + "1":
				chain.held = hair[name].bones
				chain.stiffness = hair[name].get("stiffness", chain.stiffness)


## Forgets all movement: the cloth starts again as modelled.
func reset() -> void:
	_placed = false


## floor_y is the floor's height in the world.
func update(delta: float, floor_y: float, aloft: bool = false, held: float = 0.0) -> void:
	_aloft = aloft
	_held = held
	var to_world: Transform3D = skeleton.global_transform
	var root: Vector3 = to_world * skeleton.get_bone_global_pose(maxi(skeleton.find_bone("Hips"), 0)).origin
	var travel: Vector3 = root - _root
	if not _placed or travel.length() > JUMP:
		_place(to_world)
		_placed = true
		_owed = 0.0
		travel = Vector3.ZERO
	_root = root
	for chain: Chain in chains:
		# The root too: a frame may be too short for a step of its own.
		chain.points[0] = to_world * skeleton.get_bone_global_pose(chain.bones[0]).origin
		for k: int in range(1, chain.points.size()):
			chain.points[k] += travel * chain.carried
			chain.past[k] += travel * chain.carried
	_owed = minf(_owed + delta, LONGEST)
	var hips: int = maxi(skeleton.find_bone("Hips"), 0)
	_up = (to_world.basis * skeleton.get_bone_global_pose(hips).basis
			* skeleton.get_bone_global_rest(hips).basis.inverse() * Vector3.UP).normalized().y
	_capsules.clear()
	for limb: String in LIMBS:
		var a: int = skeleton.find_bone(LIMBS[limb][0])
		var b: int = skeleton.find_bone(LIMBS[limb][1])
		if a >= 0 and b >= 0:
			_capsules[limb] = [to_world * skeleton.get_bone_global_pose(a).origin,
					to_world * skeleton.get_bone_global_pose(b).origin]
	while _owed >= STEP - 0.0001:
		_owed -= STEP
		for chain: Chain in chains:
			_move(chain, to_world, floor_y)
	for chain: Chain in chains:
		_turn(chain, to_world, floor_y)


func _basis(chain: Chain, to_world: Transform3D) -> Basis:
	return (to_world.basis * skeleton.get_bone_global_pose(chain.parent).basis
			* skeleton.get_bone_global_rest(chain.parent).basis.inverse()).orthonormalized()


func _place(to_world: Transform3D) -> void:
	for chain: Chain in chains:
		var basis: Basis = _basis(chain, to_world)
		var at: Vector3 = to_world * skeleton.get_bone_global_pose(chain.bones[0]).origin
		chain.points = [at]
		for k: int in chain.seg.size():
			at += basis * chain.seg[k] * to_world.basis.get_scale().x
			chain.points.append(at)
		chain.past = chain.points.duplicate()


func _move(chain: Chain, to_world: Transform3D, floor_y: float) -> void:
	var basis: Basis = _basis(chain, to_world)
	var scale: float = to_world.basis.get_scale().x
	var folded: Basis = basis * Turns.fold(skeleton, chain.knee) if chain.knee >= 0 else basis
	chain.points[0] = to_world * skeleton.get_bone_global_pose(chain.bones[0]).origin
	var frame: Basis = basis
	for k: int in chain.seg.size():
		var from: Vector3 = chain.points[k]
		var now: Vector3 = chain.points[k + 1]
		# Heavy pleats: the front loses its swing sooner and drops faster.
		var next: Vector3 = now + (now - chain.past[k + 1]) * (HEAVY_KEPT if chain.side > 0 else KEPT) \
				+ GRAVITY * (HEAVY if chain.side > 0 else 1.0) * STEP * STEP
		chain.past[k + 1] = now
		var way: Vector3 = (folded if k >= 2 else basis) * chain.seg[k] * scale
		# Off its feet a trouser leg keeps little of its shape and falls with its weight.
		var stiff: float = chain.stiffness * (1.0 if _up >= UPRIGHT or chain.knee < 0 else LIMP)
		# Trousers cover legs with no model of their own: flung over, they hold.
		if _aloft and chain.knee >= 0:
			stiff = lerpf(chain.stiffness, 1.0, clampf((UPRIGHT - _up) / UPRIGHT, 0.0, 1.0))
		next = next.lerp(from + way, lerpf(stiff, 1.0, _held))
		var length: float = way.length()
		next = from + (next - from).normalized() * length
		if chain.side != 0 and chain.knee >= 0:
			next = _keep(chain, to_world, k, from, next, length, floor_y)
		for limb: Array in chain.limbs:
			var ends: Array = _capsules.get(limb[0], [])
			if ends.is_empty():
				continue
			var closest: Vector3 = Geometry3D.get_closest_point_to_segment(next, ends[0], ends[1])
			var apart: float = next.distance_to(closest)
			var least: float = limb[1][k] * scale
			if apart < least and apart > 0.0001:
				next = closest + (next - closest) * (least / apart)
		# The first length leaves the head or belt as it was modelled.
		if chain.hangs and k > 0:
			next = from + Turns.drooped((next - from).normalized(), DROOP) * length
		if chain.slide > 0.0 and next.y <= floor_y + chain.floor:
			var ahead: Vector3 = to_world.basis * skeleton.get_bone_global_pose(chain.parent).basis.z
			next += Vector3(ahead.x, 0.0, ahead.z).normalized() * chain.slide * _up
		next.y = maxf(next.y, floor_y + chain.floor)
		if chain.tail or k < chain.held.size():
			next = Turns.bounded(basis, frame, chain.seg[k], from, next,
					chain.held[k] if k < chain.held.size() else {}, chain.left, chain.tail, floor_y + chain.floor, length)
			frame = Turns.carried(frame, chain.seg[k], next - from)
		chain.points[k + 1] = next


# The front hem hangs below the knee and only the cloth above it billows; the
# back one stays off the floor and behind the calf.
func _keep(chain: Chain, to_world: Transform3D, k: int, from: Vector3, next: Vector3,
		length: float, floor_y: float) -> Vector3:
	var knee: Vector3 = to_world * skeleton.get_bone_global_pose(chain.knee).origin
	if chain.side > 0:
		var last: bool = k == chain.seg.size() - 1
		var highest: float = knee.y - HEM_UNDER if last else knee.y + BILLOW
		if next.y > highest:
			return Turns.at_height(from, next, length, highest)
		return next
	if next.y < floor_y + HEM_CLEAR:
		next = Turns.at_height(from, next, length, floor_y + HEM_CLEAR)
	if k > 0 and next.y < knee.y:
		# Behind is against the way the hips face.
		var back: Vector3 = -(to_world.basis * skeleton.get_bone_global_pose(
				maxi(skeleton.find_bone("Hips"), 0)).basis.z).normalized()
		var short: float = CALF - (next - knee).dot(back)
		if short > 0.0:
			next = from + (next + back * short - from).normalized() * length
	return next


func _turn(chain: Chain, to_world: Transform3D, floor_y: float) -> void:
	var basis: Basis = _basis(chain, to_world)
	var joint: Vector3 = chain.points[0]
	for k: int in chain.bones.size():
		var to: Vector3 = (chain.points[k + 1] - chain.points[k]).normalized()
		# Held again, as the head may have turned on; what lies on the floor stays.
		var free: bool = chain.points[k + 1].y > floor_y + chain.floor + 0.001
		var length: float = chain.seg[k].length() * to_world.basis.get_scale().x
		if chain.tail or k < chain.held.size():
			to = Turns.again(basis, _basis(chain, to_world), chain.seg[k], to,
					chain.held[k] if k < chain.held.size() else {}, chain.left, chain.tail, free, joint,
					floor_y + chain.floor, length)
		joint += to * length
		var turned: Basis = Turns.carried(basis, chain.seg[k], to)
		skeleton.set_bone_pose_rotation(chain.bones[k],
				(basis.inverse() * turned).orthonormalized().get_rotation_quaternion())
		basis = turned
