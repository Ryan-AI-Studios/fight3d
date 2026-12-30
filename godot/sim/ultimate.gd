# The held scene of an Ultimate whose first strike landed. While it plays nothing
# else moves and the clock stands. The rules know only how long it is and what it
# takes at the end; what is seen in it is the view's.
extends RefCounted

const InputWord := preload("res://sim/input_word.gd")
const Attacks := preload("res://sim/attacks.gd")
const Reactions := preload("res://sim/reactions.gd")
const Combo := preload("res://sim/combo.gd")
const Energy := preload("res://sim/energy.gd")
const Events := preload("res://sim/events.gd")

## In state.scene_by, for each attacker.
const NONE: int = 0
const HIT: int = 1
const COUNTER: int = 2
## The Final Stroke's scene, held the same way. It deals nothing.
const FINAL: int = 3


static func begin(state: Dictionary, contact: Dictionary, tick: int, events: Array) -> void:
	var index: int = contact.attacker
	var attacker: Dictionary = state.fighters[index]
	var target: Dictionary = state.fighters[1 - index]
	state.scene_by[index] = COUNTER if contact.counter else HIT
	state.scene_left = contact.move.scene
	target.push_ticks = 0
	Events.emit(events, tick, "ultimate", index, Events.place(target), contact.move.damage,
			contact.move.name)


## One tick of the scene. Where matches are endless, Jump pressed anew skips it.
static func step(state: Dictionary, rules: Dictionary, inputs: Array, tick: int,
		events: Array) -> void:
	state.scene_left = int(state.scene_left) - 1
	var skippable: bool = int(rules.combat.endless) != 0
	# The end of a match may be skipped by either player once it has been seen.
	var final: int = state.scene_by.find(FINAL)
	if final >= 0:
		var length: int = rules.fighters[state.fighters[final].who].final_ticks
		skippable = length - int(state.scene_left) > int(rules.combat.final_skip_ticks)
	if skippable:
		for i: int in 2:
			var fresh: int = InputWord.clean(inputs[i]) & ~int(state.last_inputs[i])
			if fresh & InputWord.JUMP != 0:
				state.scene_left = 0
	if int(state.scene_left) == 0:
		_end(state, rules, tick, events)


static func _end(state: Dictionary, rules: Dictionary, tick: int, events: Array) -> void:
	var combat: Dictionary = rules.combat
	var by: Array = state.scene_by.duplicate()
	state.scene_by = [NONE, NONE]
	# Nothing pressed during the scene comes out after it.
	for fighter: Dictionary in state.fighters:
		(fighter.buffers as Array).fill(0)
		for key: String in ["jump_buffer", "throw_press", "deflect_wait"]:
			fighter[key] = 0
	var final: int = by.find(FINAL)
	if final >= 0:
		var loser: Dictionary = state.fighters[1 - final]
		Reactions.clear(loser)
		loser.action = Reactions.FALL
		loser.action_tick = 1
		Reactions.put_down(loser, Reactions.FINAL)
		# Tells final_stroke.gd that the match closes now.
		state.final_left = 0
		Events.emit(events, tick, "final_end", final, Events.place(loser))
		return
	# The strikers are let go first, so that two who struck each other both fall.
	for i: int in 2:
		var attacker: Dictionary = state.fighters[i]
		if by[i] != NONE and attacker.action == Attacks.ACTION:
			Attacks.clear(attacker)
			attacker.action = "idle"
			attacker.action_tick = 1
	for i: int in 2:
		if by[i] == NONE:
			continue
		var attacker: Dictionary = state.fighters[i]
		var target: Dictionary = state.fighters[1 - i]
		var move: Dictionary = rules.fighters[attacker.who].moves[
				rules.fighters[attacker.who].by_input["U"]]
		target.combo_energy = 1
		var damage: int = Combo.deal(target, combat, move.damage, by[i] == COUNTER,
				rules.fighters[attacker.who].damage_percent)
		Energy.landed(attacker, target, combat)
		Reactions.clear(target)
		Reactions.put_down(target, Reactions.ULTIMATE)
		if int(move.lies) != 0:
			# Already down. The ticks of the fall pass below 1, before which
			# nothing can be chosen, so that the times are those of a fall.
			target.action = Reactions.LIE
			target.action_tick = 1 - int(combat.fall_ticks)
		else:
			target.action = Reactions.FALL
			target.action_tick = 1
		var at: Array = Events.place(target)
		Events.emit(events, tick, "hit", i, at, damage, move.name)
		Events.emit(events, tick, "knockdown", i, at, damage, move.name)
	Events.emit(events, tick, "ultimate_end", 0, [0, 0, 0])
