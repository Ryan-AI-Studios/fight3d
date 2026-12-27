# Chooses what a fighter is doing on this tick. Attacks will be added here.
extends RefCounted

const InputWord := preload("res://sim/input_word.gd")
const Intent := preload("res://sim/intent.gd")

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
static func buffer(fighter: Dictionary, rules: Dictionary, read: Dictionary) -> void:
	var buffers: Array = fighter.buffers
	for i: int in InputWord.BUTTONS.size():
		if int(read.buttons) & InputWord.BUTTONS[i] != 0:
			buffers[i] = int(rules.movement.button_buffer_ticks) + 1
	if int(read.pressed) & Intent.UP != 0 and int(fighter.word) & InputWord.GUARD != 0:
		fighter.jump_buffer = int(rules.movement.button_buffer_ticks) + 1


## Counts the buffers down at the end of a tick.
static func age_buffers(fighter: Dictionary) -> void:
	var buffers: Array = fighter.buffers
	for i: int in buffers.size():
		buffers[i] = maxi(int(buffers[i]) - 1, 0)
	fighter.jump_buffer = maxi(int(fighter.jump_buffer) - 1, 0)


## Sets action and action_tick. Returns the name of an action that began, or "".
static func choose(fighter: Dictionary, rules: Dictionary, read: Dictionary) -> String:
	var action: String = fighter.action
	var tick: int = fighter.action_tick
	var movement: Dictionary = rules.movement
	match action:
		TAKEOFF:
			return _sequence(fighter, tick, movement.takeoff_ticks, AIR)
		AIR:
			return _sequence(fighter, tick, movement.air_ticks, LAND)
		LAND:
			if tick < int(movement.land_ticks):
				fighter.action_tick = tick + 1
				return ""
	return _free(fighter, movement, read)


static func _sequence(fighter: Dictionary, tick: int, length: int, next: String) -> String:
	if tick < length:
		fighter.action_tick = tick + 1
		return ""
	return _begin(fighter, next)


static func _free(fighter: Dictionary, movement: Dictionary, read: Dictionary) -> String:
	var action: String = fighter.action
	var tick: int = fighter.action_tick
	var held: int = fighter.held
	var pressed: int = int(read.pressed) & Intent.DIRECTIONS
	if int(fighter.word) & InputWord.GUARD != 0:
		if int(fighter.jump_buffer) > 0:
			fighter.jump_buffer = 0
			return _begin(fighter, TAKEOFF)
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
