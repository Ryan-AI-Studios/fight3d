# The beaten fighter's stance while the Final Stroke is offered: it sways, head
# down, sags further as the time runs out, and so goes over into the fall
# without a jump. Any fighter takes it, since it is laid over their own poses.
extends RefCounted

const Reactions := preload("res://sim/reactions.gd")
const BodyPose := preload("res://view/body_pose.gd")
const Units := preload("res://view/units.gd")

## Ticks before the end over which the knees give.
const SAG: float = 50.0

## Per fighter: how far it had sagged when last seen dazed, or -1.
var _sagged: Array[float] = [-1.0, -1.0]


func lay(shape: Dictionary, state: Dictionary, rules: Dictionary, i: int) -> void:
	var fighter: Dictionary = state.fighters[i]
	var height: float = float(rules.fighters[fighter.who].height) / Units.METER
	var time: float = fighter.action_tick
	if fighter.action == Reactions.DAZED:
		_sagged[i] = clampf(1.0 - float(state.final_left) / SAG, 0.0, 1.0)
		shape.over = _stance(time, _sagged[i], rules, height)
		return
	if _sagged[i] < 0.0 or fighter.action != Reactions.FALL:
		_sagged[i] = -1.0
		return
	# From the sag into the ordinary fall, which starts upright.
	var part: float = smoothstep(0.0, float(rules.combat.fall_ticks) * 0.7, time)
	var from: Dictionary = _stance(0.0, _sagged[i], rules, height)
	var to: Dictionary = BodyPose.of(Reactions.FALL, time, rules, height)
	shape.over = {"lean": lerpf(from.lean, to.lean, part), "hip": lerpf(from.hip, to.hip, part),
			"legs": [(from.legs[0] as Vector2).lerp(to.legs[0], part),
				(from.legs[1] as Vector2).lerp(to.legs[1], part)]}


static func _stance(time: float, sag: float, rules: Dictionary, height: float) -> Dictionary:
	var pose: Dictionary = BodyPose.of("stagger", 8.0, rules, height)
	var slow: float = sin(time * TAU / 110.0)
	var quick: float = sin(time * TAU / 73.0 + 1.0)
	return {"lean": 0.22 + 0.13 * slow + 0.25 * sag, "tilt": 0.11 * quick,
			"hip": height * (0.43 + 0.008 * quick - 0.11 * sag),
			"hand": Vector3(0.18 + 0.06 * slow, height * (0.42 - 0.1 * sag), 0.22),
			"blade": Vector3(0.6, -0.8, 0.1 * quick).normalized(),
			"legs": [(pose.legs[0] as Vector2).lerp(Vector2(0.7, -1.2), sag),
				(pose.legs[1] as Vector2).lerp(Vector2(-0.1, -1.2), sag)]}
