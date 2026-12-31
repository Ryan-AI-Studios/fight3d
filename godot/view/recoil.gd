# A light blow's stagger lives: he is knocked further back, catches his balance
# and brings the weapon back toward the guard. A heavy one has reel.gd.
extends RefCounted

const AttackPose := preload("res://view/attack_pose.gd")
const StruckLow := preload("res://view/struck_low.gd")
const MonkeyPose := preload("res://view/monkey/monkey_pose.gd")

## Ticks after the blow: knocked back furthest, caught, and back at the guard.
const BACK: float = 5.0
const CAUGHT: float = 12.0
const GUARD: float = 22.0
## The staff, held in one hand through the stagger, is turned this far round, in
## radians, so that its other end goes by his ribs and outside the elbow instead
## of into his chest; and the ticks over which it comes back.
const PAST_ROUND: float = 1.1
const PAST_END := Vector2(14.0, 20.0)


## Lays the moment over the stagger's shape. time is in ticks since the blow.
static func into(shape: Dictionary, fighter: Dictionary, time: float, height: float,
		rules: Dictionary, shape_of: Callable) -> void:
	_living(shape, fighter, time, height)
	StruckLow.into(shape, fighter, time, rules, shape_of)


static func _living(shape: Dictionary, fighter: Dictionary, time: float, height: float) -> void:
	if fighter.action != "stagger" or fighter.reeled_by != "" or int(fighter.parried) != 0:
		return
	var staff: bool = shape.has("grip")
	var back: float = smoothstep(0.0, BACK, time)
	var caught: float = smoothstep(BACK, CAUGHT, time)
	var home: float = smoothstep(CAUGHT, GUARD, time)
	var scale: float = height / MonkeyPose.TALL
	# Low on the way in: the staff to the outside of the front leg, the sword
	# down and drawn in.
	var low := Vector3(0.65, -0.65, 0.4).normalized()
	var at := Vector3(0.2, height * 0.5, 0.3)
	if staff:
		low = Vector3(0.35, -0.55, 0.75).normalized()
		at = Vector3(0.22, 0.66, 0.5) * scale + low * float(shape.grip)
	var guard: Dictionary = MonkeyPose.shown(MonkeyPose.guard(time), height) if staff \
			else AttackPose.guard(height)
	shape.hand = (shape.hand as Vector3).lerp(at, caught).lerp(guard.hand, home)
	shape.blade = (shape.blade as Vector3).normalized().slerp(low, caught).slerp(
			(guard.blade as Vector3).normalized(), home)
	if staff:
		var past: float = 1.0 - smoothstep(PAST_END.x, PAST_END.y, time)
		shape.blade = Basis(Vector3.UP, PAST_ROUND * past) * (shape.blade as Vector3).normalized()
	var lean: float = lerpf(lerpf(float(shape.lean), -0.5, back), 0.16, caught)
	shape.lean = lerpf(lean, 0.2 if staff else 0.08, home)
	# He gives at the knees as he catches himself.
	if shape.has("hip"):
		shape.hip = float(shape.hip) - height * 0.05 * caught * (1.0 - home)
