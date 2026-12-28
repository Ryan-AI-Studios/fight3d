# The hand without the sword's weight: on the end of the hilt, or clearly let go.
# It never hovers near it.
extends RefCounted

const Arms := preload("res://view/model/arms.gd")

## Further from the hilt than this and the hand is let go.
const ON_HILT: float = 0.019
## Ticks it takes to let go of the hilt or take it again.
const LET_GO: float = 6.0
## Further than this from the stand-in's hilt, the stand-in's hand is elsewhere.
const ELSEWHERE: float = 0.1
## How low the elbow of a free hand may come to the floor.
const ELBOW: float = 0.06

## Whether the hand is off the hilt, wholly or on its way.
var free: bool = false
## How far it is from the hilt while it holds, in meters.
var gap: float = 0.0
var _loose: float = 0.0


## How far the fingers are open, from 0 (holding) to 1 (let go).
func loose() -> float:
	return _loose


## The stand-in's own hand is off its hilt: it is bracing or reaching.
static func reaching(joints: Dictionary) -> bool:
	var sword: Transform3D = joints.sword
	var hand: Vector3 = joints.off_hand
	var end: Vector3 = sword.origin - sword.basis.x.normalized() * 0.25
	return hand.distance_to(Geometry3D.get_closest_point_to_segment(hand, end, sword.origin)) > ELSEWHERE


## Holds the hilt unless it has to let go, and returns where the main hand is.
## main and other are the two hands' orientations on the hilt. step is how much of
## the change between holding and free this pose may make.
func pose(arms: Arms, joints: Dictionary, palm: Vector3, way: Vector3, main: Basis, other: Basis,
		behind: float, trunk: Basis, grip: Vector3, let_go: bool, may_move: bool, lying: float,
		floor_at: float, step: float, length: float) -> Vector3:
	var out: bool = reaching(joints)
	var wants_free: bool = let_go or out
	arms.aimed = way
	gap = 0.0
	if not wants_free or _loose < 1.0:
		grip = arms.hold(palm, way, main, other, behind, trunk, may_move, length)
		gap = arms.gap
		wants_free = wants_free or gap > ON_HILT
	_loose = move_toward(_loose, 1.0 if wants_free else 0.0, step / LET_GO)
	free = _loose > 0.0
	if not free:
		return grip
	var chest: Basis = arms.rig.turned("UpperChest")
	var shoulder: Vector3 = arms.rig.at("LeftUpperArm")
	# The stand-in's own place for a reaching hand, out to the side on the floor,
	# or hanging by the hip.
	var rest: Vector3 = joints.off_hand if out else shoulder + chest * Vector3(-0.06, -0.46, -0.2)
	if lying > 0.0:
		rest = rest.lerp(shoulder + chest * Vector3(0.0, -0.2, -0.5), lying)
	rest.y = maxf(rest.y, floor_at + 0.04)
	var to: Vector3 = (arms.rig.at("WeaponL") as Vector3).lerp(rest, _loose) if _loose < 1.0 else rest
	for attempt: int in 6:
		arms.place(0, to, Basis.IDENTITY, chest)
		if arms.rig.at("LeftLowerArm").y >= floor_at + ELBOW:
			break
		to.y += 0.06
	return grip
