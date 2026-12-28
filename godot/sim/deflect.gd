# Deflect: when it is up, what a strike caught by it does, and the one answer a
# deflected attacker has to the follow-up.
extends RefCounted

const Attacks := preload("res://sim/attacks.gd")
const Reactions := preload("res://sim/reactions.gd")

const ACTION: String = "deflect"


## Whether a strike reaching this fighter now is caught. The counter from a
## Deflect's stagger works only on the attacker's direct follow-up.
static func catches(fighter: Dictionary, attacker: Dictionary, combat: Dictionary) -> bool:
	if fighter.action == ACTION:
		var tick: int = fighter.action_tick
		return tick >= int(combat.deflect_first) and tick <= int(combat.deflect_last)
	var counter: int = fighter.counter_tick
	return counter >= 1 and counter <= int(combat.deflect_answer_ticks) \
			and int(attacker.riposte) == 2


## Moves a Deflect on by one tick. Returns false once it is over.
static func advance(fighter: Dictionary, combat: Dictionary) -> bool:
	if int(fighter.action_tick) >= int(combat.deflect_last) + int(combat.deflect_rest):
		return false
	fighter.action_tick = int(fighter.action_tick) + 1
	return true


## True on the one tick a Deflect, or an answer, has shown that it caught
## nothing: one that works ends before this.
static func missed(fighter: Dictionary, combat: Dictionary) -> bool:
	if fighter.action == ACTION:
		return int(fighter.action_tick) == int(combat.deflect_last) + 1
	return int(fighter.counter_tick) == int(combat.deflect_answer_ticks) + 1


## Spends the one answer of a deflected fighter. It costs: one that catches
## nothing leaves them held until the stagger and the usual rest are both over.
static func try_answer(fighter: Dictionary, combat: Dictionary) -> void:
	if fighter.action != Reactions.STAGGER or int(fighter.answer) == 0 \
			or int(fighter.deflect_wait) <= 0 or int(fighter.y) > 0:
		return
	fighter.answer = 0
	fighter.deflect_wait = 0
	fighter.counter_tick = 1
	fighter.stun = maxi(int(fighter.stun), int(fighter.action_tick)
			+ int(combat.deflect_answer_ticks) + int(combat.deflect_rest) - 1)


## The attacker staggers and the defender is free at once.
static func apply(attacker: Dictionary, defender: Dictionary, combat: Dictionary) -> void:
	Reactions.clear(attacker)
	attacker.action = Reactions.STAGGER
	attacker.action_tick = 0
	attacker.stun = combat.deflect_stagger
	attacker.parried = 1
	attacker.answer = 1
	# A press made before this is not the answer. One made from now on is.
	attacker.deflect_wait = 0
	attacker.push_ticks = 0
	# One knocked out of the air falls straight down.
	attacker.rise = 0
	attacker.gravity = combat.gravity
	attacker.vx = 0
	attacker.vz = 0
	Reactions.clear(defender)
	defender.action = "idle"
	defender.action_tick = 1
	defender.riposte = 1
