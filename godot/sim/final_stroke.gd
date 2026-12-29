# The Final Stroke: after the clean blow that takes the match, the loser stands
# dazed and the winner has a short while for one last one. It is held like the
# scene of an Ultimate, by ultimate.gd.
extends RefCounted

const Fx := preload("res://sim/fx.gd")
const Actions := preload("res://sim/actions.gd")
const Attacks := preload("res://sim/attacks.gd")
const Reactions := preload("res://sim/reactions.gd")
const Ultimate := preload("res://sim/ultimate.gd")
const Throws := preload("res://sim/throws.gd")
const Events := preload("res://sim/events.gd")

const BOTH: int = 2


## Whether this round's end is one to offer it on: the match is taken, by one
## fighter still on their feet, with a clean grounded strike, and that fighter has
## a scene.
static func due(state: Dictionary, rules: Dictionary, winner: int) -> bool:
	if winner == BOTH:
		return false
	var mine: Dictionary = state.fighters[winner]
	var after: int = int(state.wins[winner]) + 1
	return int(state.fighters[1 - winner].health) == 0 and int(mine.felled) != 0 \
			and int(mine.y) == 0 and mine.action != Reactions.LAUNCHED \
			and not Reactions.is_down(mine.action) \
			and after >= int(rules.combat.rounds_to_win) and after > int(state.wins[1 - winner]) \
			and int(rules.fighters[mine.who].final_ticks) > 0


static func begin(state: Dictionary, rules: Dictionary, winner: int, tick: int,
		events: Array) -> void:
	var mine: Dictionary = state.fighters[winner]
	var loser: Dictionary = state.fighters[1 - winner]
	state.final_by = winner
	state.final_left = rules.combat.final_offer_ticks
	state.projectiles = []
	_end_as(loser, Reactions.DAZED)
	for key: String in ["combo_hits", "combo_damage", "combo_energy", "rise", "y", "vy"]:
		loser[key] = 0
	mine.offered = 1
	# Traded with a grab of the loser's, the winner is let go.
	if mine.action == Throws.HELD:
		_end_as(mine, Actions.IDLE)
	_still_standing(events, winner, tick)
	Events.emit(events, tick, "final_offer", winner, Events.place(loser),
			rules.combat.final_offer_ticks)


## One tick of the offer, after the fighters have acted. True once the match is
## to be closed.
static func step(state: Dictionary, rules: Dictionary, tick: int, events: Array) -> bool:
	if int(state.scene_left) > 0:
		return false
	# The scene has just ended, and ultimate.gd let the loser fall.
	if int(state.final_left) == 0:
		return true
	var by: int = state.final_by
	var winner: Dictionary = state.fighters[by]
	var loser: Dictionary = state.fighters[1 - by]
	# Past 1, the winner has been able to move, and the time runs.
	var armed: bool = int(winner.offered) > 1
	# actions.gd has dropped a request out of reach by the time the winner is free.
	if int(winner.asked) != 0 and Actions.is_free(winner.action) and winner.attack == "" \
			and _near(winner, loser, rules.combat.final_reach):
		winner.asked = 0
		_strike(state, rules, by, tick, events)
		return false
	# A request made in time is waited for.
	if not armed or int(state.freeze) > 0 \
			or int(state.final_left) == 1 and int(winner.asked) != 0:
		return false
	state.final_left = int(state.final_left) - 1
	if int(state.final_left) > 0:
		return false
	_end_as(loser, Reactions.FALL)
	Reactions.put_down(loser, Reactions.FINAL)
	Events.emit(events, tick, "final_fall", by, Events.place(loser))
	return true


## Forgets the offer as the match closes.
static func end(state: Dictionary) -> void:
	for fighter: Dictionary in state.fighters:
		fighter.offered = 0
		fighter.asked = 0
		(fighter.buffers as Array).fill(0)
	state.final_by = -1
	state.final_left = 0


static func _near(first: Dictionary, second: Dictionary, reach: int) -> bool:
	var dx: int = int(second.x) - int(first.x)
	var dz: int = int(second.z) - int(first.z)
	return Fx.isqrt(dx * dx + dz * dz) <= reach


static func _strike(state: Dictionary, rules: Dictionary, by: int, tick: int,
		events: Array) -> void:
	var winner: Dictionary = state.fighters[by]
	var loser: Dictionary = state.fighters[1 - by]
	_end_as(winner, Actions.IDLE)
	var dx: int = int(loser.x) - int(winner.x)
	var dz: int = int(loser.z) - int(winner.z)
	if dx != 0 or dz != 0:
		winner.facing = Fx.angle_of(dx, dz)
	loser.push_ticks = 0
	state.scene_by[by] = Ultimate.FINAL
	state.scene_left = rules.fighters[winner.who].final_ticks
	Events.emit(events, tick, "final_stroke", by, Events.place(loser), state.scene_left)


static func _end_as(fighter: Dictionary, action: String) -> void:
	Reactions.clear(fighter)
	fighter.action = action
	fighter.action_tick = 1


# The killing blow was told as a knockdown or a launch before it was known to end
# the match; the loser stays standing. Ids are counted again, so none repeats.
static func _still_standing(events: Array, winner: int, tick: int) -> void:
	for i: int in range(events.size() - 1, -1, -1):
		if events[i].who == winner and events[i].kind in ["knockdown", "launch"]:
			events.remove_at(i)
	for i: int in events.size():
		events[i].id = tick * Events.PER_TICK + i
