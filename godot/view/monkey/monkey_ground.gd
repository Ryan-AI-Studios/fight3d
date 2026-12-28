# How the staff fighter's stand-in rides the floor while he turns over.
extends "res://view/stand_in.gd"


# Turning over, he rides on whatever of him is lowest, hop above the floor. A
# staff that lies beside him is then set where the pose has it over the floor.
func _ground(shape: Dictionary) -> void:
	# A back rounded into a ball is shorter from hips to neck.
	var short: float = 1.0 - 0.35 * float(shape.get("tuck", 0.0))
	_spine.basis = _spine.basis * Basis.from_scale(Vector3(1.0, short, 1.0))
	_head.scale = Vector3(1.0, 1.0 / short, 1.0)
	var trunk: Transform3D = _body.transform * _hips.transform * _spine.transform
	var low: float = (trunk * _head.position).y - _height * 0.075
	for part: Vector2 in [Vector2(0.0, 0.11), Vector2(0.5, 0.13), Vector2(1.0, 0.12)]:
		low = minf(low, (trunk * Vector3(0.0, _trunk * part.x, 0.0)).y - part.y)
	for i: int in 2:
		low = minf(low, minf(knee(i).y - 0.06, ankle(i).y - ANKLE))
	if not shape.has("world_staff"):
		low = minf(low, (_body.transform * (shape.hand as Vector3)).y - 0.06)
	var ball: float = shape.get("ball", 1.0)
	var riding: float = _body.position.y + float(shape.get("hop", 0.0)) - position.y - low
	_body.position.y = lerpf(float(shape.lift), riding, ball)
	# In and out of the ball the feet leave their places, and the soles turn, bit by bit.
	if ball < 1.0:
		for i: int in 2:
			var at: Vector3 = (shape.planted[i] as Vector3).lerp(ankle(i), ball)
			var drawn_up: Quaternion = _sole_turn(i)
			_reach(i, at, _knee_way(i, at, 0.0))
			_feet[i].basis *= Basis(_sole_turn(i).inverse() * _sole_turn(i).slerp(drawn_up, ball))
	if shape.has("world_staff"):
		var into: Transform3D = _body.transform.affine_inverse()
		shape.hand = into * (shape.world_staff[0] as Vector3)
		shape.blade = into.basis * (shape.world_staff[1] as Vector3)


func _sole_turn(i: int) -> Quaternion:
	return (_body.transform.basis * _hips.transform.basis * _thighs[i].transform.basis
			* _shins[i].transform.basis * _feet[i].transform.basis).get_rotation_quaternion()
