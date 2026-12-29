# The beaten fighter while the Final Stroke is offered, and after one let pass:
# it sways, head down, sags, sinks to one knee and tips over onto its side. Any
# fighter takes it, since it is laid over their own poses.
extends RefCounted

const BodyPose := preload("res://view/body_pose.gd")

## Ticks before the end over which it sags.
const SAG: float = 70.0
## Ticks after the time runs out: down on the knee by the first, tipping from the
## second, on the floor at the third.
const KNEE: float = 26.0
const TIP: float = 34.0
const LANDS: float = 64.0


## The pose laid over the dazed fighter, of this height.
static func swaying(state: Dictionary, rules: Dictionary, i: int, height: float) -> Dictionary:
	var sag: float = clampf(1.0 - float(state.final_left) / SAG, 0.0, 1.0)
	return _stance(float(state.fighters[i].action_tick), sag, rules, height)


## The pose this long after the time ran out.
static func falling(since: float, rules: Dictionary, height: float) -> Dictionary:
	var from: Dictionary = _stance(0.0, 1.0, rules, height)
	var down: float = smoothstep(0.0, KNEE, since)
	# Slow to start and fast at the floor, as a fall is.
	var over: float = clampf((since - TIP) / (LANDS - TIP), 0.0, 1.0)
	over *= over
	var front: Vector2 = (from.legs[0] as Vector2).lerp(Vector2(1.4, -1.45), down)
	var back: Vector2 = (from.legs[1] as Vector2).lerp(Vector2(-0.15, -1.65), down)
	return {"lean": lerpf(from.lean, 0.3, down), "tilt": 0.0,
			"hip": height * lerpf(float(from.hip) / height, 0.255, down),
			"hand": (from.hand as Vector3).lerp(Vector3(0.32, height * 0.2, 0.2), down),
			"blade": (from.blade as Vector3).lerp(Vector3(0.95, -0.25, 0.2), down).normalized(),
			"legs": [front.lerp(Vector2(0.5, -0.8), over), back.lerp(Vector2(0.0, -0.5), over)],
			# A little back too, away from the winner, so that it is not seen end on.
			"tip": 0.6 * over, "spin": PI * 0.5 * over, "lift": 0.15 * over, "slack": true,
			# On the floor: the model may settle its own weight there.
			"down": since >= LANDS}


static func _stance(time: float, sag: float, rules: Dictionary, height: float) -> Dictionary:
	var pose: Dictionary = BodyPose.of("stagger", 8.0, rules, height)
	var slow: float = sin(time * TAU / 110.0)
	var quick: float = sin(time * TAU / 73.0 + 1.0)
	# All of the sway dies as it sags, so that the fall starts where it left off.
	var loose: float = 1.0 - sag
	# "slack": a free hand a pose holds up hangs instead.
	return {"slack": true, "lean": 0.22 + 0.13 * slow * loose + 0.2 * sag, "tilt": 0.11 * quick * loose,
			"hip": height * (0.43 + 0.008 * quick * loose - 0.07 * sag),
			"hand": Vector3(0.18 + 0.06 * slow * loose, height * (0.42 - 0.08 * sag), 0.22),
			"blade": Vector3(0.6, -0.8, 0.1 * quick * loose).normalized(),
			"legs": [(pose.legs[0] as Vector2).lerp(Vector2(0.75, -1.1), sag),
				(pose.legs[1] as Vector2).lerp(Vector2(-0.15, -1.0), sag)]}
