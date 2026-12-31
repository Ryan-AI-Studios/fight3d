# The whole match is one Dictionary of integers, strings and arrays.
# advance changes it by one tick. rules is read only.
extends RefCounted

const Fx := preload("res://sim/fx.gd")
const InputWord := preload("res://sim/input_word.gd")
const Intent := preload("res://sim/intent.gd")
const Rounds := preload("res://sim/rounds.gd")
const Throws := preload("res://sim/throws.gd")
const Deflect := preload("res://sim/deflect.gd")
const History := preload("res://sim/history.gd")
const Actions := preload("res://sim/actions.gd")
const Close := preload("res://sim/close.gd")
const Movement := preload("res://sim/movement.gd")
const Bodies := preload("res://sim/bodies.gd")
const ViewAngle := preload("res://sim/view_angle.gd")
const Attacks := preload("res://sim/attacks.gd")
const Contact := preload("res://sim/contact.gd")
const Results := preload("res://sim/results.gd")
const Events := preload("res://sim/events.gd")
const Projectiles := preload("res://sim/projectiles.gd")
const Beams := preload("res://sim/beams.gd")
const Ultimate := preload("res://sim/ultimate.gd")
const Perch := preload("res://sim/perch.gd")
const FalseStep := preload("res://sim/false_step.gd")
const StoneEcho := preload("res://sim/stone_echo.gd")
const EchoCast := preload("res://sim/echo_cast.gd")


static func new_state(rules: Dictionary) -> Dictionary:
	var half: int = int(rules.arena.start_distance) >> 1
	return {
		"tick": 0,
		"clock": int(rules.movement.round_ticks),
		"phase": Rounds.FIGHT, "phase_ticks": 0, "round": 1, "wins": [0, 0],
		"winner": Rounds.NOBODY, "last_inputs": [0, 0],
		"view": 0,
		"view_turn": 0,
		"freeze": 0,
		"projectiles": [],
		"scene_left": 0, "scene_by": [0, 0],
		"final_by": -1, "final_left": 0,
		"fighters": [_fighter(rules, 0, -half, 1), _fighter(rules, 1, half, -1)],
	}


static func _fighter(rules: Dictionary, who: int, x: int, side: int) -> Dictionary:
	var buffers: Array = []
	buffers.resize(InputWord.BUTTONS.size())
	buffers.fill(0)
	return {
		"who": who,
		"x": x, "y": 0, "z": 0,
		"vx": 0, "vy": 0, "vz": 0,
		"facing": 0 if side > 0 else Fx.HALF_TURN,
		"side": side,
		"up_side": side,
		"action": Actions.IDLE,
		"action_tick": 1,
		"health": int(rules.fighters[who].health),
		"energy": int(rules.combat.energy_start), "combo_energy": 0, "shot": 0, "denied": 0,
		"word": 0,
		"held": 0,
		"move": 0,
		"buffers": buffers,
		"aimed": buffers.map(func(_count: int) -> int: return 0),
		"jump_buffer": 0,
		"dash_left": 0,
		"dash_press": 0,
		"dash_wait": 0,
		"presses": [],
		"attack": "", "attack_tick": 0, "hit": 0, "queued": "",
		"stun": 0, "combo_hits": 0, "combo_damage": 0,
		"push_left": 0, "push_ticks": 0, "push_dir": 0, "pass_ticks": 0,
		"rise": 0, "gravity": 0, "air_hits": 0,
		"leap_x": 0, "leap_z": 0,
		"throw_press": 0, "throw_away": 0, "throw_safe": 0, "deflect_wait": 0,
		"parried": 0, "answer": 0, "counter_tick": 0, "riposte": 0, "calm": 0,
		"felled": 0, "offered": 0, "asked": 0, "down_at": -1000,
		# Stances: ticks on the weapon, a held move drawn out, a blow's openings,
		# and the path of a roll round the opponent.
		# off_perch is how long he had sat when he hopped or was knocked off the
		# weapon; only the picture reads it.
		"down_by": 0, "down_left": 0, "down_ticks": 0, "down_rolled": 0, "down_turn": 0, "down_twist": 0, "down_rate": 0, "down_since": 0, "down_fell": 0, "down_was": "", "reeled_by": "", "struck_low": 0,
		"perch": 0, "long": 0, "rhythm": 0, "opened": 0, "off_perch": 0,
		"roll_x": 0, "roll_z": 0, "roll_from": 0, "roll_far": 0, "roll_side": 0,
		# A stone copy left standing: see stone_echo.gd.
		"echo": 0, "echo_x": 0, "echo_z": 0, "echo_facing": 0, "echo_move": "",
		"echo_wait": 0, "echo_tick": 0, "echo_long": 0, "echo_hit": 0,
	}


## A match as it starts: the first round opening. new_state is already fighting,
## which is what most tests want.
static func opening_state(rules: Dictionary) -> Dictionary:
	var state: Dictionary = new_state(rules)
	state.phase = Rounds.OPENING
	state.phase_ticks = rules.combat.round_open_ticks
	return state


## inputs holds one input word per player. Returns this tick's events.
static func advance(state: Dictionary, rules: Dictionary, inputs: Array) -> Array:
	var events: Array = []
	var tick: int = int(state.tick) + 1
	var fighters: Array = state.fighters
	var frozen: bool = int(state.freeze) > 0
	var held: bool = int(state.scene_left) > 0

	# Only while a round is fought does anything the players hold count.
	var fighting: bool = Rounds.is_fighting(state)
	# 1. Read both inputs into intents.
	var reads: Array = []
	for i: int in 2:
		var fighter: Dictionary = fighters[i]
		var read: Dictionary = Intent.read(fighter, fighters[1 - i], state.view,
				inputs[i] if fighting else 0)
		History.record(fighter, rules, tick, read.pressed)
		Actions.buffer(fighter, rules, read, tick)
		reads.append(read)

	if held:
		Ultimate.step(state, rules, inputs, tick, events)
	elif frozen:
		state.freeze = int(state.freeze) - 1
		for fighter: Dictionary in fighters:
			Attacks.eat_early(fighter, rules, state.freeze)
	else:
		# 2. Turn intents into actions.
		# Seen before either acts, so that neither fighter's turn comes first.
		for i: int in 2:
			reads[i].near = Close.near(fighters[i], fighters[1 - i], rules)
		for i: int in 2:
			var began: String = Actions.choose(fighters[i], fighters[1 - i], rules, reads[i])
			if began != "":
				Events.emit(events, tick, began, i, Events.place(fighters[i]))
			if int(fighters[i].denied) != 0:
				fighters[i].denied = 0
				Events.emit(events, tick, "no_energy", i, Events.place(fighters[i]))
			if Deflect.missed(fighters[i], rules.combat):
				Events.emit(events, tick, "deflect_failed", i, Events.place(fighters[i]))
			_stances(fighters[i], rules, i, tick, events)
		Throws.settle(state, rules, fighting, tick, events)
		_move(state, rules)
		# 4. Projectiles fly, and new ones appear.
		Projectiles.advance(state, rules, tick, events)
		_swings(state, rules, tick, events)
		StoneEcho.advance(state, rules, tick, events)
		Projectiles.collide(state, rules, tick, events)
		Beams.clash(state, rules, tick, events)
		# 5. Find every contact for both fighters from the same positions.
		var contacts: Array = []
		var grabbed: Array[bool] = [false, false]
		for i: int in 2 if fighting else 0:
			var contact: Dictionary = Contact.find(state, rules, i)
			if not contact.is_empty():
				contacts.append(contact)
			grabbed[i] = Throws.grabs(state, rules, i)
		var shots: Array = Projectiles.contacts(state, rules) if fighting else []
		contacts.append_array(shots)
		if fighting:
			contacts.append_array(StoneEcho.contacts(state, rules))
		# 6. Resolve them together.
		Results.apply(state, rules, contacts, tick, events)
		Throws.apply(state, rules, grabbed, contacts, tick, events)
		var spent: Array[int] = []
		for contact: Dictionary in shots:
			spent.append(contact.shot)
		Projectiles.remove(state, spent, tick, events)
		# 7. Timers, the view angle and match flow.
		for fighter: Dictionary in fighters:
			Actions.age_buffers(fighter, rules)
		var running: bool = state.phase == Rounds.FIGHT and int(rules.combat.endless) == 0
		state.clock = maxi(int(state.clock) - int(running), 0)
		ViewAngle.follow(state, rules.movement.view_turn_rate)
	state.tick = tick
	Rounds.advance(state, rules, inputs, _fighter, tick, events)
	StoneEcho.settle(state, rules, tick, events, state.phase == Rounds.FIGHT)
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


# What began this tick of a stance, for sounds and effects.
static func _stances(fighter: Dictionary, rules: Dictionary, who: int, tick: int,
		events: Array) -> void:
	var kind: String = ""
	if fighter.action == Perch.ACTION and int(fighter.perch) == 1:
		kind = "perch"
	elif fighter.action in [Perch.HOP, FalseStep.ACTION, EchoCast.ACTION] \
			and int(fighter.action_tick) == 1:
		kind = fighter.action
	elif int(fighter.long) != 0 \
			and int(fighter.attack_tick) == int(rules.fighters[fighter.who].long_staff.at_tick):
		kind = "staff_grow"
	if kind != "":
		Events.emit(events, tick, kind, who, Events.place(fighter))


# A swing begins on the first live tick.
static func _swings(state: Dictionary, rules: Dictionary, tick: int, events: Array) -> void:
	for i: int in 2:
		var fighter: Dictionary = state.fighters[i]
		if fighter.attack == "":
			continue
		var move: Dictionary = Attacks.move_of(fighter, rules)
		if int(fighter.attack_tick) != int(move.start):
			continue
		if move.kind == "projectile":
			Projectiles.spawn(state, rules, i, move, tick, events)
		else:
			Events.emit(events, tick, "beam" if move.kind == "beam" else "swing", i,
					Events.place(fighter), move.damage, move.name)
