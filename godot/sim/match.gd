# The whole match is one Dictionary of integers, strings and arrays.
# advance changes it by one tick. rules is read only.
extends RefCounted

const Fx := preload("res://sim/fx.gd")
const InputWord := preload("res://sim/input_word.gd")
const Intent := preload("res://sim/intent.gd")
const History := preload("res://sim/history.gd")
const Actions := preload("res://sim/actions.gd")
const Movement := preload("res://sim/movement.gd")
const Bodies := preload("res://sim/bodies.gd")
const ViewAngle := preload("res://sim/view_angle.gd")

## Event ids are the tick times this, plus the order within the tick.
const EVENTS_PER_TICK: int = 256


static func new_state(rules: Dictionary) -> Dictionary:
	var half: int = int(rules.arena.start_distance) >> 1
	return {
		"tick": 0,
		"clock": int(rules.movement.round_ticks),
		"view": 0,
		"view_turn": 0,
		"freeze": 0,
		"projectiles": [],
		"fighters": [_fighter(rules, -half, 1), _fighter(rules, half, -1)],
	}


static func _fighter(rules: Dictionary, x: int, side: int) -> Dictionary:
	var buffers: Array = []
	buffers.resize(InputWord.BUTTONS.size())
	buffers.fill(0)
	return {
		"x": x, "y": 0, "z": 0,
		"vx": 0, "vy": 0, "vz": 0,
		"facing": 0 if side > 0 else Fx.HALF_TURN,
		"side": side,
		"up_side": side,
		"action": Actions.IDLE,
		"action_tick": 1,
		"health": int(rules.movement.max_health),
		"energy": 0,
		"word": 0,
		"held": 0,
		"move": 0,
		"buffers": buffers,
		"jump_buffer": 0,
		"presses": [],
	}


## inputs holds one input word per player. Returns this tick's events.
static func advance(state: Dictionary, rules: Dictionary, inputs: Array) -> Array:
	var events: Array = []
	var tick: int = int(state.tick) + 1
	var fighters: Array = state.fighters
	var frozen: bool = int(state.freeze) > 0

	# 1. Read both inputs into intents.
	var reads: Array = []
	for i: int in 2:
		var fighter: Dictionary = fighters[i]
		var read: Dictionary = Intent.read(fighter, fighters[1 - i], state.view, inputs[i])
		History.record(fighter, rules, tick, read.pressed)
		Actions.buffer(fighter, rules, read)
		reads.append(read)

	if frozen:
		state.freeze = int(state.freeze) - 1
	else:
		# 2. Turn intents into actions.
		for i: int in 2:
			var began: String = Actions.choose(fighters[i], rules, reads[i])
			if began != "":
				_emit(events, tick, began, i)
		_move(state, rules)
		# 4. to 6. Projectiles and contacts arrive with attacks.
		# 7. Timers, the view angle and match flow.
		for fighter: Dictionary in fighters:
			Actions.age_buffers(fighter)
		state.clock = maxi(int(state.clock) - 1, 0)
		ViewAngle.follow(state, rules.movement.view_turn_rate)
	state.tick = tick
	return events


# 3. Move both fighters from the same positions, keep them apart and inside.
static func _move(state: Dictionary, rules: Dictionary) -> void:
	var first: Dictionary = state.fighters[0]
	var second: Dictionary = state.fighters[1]
	var old_dx: int = int(second.x) - int(first.x)
	var old_dz: int = int(second.z) - int(first.z)
	Movement.set_velocity(first, second, rules)
	Movement.set_velocity(second, first, rules)
	for fighter: Dictionary in [first, second]:
		fighter.x = int(fighter.x) + int(fighter.vx)
		fighter.y = int(fighter.y) + int(fighter.vy)
		fighter.z = int(fighter.z) + int(fighter.vz)
	Bodies.resolve(first, second, rules, old_dx, old_dz, state.view)
	Movement.face(first, second, rules)
	Movement.face(second, first, rules)


static func _emit(events: Array, tick: int, kind: String, who: int) -> void:
	events.append({"id": tick * EVENTS_PER_TICK + events.size(), "tick": tick,
			"kind": kind, "who": who})
