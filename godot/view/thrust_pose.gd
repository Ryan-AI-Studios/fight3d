# A thrust's own wind-up and end, so that it never looks like a falling cut: the
# hands are drawn back beside the rear hip or shoulder with the point on the
# opponent the whole way, then go straight forward.
extends RefCounted

## The moves that stab.
const THRUSTS: Array[String] = ["Long Thrust", "Storm Lunge"]
## How far the hands go on, and the trunk leans in, over the later live ticks
## and the way out.
const ON: float = 0.08
const LEAN: float = 0.15


static func is_thrust(move: Dictionary) -> bool:
	return THRUSTS.has(String(move.name))


## at is where the blow lands. A running thrust is held by the shoulder, a
## standing one by the hip.
static func wind_up(pose: Dictionary, move: Dictionary, height: float, at: Vector3) -> Dictionary:
	pose.hand = Vector3(-0.01, height * 0.73, 0.24) if move.direction == "run" \
			else Vector3(-0.01, float(pose.hip) + 0.3, 0.18)
	pose.blade = _toward(pose.hand, at)
	# The running one turns further, so that the second arm has less to reach
	# across the chest.
	pose.yaw = -0.85 if move.direction == "run" else -0.6
	return pose


## creep runs from 0 to 1 as the point goes on through; out is how far in front
## of the body the hands are on the first live tick.
static func landed(pose: Dictionary, move: Dictionary, height: float, at: Vector3, out: float,
		creep: float) -> Dictionary:
	var hands := Vector3(out, clampf(at.y, float(pose.hip), height * 0.95), 0.04)
	pose.blade = _toward(hands, at)
	pose.hand = hands + Vector3(ON * creep, 0.0, 0.0)
	pose.lean = float(pose.lean) + LEAN
	# A standing thrust keeps both hands on, so its chest stays square.
	pose.yaw = 0.2 if move.direction == "run" else -0.3
	return pose


# Never more than about forty degrees off straight ahead, however near they are.
static func _toward(hand: Vector3, at: Vector3) -> Vector3:
	var ahead: float = maxf(at.x - hand.x, 0.5)
	return Vector3(ahead, clampf(at.y - hand.y, -ahead * 0.8, ahead * 0.8),
			clampf(at.z - hand.z, -ahead * 0.5, ahead * 0.5)).normalized()
