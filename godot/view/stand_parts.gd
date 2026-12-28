# A stand-in's joints and what moves them: legs that reach a point, an arm
# stretched to a hand and a weapon lifted clear of the floor.
extends Node3D

const LegIk := preload("res://view/leg_ik.gd")

## An ankle this high has its sole on the floor, and a blade stays this far up.
const ANKLE: float = 0.031
const CLEAR: float = 0.08

var _height: float = 1.75
var _body: Node3D
var _hips: Node3D
var _spine: Node3D
var _head: Node3D
var _thighs: Array[Node3D] = []
var _shins: Array[Node3D] = []
var _feet: Array[Node3D] = []
var _arms: Array[MeshInstance3D] = []
var _sword: Node3D
var _blade: MeshInstance3D
var _trunk: float = 0.0
## The hand and blade of the last cut drawn, for knocking it back from there.
var _swung: Array = []
var _off_hand := Vector3.ZERO


# The blade's direction, lifted as far as its point needs to clear the floor.
# Takes and returns directions in the body's space.
func _above_floor(hand: Vector3, direction: Vector3, reach: float) -> Vector3:
	var held: Vector3 = _body.transform * hand
	var way: Vector3 = _body.basis * direction
	var lowest: float = CLEAR - position.y
	if held.y + way.y * reach >= lowest:
		return direction
	var rise: float = clampf((lowest - held.y) / reach, -1.0, 1.0)
	var flat := Vector2(way.x, way.z)
	flat = flat.normalized() if flat.length() > 0.001 else Vector2.RIGHT
	flat *= sqrt(1.0 - rise * rise)
	return _body.basis.inverse() * Vector3(flat.x, rise, flat.y)


# Which way a knee points: as a hinge across the hips folds it, so that it turns
# with them and never flips as the foot rises; up leans it toward the sky.
func _knee_way(i: int, target: Vector3, up: float) -> Vector3:
	var hips: Transform3D = _body.transform * _hips.transform
	var leg: Vector3 = target - hips * _thighs[i].position
	var hinge: Vector3 = hips.basis.z.normalized()
	var along: Vector3 = leg.normalized()
	# A leg held out along the hinge has no fold of its own: its knee goes up.
	var way: Vector3 = hinge.cross(along) + Vector3.UP * pow(hinge.dot(along), 2.0)
	return way + Vector3.UP * up * 2.0


# Puts an ankle at a point of this node's space, knee toward pole, sole level.
func _reach(i: int, target: Vector3, pole: Vector3) -> void:
	var hips: Transform3D = _body.transform * _hips.transform
	LegIk.solve(_thighs[i], _shins[i], hips.affine_inverse() * target, hips.basis.inverse() * pole)
	_feet[i].basis = (hips.basis * _thighs[i].basis * _shins[i].basis).inverse()


## Where an ankle is, in this node's space.
func ankle(i: int) -> Vector3:
	return (_body.transform * _hips.transform * _thighs[i].transform * _shins[i].transform
			* _feet[i].transform).origin


static func _stretch(tube: MeshInstance3D, from: Vector3, to: Vector3) -> void:
	var span: Vector3 = to - from
	var length: float = maxf(span.length(), 0.01)
	# Where the two ends all but meet there is no direction to take.
	var up: Vector3 = span.normalized() if span.length() > 0.001 else Vector3.UP
	var side: Vector3 = up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.BACK).normalized()
	tube.transform = Transform3D(Basis(side, up * length, side.cross(up)), (from + to) * 0.5)
