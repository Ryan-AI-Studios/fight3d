# A copy left where the fighter stood, which repeats the next grounded strike of
# staff or foot a little later, from there, for less damage. It is not a body:
# nothing hits it, pushes it or stands against it. All it is lives on its owner:
# echo counts the ticks since it appeared and is 0 without one, echo_move is the
# strike it has taken up, echo_wait the ticks left before it starts that strike
# and echo_tick the strike's own tick.
extends RefCounted

const Fx := preload("res://sim/fx.gd")
const EchoCast := preload("res://sim/echo_cast.gd")
const Contact := preload("res://sim/contact.gd")
const Reactions := preload("res://sim/reactions.gd")
const Throws := preload("res://sim/throws.gd")
const Events := preload("res://sim/events.gd")

## The kinds of attack that are a strike.
const STRIKES: Array[String] = ["horizontal", "vertical", "kick"]


## Whether it has a strike out that can reach on this tick.
static func is_live(fighter: Dictionary, rules: Dictionary) -> bool:
	if int(fighter.echo_tick) == 0:
		return false
	var move: Dictionary = move_of(fighter, rules)
	var tick: int = fighter.echo_tick
	return tick >= int(move.start) and tick < int(move.start) + int(move.live)


## The strike the copy has taken up.
static func move_of(fighter: Dictionary, rules: Dictionary) -> Dictionary:
	return repeated(rules.fighters[fighter.who].moves, fighter.echo_move,
			int(fighter.echo_long) != 0)


## What the copy makes of this move. A stone staff cannot grow: of one he drew
## out it makes the ordinary strike, held in its wind-up so that it still begins
## to hit as late as his did.
static func repeated(moves: Dictionary, name: String, drawn_out: bool) -> Dictionary:
	var move: Dictionary = moves[name]
	if not drawn_out:
		return move
	var held: Dictionary = move.duplicate()
	held.start = move.long.start
	held.total = int(move.total) + int(move.long.start) - int(move.start)
	return held


## Appearing, taking up a strike and striking, one tick for both fighters. Only
## on a tick that is neither frozen nor held by a scene.
static func advance(state: Dictionary, rules: Dictionary, tick: int, events: Array) -> void:
	for i: int in 2:
		var fighter: Dictionary = state.fighters[i]
		var block: Dictionary = EchoCast.of(fighter, rules)
		if block.is_empty():
			continue
		if int(fighter.echo) == 0:
			if fighter.action == EchoCast.ACTION and int(fighter.action_tick) == int(block.cast_ticks):
				_appear(fighter, i, tick, events)
			continue
		fighter.echo = int(fighter.echo) + 1
		if fighter.echo_move == "":
			if int(fighter.echo) > int(block.last_ticks):
				clear(state, i, tick, events)
			else:
				_take_up(fighter, rules, block)
		elif int(fighter.echo_tick) == 0:
			_wait(state, rules, i, tick, events)
		else:
			var move: Dictionary = move_of(fighter, rules)
			# Its last live tick is over.
			if int(fighter.echo_tick) >= int(move.start) + int(move.live) - 1:
				clear(state, i, tick, events)
			else:
				fighter.echo_tick = int(fighter.echo_tick) + 1
				_swing(state, rules, i, tick, events)


## The contacts of this tick's copies, each with "echo". The move in them is a
## copy of the strike with its damage cut.
static func contacts(state: Dictionary, rules: Dictionary) -> Array:
	var result: Array = []
	for i: int in 2:
		var fighter: Dictionary = state.fighters[i]
		if int(fighter.echo_hit) != 0 or not is_live(fighter, rules):
			continue
		var target: Dictionary = state.fighters[1 - i]
		var move: Dictionary = move_of(fighter, rules)
		var copy: Dictionary = stand(fighter)
		# One held in a throw is the thrower's.
		if target.action == Throws.HELD or not Contact.can_touch(target, rules, move) \
				or not Contact.touches(copy, target, rules, move):
			continue
		var weaker: Dictionary = move.duplicate()
		weaker.damage = int(move.damage) * int(EchoCast.of(fighter, rules).damage_percent) / 100
		var contact: Dictionary = Contact.judge(copy, target, rules, weaker)
		contact.attacker = i
		contact.echo = true
		result.append(contact)
	return result


## The copy as the one striking: where it stands and faces. No answer to a
## follow-up is good against it, so it is never one.
static func stand(fighter: Dictionary) -> Dictionary:
	return {"x": fighter.echo_x, "y": 0, "z": fighter.echo_z, "facing": fighter.echo_facing,
			"riposte": 0}


## Call at the end of every tick, with all that happened in it. Its owner hit or
## grabbed before it strikes, it crumbles. It is gone with the round, and in an
## Ultimate's scene.
static func settle(state: Dictionary, rules: Dictionary, tick: int, events: Array,
		fighting: bool) -> void:
	var struck: Array[bool] = [false, false]
	for event: Dictionary in events:
		if event.kind in ["hit", "grab"]:
			struck[1 - int(event.who)] = true
	for i: int in 2:
		var fighter: Dictionary = state.fighters[i]
		if int(fighter.echo) == 0:
			continue
		var striking: bool = int(fighter.echo_tick) != 0 \
				and int(fighter.echo_tick) >= int(move_of(fighter, rules).start)
		if not fighting or int(state.scene_left) > 0 or struck[i] and not striking:
			clear(state, i, tick, events)


## Takes the copy away. shattered tells a Deflect from crumbling on its own.
static func clear(state: Dictionary, who: int, tick: int, events: Array,
		shattered: bool = false) -> void:
	var fighter: Dictionary = state.fighters[who]
	if int(fighter.echo) == 0:
		return
	Events.emit(events, tick, "echo_gone", who, [fighter.echo_x, 0, fighter.echo_z], int(shattered))
	for key: String in ["echo", "echo_x", "echo_z", "echo_facing", "echo_wait", "echo_tick",
			"echo_long", "echo_hit"]:
		fighter[key] = 0
	fighter.echo_move = ""


static func _appear(fighter: Dictionary, who: int, tick: int, events: Array) -> void:
	fighter.echo = 1
	fighter.echo_x = fighter.x
	fighter.echo_z = fighter.z
	fighter.echo_facing = fighter.facing
	Events.emit(events, tick, "echo", who, Events.place(fighter))


# The first grounded strike its owner begins is the one it repeats.
static func _take_up(fighter: Dictionary, rules: Dictionary, block: Dictionary) -> void:
	if fighter.attack == "" or int(fighter.attack_tick) != 1:
		return
	var move: Dictionary = rules.fighters[fighter.who].moves[fighter.attack]
	if not move.kind in STRIKES or int(move.cost) != 0 or move.direction in ["air", "perch"]:
		return
	fighter.echo_move = fighter.attack
	fighter.echo_wait = block.delay_ticks


# Waits out its lag, seeing whether the strike was drawn out, then turns to the
# opponent and begins.
static func _wait(state: Dictionary, rules: Dictionary, who: int, tick: int,
		events: Array) -> void:
	var fighter: Dictionary = state.fighters[who]
	if fighter.attack == fighter.echo_move and int(fighter.long) != 0:
		fighter.echo_long = 1
	fighter.echo_wait = int(fighter.echo_wait) - 1
	if int(fighter.echo_wait) > 0:
		return
	var other: Dictionary = state.fighters[1 - who]
	var dx: int = int(other.x) - int(fighter.echo_x)
	var dz: int = int(other.z) - int(fighter.echo_z)
	if dx != 0 or dz != 0:
		fighter.echo_facing = Fx.angle_of(dx, dz)
	fighter.echo_tick = 1
	_swing(state, rules, who, tick, events)


static func _swing(state: Dictionary, rules: Dictionary, who: int, tick: int,
		events: Array) -> void:
	var fighter: Dictionary = state.fighters[who]
	var move: Dictionary = move_of(fighter, rules)
	if int(fighter.echo_tick) == int(move.start):
		Events.emit(events, tick, "swing", who, [fighter.echo_x, 0, fighter.echo_z],
				move.damage, move.name)
		events[-1].echo = true
