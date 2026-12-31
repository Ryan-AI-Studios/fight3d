# One struck while ducking is drawn from the low pose. A block is taken low for
# as long as the duck is held. A hit folds him from there and he comes up over
# the first ticks, since the rules let a high blow meet one who reels, and with
# the duck still held he goes down again over the last ones. Looks only, and all
# of it from the state, so a rewind draws the same.
extends RefCounted

const Intent := preload("res://sim/intent.gd")
const InputWord := preload("res://sim/input_word.gd")
const Cast := preload("res://view/cast_pose.gd")

## Ticks a hit takes to bring him up to the reaction's own pose.
const UP: float = 8.0
## Ticks a stagger takes to take him down again: longer, since he is still
## settling from the blow as he goes.
const DOWN_AGAIN: float = 13.0
## Meters the hands are thrown back as a hit comes in. The trunk bends to them,
## and left where the duck has them it would hardly move until the freeze is over.
const KNOCK: float = 0.11


## How much of the duck is left in the picture at this action time, 0 to 1.
static func share(fighter: Dictionary, time: float) -> float:
	match String(fighter.action):
		"blockstun":
			# The same test the rules make of how high he is.
			return float(int(fighter.word) & InputWord.GUARD != 0 and int(fighter.held) & Intent.DOWN != 0)
		"stagger", "fall", "launched":
			if int(fighter.get("struck_low", 0)) == 0:
				return 0.0
			var low: float = 1.0 - smoothstep(0.0, UP, time)
			# A stagger ends on his feet, so he is down as it ends and not after.
			if fighter.action == "stagger" and int(fighter.held) & Intent.DOWN != 0:
				var stun: float = float(fighter.stun)
				low = maxf(low, smoothstep(stun - DOWN_AGAIN, stun, time))
			return low
	return 0.0


## shape is the reaction's pose as drawn so far; shape_of makes this fighter's
## pose for an action.
static func into(shape: Dictionary, fighter: Dictionary, time: float, rules: Dictionary,
		shape_of: Callable) -> void:
	var low: float = share(fighter, time)
	if low <= 0.0:
		return
	var duck: Dictionary = shape_of.call("duck", time, rules)
	# The blow still throws the trunk back as far as it does a standing one.
	var jolt: float = float(shape.lean) - float((shape_of.call("guard", time, rules) as Dictionary).lean)
	duck.lean = float(duck.lean) + jolt
	var mixed: Dictionary = Cast.blend(Cast.whole(duck), Cast.whole(shape), 1.0 - low)
	# What the blend leaves alone, or the staff would be held and the body set
	# as when standing, and jump into the duck as the reaction ends.
	# tip and lift are a launch's, which begins from the duck and not up in the air.
	for key: String in ["grip", "grip2", "tilt", "sway", "tail", "tip", "lift"]:
		if mixed.has(key) and duck.has(key):
			mixed[key] = lerp(mixed[key], duck[key], low)
	# The duck plants no feet: its legs take over from the reaction's.
	if mixed.has("feet") and not duck.has("feet"):
		mixed.footing = float(mixed.get("footing", 1.0)) * (1.0 - low)
	if fighter.action == "stagger":
		var back := Vector3(KNOCK * (1.0 - smoothstep(0.0, UP, time)), 0.0, 0.0)
		for key: String in ["hand", "off_hand"]:
			mixed[key] = (mixed[key] as Vector3) - back
	shape.merge(mixed, true)
