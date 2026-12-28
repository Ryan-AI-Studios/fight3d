# Chooses what a fighter is doing on this tick.
extends RefCounted

const InputWord := preload("res://sim/input_word.gd")
const History := preload("res://sim/history.gd")
const Intent := preload("res://sim/intent.gd")
const Attacks := preload("res://sim/attacks.gd")
const Reactions := preload("res://sim/reactions.gd")

const IDLE: String = "idle"
const STEP: String = "step"
const RUN: String = "run"
const GUARD: String = "guard"
const DUCK: String = "duck"
const TAKEOFF: String = "takeoff"
const AIR: String = "air"
const LAND: String = "land"


## Free fighters may start something new and turn to face the opponent.
static func is_free(action: String) -> bool:
	return action in [IDLE, STEP, RUN, GUARD, DUCK]


## Remembers buttons, and an up press made with Guard held, until they can be used.
## A button keeps the direction that went with it when it was pressed, since a
## wait or a freeze must not change which attack was asked for.
static func buffer(fighter: Dictionary, rules: Dictionary, read: Dictionary, tick: int) -> void:
	var buffers: Array = fighter.buffers
	for i: int in InputWord.BUTTONS.size():
		if int(read.buttons) & InputWord.BUTTONS[i] != 0:
			buffers[i] = int(rules.movement.button_buffer_ticks) + 1
			fighter.aimed[i] = History.recent_direction(fighter, rules, tick)
	if int(read.pressed) & Intent.UP != 0 and int(fighter.word) & InputWord.GUARD != 0:
		fighter.jump_buffer = int(rules.movement.button_buffer_ticks) + 1


## Counts the buffers down at the end of a tick.
static func age_buffers(fighter: Dictionary) -> void:
	var buffers: Array = fighter.buffers
	for i: int in buffers.size():
		buffers[i] = maxi(int(buffers[i]) - 1, 0)
	fighter.jump_buffer = maxi(int(fighter.jump_buffer) - 1, 0)


## Sets action, action_tick and any attack. Returns the name of a movement
## action that began, "land" for a landing, or "".
static func choose(fighter: Dictionary, opponent: Dictionary, rules: Dictionary,
		read: Dictionary) -> String:
	var action: String = fighter.action
	var tick: int = fighter.action_tick
	var movement: Dictionary = rules.movement
	match action:
		TAKEOFF:
			var left: String = _sequence(fighter, tick, movement.takeoff_ticks, AIR)
			# A press remembered from takeoff is used on the first tick in the air.
			if left == AIR:
				Attacks.try_start(fighter, opponent, rules, true)
			return left
		AIR:
			return _air(fighter, opponent, rules)
		LAND:
			if tick < int(fighter.stun):
				fighter.action_tick = tick + 1
				return ""
		Attacks.ACTION:
			if Attacks.advance(fighter, opponent, rules):
				return ""
	if Reactions.is_reaction(action):
		var next: String = Reactions.advance(fighter, rules)
		if next == "":
			return ""
		if next != "free":
			var began: String = _begin(fighter, next)
			# A launched fighter lands here; the other steps are silent.
			return LAND if action == Reactions.LAUNCHED else ("" if began == next else began)
	return _free(fighter, opponent, rules, read)


static func _sequence(fighter: Dictionary, tick: int, length: int, next: String) -> String:
	if tick < length:
		fighter.action_tick = tick + 1
		return ""
	return _begin(fighter, next)


# A jump goes on, with at most one attack in it, until it lands.
static func _air(fighter: Dictionary, opponent: Dictionary, rules: Dictionary) -> String:
	var movement: Dictionary = rules.movement
	if int(fighter.action_tick) >= int(movement.air_ticks):
		# Landing in the middle of the attack costs longer. A button pressed on
		# this tick stays remembered for the ground.
		var busy: bool = fighter.attack != "" \
				and int(fighter.attack_tick) < int(Attacks.move_of(fighter, rules).total)
		var ticks: int = rules.combat.air_attack_land_ticks if busy else movement.land_ticks
		Attacks.clear(fighter)
		fighter.stun = ticks
		return _begin(fighter, LAND)
	if fighter.attack == "":
		Attacks.try_start(fighter, opponent, rules, true)
	else:
		fighter.attack_tick = int(fighter.attack_tick) + 1
	fighter.action_tick = int(fighter.action_tick) + 1
	return ""


static func _free(fighter: Dictionary, opponent: Dictionary, rules: Dictionary,
		read: Dictionary) -> String:
	# Able to act, so whatever combo there was is over.
	fighter.combo_hits = 0
	fighter.combo_damage = 0
	var movement: Dictionary = rules.movement
	var action: String = fighter.action
	var tick: int = fighter.action_tick
	var held: int = fighter.held
	var pressed: int = int(read.pressed) & Intent.DIRECTIONS
	if int(fighter.word) & InputWord.GUARD != 0:
		if int(fighter.jump_buffer) > 0:
			fighter.jump_buffer = 0
			return _begin(fighter, TAKEOFF)
	if Attacks.try_start(fighter, opponent, rules, false):
		return ""
	if int(fighter.word) & InputWord.GUARD != 0:
		return _keep(fighter, DUCK if held & Intent.DOWN != 0 else GUARD)
	if action == STEP:
		if pressed != 0 and tick + 1 >= int(movement.step_restart_tick):
			fighter.move = held
			return _begin(fighter, STEP)
		if tick < int(movement.step_ticks):
			# A diagonal pressed a moment apart still counts as one press.
			if pressed != 0 and tick < int(movement.step_redirect_ticks):
				fighter.move = held
			fighter.action_tick = tick + 1
			return ""
	elif action != RUN and pressed != 0:
		fighter.move = held
		return _begin(fighter, STEP)
	# A direction held past a step, or through something else, is a run.
	if held == 0:
		return _keep(fighter, IDLE)
	fighter.move = held
	return _keep(fighter, RUN)


static func _keep(fighter: Dictionary, action: String) -> String:
	if fighter.action != action:
		return _begin(fighter, action)
	fighter.action_tick = int(fighter.action_tick) + 1
	return ""


static func _begin(fighter: Dictionary, action: String) -> String:
	fighter.action = action
	fighter.action_tick = 1
	return "" if action == IDLE else action
