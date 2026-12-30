# The way out of a pose that was held: the sword comes back over a few ticks and
# not in one. Where a state's end is known and the next may block at once, it
# comes back inside that state's last ticks, so that whatever follows is shown
# true from its first tick. A state that nothing can hit out of at its start,
# and that opens far from what came before, eases in from what was last drawn.
extends RefCounted

const Cast := preload("res://view/cast_pose.gd")
const BodyPose := preload("res://view/body_pose.gd")
const Intent := preload("res://sim/intent.gd")
const InputWord := preload("res://sim/input_word.gd")

## Ticks each way takes, less where a state is shorter.
const TICKS: float = 8.0


## Changes shape, a pose as attack_pose.gd has it, for this fighter at this
## action time. memory is the drawer's own, kept between pictures.
static func ease(shape: Dictionary, fighter: Dictionary, rules: Dictionary, action_time: float,
		height: float, memory: Dictionary) -> void:
	var combat: Dictionary = rules.combat
	var action: String = fighter.action
	var phase: String = action
	var into: float = action_time
	# A Deflect that caught nothing drops the sword part way through.
	if action == "deflect" and action_time > float(combat.deflect_last) + 0.5:
		phase = "missed"
		into = action_time - float(combat.deflect_last)
	var free: Array[String] = ["idle", "step", "dash", "run"]
	if phase != memory.get("phase", ""):
		# Walking off while the sword is still being let down goes on letting it down.
		if phase in free and memory.get("phase", "") in free and memory.came == "deflect":
			memory.before = float(memory.before) + float(memory.into) + 1.0
		else:
			memory.came = memory.get("phase", "")
			memory.from = memory.get("last", {})
			memory.before = 0.0
		memory.phase = phase
	if phase in free and memory.came == "deflect":
		into += float(memory.before)
	memory.into = action_time
	var opening: float = 0.0
	match phase:
		"rise":
			opening = combat.rise_ticks
		"spring":
			opening = combat.spring_ticks
		"broke":
			opening = combat.throw_broke_ticks
		"land":
			opening = fighter.stun
		"missed":
			opening = combat.deflect_rest
		"idle", "step", "dash", "run":
			# A Deflect that catches frees him at once, with the sword still up.
			if memory.came == "deflect":
				opening = TICKS + 1.0
	var ticks: float = minf(TICKS, opening - 1.0)
	if into < ticks and not (memory.from as Dictionary).is_empty():
		shape.merge(Cast.blend(Cast.whole(memory.from), Cast.whole(shape),
				smoothstep(0.0, ticks, into)), true)
	var end: float = _end(fighter, combat)
	if end > 0.0 and action_time > end - TICKS:
		var goal: Dictionary = shape.duplicate()
		goal.merge(BodyPose.of(_next(fighter), 0.0, rules, height), true)
		shape.merge(Cast.blend(Cast.whole(shape), Cast.ready(goal),
				smoothstep(end - TICKS, end, action_time)), true)
	memory.last = shape.duplicate()


# The last tick of a state that ends by itself with the sword far from a guard,
# or 0 for any other.
static func _end(fighter: Dictionary, combat: Dictionary) -> float:
	match String(fighter.action):
		"stagger":
			# Deflected in the air, he is held until he lands, whenever that is.
			return 0.0 if int(fighter.parried) != 0 and int(fighter.y) > 0 else float(fighter.stun)
		"deflect":
			return float(combat.deflect_last) + float(combat.deflect_rest)
		"throw":
			return float(combat.throw_start) + float(combat.throw_live) - 1.0 + float(combat.throw_rest)
		"toss":
			return combat.throw_recover_ticks
	return 0.0


# What he will be in next, as far as what he holds tells.
static func _next(fighter: Dictionary) -> String:
	if int(fighter.word) & InputWord.GUARD == 0:
		return "idle"
	return "duck" if int(fighter.held) & Intent.DOWN != 0 else "guard"
