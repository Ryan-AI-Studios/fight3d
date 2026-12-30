# Throws: the reach for one, the grab, the time to break out of it, and what a
# throw that is not broken does. Every change to a pair is made here at once, so
# neither player goes first.
extends RefCounted

const Fx := preload("res://sim/fx.gd")
const InputWord := preload("res://sim/input_word.gd")
const Intent := preload("res://sim/intent.gd")
const Shapes := preload("res://sim/shapes.gd")
const Attacks := preload("res://sim/attacks.gd")
const Reactions := preload("res://sim/reactions.gd")
const Perch := preload("res://sim/perch.gd")
const Combo := preload("res://sim/combo.gd")
const Events := preload("res://sim/events.gd")
const Energy := preload("res://sim/energy.gd")

## Reaching for one, hit or miss.
const REACH: String = "throw"
## Holding the other, and being held.
const HOLD: String = "holding"
const HELD: String = "held"
## Recovering once the other has been thrown.
const TOSS: String = "toss"
## Both, once a throw is broken.
const BROKE: String = "broke"
## Throw's place among the buffered buttons.
const BUTTON: int = 4


static func is_throwing(action: String) -> bool:
	return action in [REACH, HOLD, HELD, TOSS, BROKE]


## Begins a reach if Throw is remembered, facing the opponent. Returns true if it did.
static func try_start(fighter: Dictionary, opponent: Dictionary) -> bool:
	var buffers: Array = fighter.buffers
	if int(buffers[BUTTON]) <= 0:
		return false
	Attacks.consume(buffers, BUTTON)
	Attacks.clear(fighter)
	fighter.throw_away = int(int(fighter.aimed[BUTTON]) & Intent.AWAY != 0)
	fighter.action = REACH
	fighter.action_tick = 1
	var dx: int = int(opponent.x) - int(fighter.x)
	var dz: int = int(opponent.z) - int(fighter.z)
	if dx != 0 or dz != 0:
		fighter.facing = Fx.angle_of(dx, dz)
	return true


## Moves a throw action on by one tick. Returns false once the fighter is free.
static func advance(fighter: Dictionary, combat: Dictionary) -> bool:
	var length: int = 0
	match String(fighter.action):
		REACH:
			length = int(combat.throw_start) + int(combat.throw_live) - 1 + int(combat.throw_rest)
		TOSS:
			length = combat.throw_recover_ticks
		BROKE:
			length = combat.throw_broke_ticks
		_:
			# Holding and held end together, in settle.
			fighter.action_tick = int(fighter.action_tick) + 1
			return true
	if int(fighter.action_tick) >= length:
		return false
	fighter.action_tick = int(fighter.action_tick) + 1
	return true


## Whether this fighter's reach takes hold of the other on this tick.
static func grabs(state: Dictionary, rules: Dictionary, index: int) -> bool:
	var attacker: Dictionary = state.fighters[index]
	var target: Dictionary = state.fighters[1 - index]
	var combat: Dictionary = rules.combat
	var tick: int = attacker.action_tick
	if attacker.action != REACH or tick < int(combat.throw_start) \
			or tick >= int(combat.throw_start) + int(combat.throw_live):
		return false
	if not _can_be_grabbed(target, combat) or Perch.is_up(target, rules):
		return false
	return Shapes.touches("vertical", combat.throw_reach, combat.throw_width, attacker.facing,
			int(target.x) - int(attacker.x), int(target.z) - int(attacker.z),
			rules.movement.body_radius)


# Not off the ground, down or only just up, and no throw joins a combo: hit and
# block stun are safe from it. A Deflect's stagger is not.
static func _can_be_grabbed(target: Dictionary, combat: Dictionary) -> bool:
	var action: String = target.action
	if int(target.y) > 0 or Reactions.is_down(action) or int(target.throw_safe) > 0:
		return false
	if action == Reactions.LAUNCHED or action == Reactions.BLOCKSTUN \
			or action in [HOLD, HELD, BROKE]:
		return false
	return action != Reactions.STAGGER or int(target.parried) != 0


## Applies this tick's grabs. A strike on the reaching fighter beats its throw,
## and two throws at once break each other.
static func apply(state: Dictionary, rules: Dictionary, grabbed: Array[bool], contacts: Array,
		tick: int, events: Array) -> void:
	for contact: Dictionary in contacts:
		if not contact.blocked and not contact.deflected:
			grabbed[1 - int(contact.attacker)] = false
	if grabbed[0] and grabbed[1]:
		_break(state, rules.combat, 0, true, tick, events)
		return
	for i: int in 2:
		if not grabbed[i]:
			continue
		var holder: Dictionary = state.fighters[i]
		var held: Dictionary = state.fighters[1 - i]
		holder.action = HOLD
		holder.action_tick = 1
		Reactions.clear(held)
		held.action = HELD
		held.action_tick = 1
		held.push_ticks = 0
		Events.emit(events, tick, "grab", i, Events.place(held))
		# A Throw pressed a little before the grab breaks it at once. A button
		# only held down does not: it takes a press.
		if int(held.throw_press) > 0:
			_break(state, rules.combat, 1 - i, false, tick, events)


## Breaks or finishes a hold.
static func settle(state: Dictionary, rules: Dictionary, fighting: bool, tick: int,
		events: Array) -> void:
	var combat: Dictionary = rules.combat
	for i: int in 2:
		var holder: Dictionary = state.fighters[i]
		var held: Dictionary = state.fighters[1 - i]
		if holder.action != HOLD or held.action != HELD:
			continue
		if int(held.throw_press) > 0 and int(held.action_tick) <= int(combat.throw_escape_ticks) + 1:
			_break(state, combat, 1 - i, false, tick, events)
		elif int(holder.action_tick) > int(combat.throw_escape_ticks):
			_throw(state, rules, i, fighting, tick, events)


# Both let go and are pushed apart, and neither is ahead.
# The event names who broke out, or, with a strength of 1, that two throws met.
static func _break(state: Dictionary, combat: Dictionary, who: int, clash: bool, tick: int,
		events: Array) -> void:
	var first: Dictionary = state.fighters[0]
	var second: Dictionary = state.fighters[1]
	var dx: int = int(second.x) - int(first.x)
	var dz: int = int(second.z) - int(first.z)
	var apart: int = Fx.isqrt(dx * dx + dz * dz)
	var way: int = Fx.angle_of(dx, dz) if apart > 0 else int(first.facing)
	var each: int = maxi((int(combat.throw_apart) - apart + 1) >> 1, 0)
	for i: int in 2:
		var fighter: Dictionary = state.fighters[i]
		Reactions.clear(fighter)
		# The press that broke it starts no throw of its own.
		fighter.throw_press = 0
		fighter.buffers[BUTTON] = 0
		fighter.action = BROKE
		fighter.action_tick = 1
		fighter.push_dir = way if i == 1 else (way + Fx.HALF_TURN) & Fx.MASK
		fighter.push_left = each
		fighter.push_ticks = combat.push_ticks
	Events.emit(events, tick, "escape", who, Events.place(first), int(clash))


static func _throw(state: Dictionary, rules: Dictionary, index: int, fighting: bool, tick: int,
		events: Array) -> void:
	var combat: Dictionary = rules.combat
	var holder: Dictionary = state.fighters[index]
	var target: Dictionary = state.fighters[1 - index]
	holder.action = TOSS
	holder.action_tick = 1
	if int(holder.throw_away) != 0:
		_swap(holder, target, int(rules.arena.radius) - int(rules.movement.body_radius))
	Reactions.clear(target)
	target.action = Reactions.FALL
	target.action_tick = 1
	Reactions.put_down(target, Reactions.THROW)
	var dx: int = int(target.x) - int(holder.x)
	var dz: int = int(target.z) - int(holder.z)
	target.push_dir = Fx.angle_of(dx, dz) if dx != 0 or dz != 0 else int(holder.facing)
	target.push_left = combat.stagger_push
	target.push_ticks = combat.push_ticks
	# A round already over takes no more damage.
	if not fighting:
		return
	var damage: int = Combo.deal(target, combat, combat.throw_damage, false,
			rules.fighters[int(holder.who)].damage_percent)
	Energy.landed(holder, target, combat)
	var at: Array = Events.place(target)
	Events.emit(events, tick, "hit", index, at, damage, "Throw")
	Events.emit(events, tick, "knockdown", index, at, damage, "Throw")
	state.freeze = maxi(int(state.freeze), int(combat.freeze_heavy))


# Puts the thrown fighter as far behind the thrower as it was in front. Where
# the arena's edge leaves no room there, both move in along that line.
static func _swap(holder: Dictionary, target: Dictionary, limit: int) -> void:
	var dx: int = int(target.x) - int(holder.x)
	var dz: int = int(target.z) - int(holder.z)
	var x: int = int(holder.x) - dx
	var z: int = int(holder.z) - dz
	var square: int = x * x + z * z
	if square > limit * limit:
		var length: int = Fx.isqrt(square - 1) + 1
		var inside_x: int = x * limit / length
		var inside_z: int = z * limit / length
		holder.x = int(holder.x) + inside_x - x
		holder.z = int(holder.z) + inside_z - z
		x = inside_x
		z = inside_z
	target.x = x
	target.z = z
	holder.facing = (int(holder.facing) + Fx.HALF_TURN) & Fx.MASK
