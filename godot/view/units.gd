# Converts simulation numbers into the units Godot draws with.
extends RefCounted

const METER: float = 10000.0
const TURN: float = 4096.0


static func point(x: float, y: float, z: float) -> Vector3:
	return Vector3(x, y, z) / METER


static func radians(angle: float) -> float:
	return angle * TAU / TURN
