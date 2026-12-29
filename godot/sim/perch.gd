# A stance on top of the fighter's own upright weapon. The fighter stays at
# ground level in the rules and keeps its body: what changes is what reaches it.
# perch counts the ticks since the climb began, and is 0 off the weapon.
extends RefCounted

const Fx := preload("res://sim/fx.gd")
const InputWord := preload("res://sim/input_word.gd")

const ACTION: String = "perch"
const HOP: String = "hop_off"


## The fighter's stance from the data, or {} for one who has none.
static func of(fighter: Dictionary, rules: Dictionary) -> Dictionary:
	return rules.fighters[fighter.who].get("perch", {})


## Starts to climb, facing the opponent.
static func begin(fighter: Dictionary, opponent: Dictionary) -> void:
	fighter.action = ACTION
	fighter.action_tick = 1
	fighter.perch = 1
	var dx: int = int(opponent.x) - int(fighter.x)
	var dz: int = int(opponent.z) - int(fighter.z)
	if dx != 0 or dz != 0:
		fighter.facing = Fx.angle_of(dx, dz)


## Back on top after a move that stays there.
static func settle(fighter: Dictionary, rules: Dictionary) -> void:
	fighter.action = ACTION
	fighter.action_tick = int(of(fighter, rules).enter_ticks)


## High enough that attacks aimed at a standing body pass underneath.
static func is_up(fighter: Dictionary, rules: Dictionary) -> bool:
	if int(fighter.perch) == 0:
		return false
	return fighter.action != ACTION or int(fighter.action_tick) >= int(of(fighter, rules).up_from)


## What misses one who is up there. Lows, Verticals and beams strike the weapon.
static func misses(move: Dictionary) -> bool:
	if move.kind == "projectile":
		return true
	return move.height != "low" and move.kind in ["horizontal", "kick"]


## Whether the climb is over and an attack or a way down may be chosen.
static func is_settled(fighter: Dictionary, rules: Dictionary) -> bool:
	return fighter.action == ACTION and int(fighter.action_tick) >= int(of(fighter, rules).enter_ticks)


## Moves the stance or the hop down on by one tick. Returns false once the
## fighter is free.
static func advance(fighter: Dictionary, rules: Dictionary) -> bool:
	var stance: Dictionary = of(fighter, rules)
	var tick: int = fighter.action_tick
	if fighter.action == HOP:
		if tick >= int(stance.hop_ticks):
			fighter.off_perch = 0
			return false
	elif is_settled(fighter, rules) and (int(fighter.word) & InputWord.GUARD != 0
			or int(fighter.jump_buffer) > 0
			or int(fighter.perch) > int(stance.enter_ticks) + int(stance.stay_ticks)):
		fighter.jump_buffer = 0
		fighter.off_perch = fighter.perch
		fighter.perch = 0
		fighter.action = HOP
		fighter.action_tick = 1
		return true
	fighter.action_tick = tick + 1
	return true
