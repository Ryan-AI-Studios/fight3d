# What happens to a fighter that was hit: stagger, guard stun, falling, lying,
# rolling and getting up, and flying after a launch.
extends RefCounted

const InputWord := preload("res://sim/input_word.gd")
const Intent := preload("res://sim/intent.gd")

const STAGGER: String = "stagger"
const BLOCKSTUN: String = "blockstun"
const LAUNCHED: String = "launched"
const FALL: String = "fall"
const LIE: String = "lie"
const ROLL: String = "roll"
const RISE: String = "rise"


static func is_reaction(action: String) -> bool:
	return action in [STAGGER, BLOCKSTUN, LAUNCHED, FALL, LIE, ROLL, RISE]


## Nothing hits a fallen fighter until they are up.
static func is_down(action: String) -> bool:
	return action in [FALL, LIE, ROLL, RISE]


## Moves a reaction on by one tick. Returns the next action's name, or "" to
## stay, or "free" once the fighter may act on this tick.
static func advance(fighter: Dictionary, rules: Dictionary) -> String:
	var combat: Dictionary = rules.combat
	var tick: int = fighter.action_tick
	match String(fighter.action):
		STAGGER, BLOCKSTUN:
			return _until(fighter, int(fighter.stun), "free")
		LAUNCHED:
			# It lands once it is on the ground and no longer rising.
			if int(fighter.y) == 0 and int(fighter.rise) < 0:
				return LIE
			fighter.action_tick = tick + 1
			return ""
		FALL:
			return _until(fighter, int(combat.fall_ticks), LIE)
		LIE:
			var held: int = int(fighter.held) & (Intent.UP | Intent.DOWN)
			if held != 0:
				fighter.move = held
				return ROLL
			if int(fighter.word) & InputWord.GUARD != 0:
				return RISE
			return _until(fighter, int(combat.lie_ticks), RISE)
		ROLL:
			return _until(fighter, int(combat.roll_ticks), RISE)
		RISE:
			return _until(fighter, int(combat.rise_ticks), "free")
	return "free"


static func _until(fighter: Dictionary, length: int, next: String) -> String:
	if int(fighter.action_tick) >= length:
		return next
	fighter.action_tick = int(fighter.action_tick) + 1
	return ""
