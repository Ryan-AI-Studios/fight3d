# Keeps a blade out of the floor and out of its owner's legs, and measures a body's
# sinking.
extends RefCounted

const Rig := preload("res://view/model/rig.gd")

## A blade in a kick keeps this far from the leg's middle.
const LEG_CLEAR: float = 0.13
## How thick the model is round these bones, for keeping it out of the floor.
const THICK: Dictionary = {"Hips": 0.11, "UpperChest": 0.12, "Head": 0.1, "LeftUpperArm": 0.07,
		"RightUpperArm": 0.07}


## How far the trunk or head would go under the floor.
static func sunk(rig: Rig, floor_at: float) -> float:
	var sink: float = 0.0
	for bone: String in THICK:
		sink = maxf(sink, floor_at + float(THICK[bone]) - rig.at(bone).y)
	return sink


## way turned as far up as a blade this long needs for its point to stay at lowest
## or above.
static func above_floor(hand: Vector3, way: Vector3, lowest: float, length: float) -> Vector3:
	if hand.y + way.y * length >= lowest:
		return way
	var rise: float = clampf((lowest - hand.y) / length, -1.0, 1.0)
	var flat := Vector2(way.x, way.z)
	flat = flat.normalized() if flat.length() > 0.001 else Vector2.RIGHT
	flat *= sqrt(1.0 - rise * rise)
	return Vector3(flat.x, rise, flat.y)


## way turned away from a leg it would pass through.
static func of_legs(rig: Rig, hand: Vector3, way: Vector3, length: float) -> Vector3:
	for attempt: int in 4:
		for side: String in ["Left", "Right"]:
			for part: Array in [["UpperLeg", "LowerLeg"], ["LowerLeg", "Foot"]]:
				var near: PackedVector3Array = Geometry3D.get_closest_points_between_segments(
						hand + way * 0.1, hand + way * length,
						rig.at(side + part[0]), rig.at(side + part[1]))
				var apart: Vector3 = near[0] - near[1]
				if apart.length() < LEG_CLEAR:
					var out: Vector3 = apart.normalized() if apart.length() > 0.001 else Vector3.BACK
					way = (near[0] + out * (LEG_CLEAR - apart.length() + 0.02) - hand).normalized()
	return way
