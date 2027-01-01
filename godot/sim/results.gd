# What a contact does. All attackers' parts are applied before any target's, so
# two hits on the same tick both land and neither player goes first.
extends RefCounted

const Tumble := preload("res://sim/tumble.gd")
const Fx := preload("res://sim/fx.gd")
const Deflect := preload("res://sim/deflect.gd")
const Reactions := preload("res://sim/reactions.gd")
const Events := preload("res://sim/events.gd")
const Actions := preload("res://sim/actions.gd")
const Combo := preload("res://sim/combo.gd")
const Energy := preload("res://sim/energy.gd")
const Ultimate := preload("res://sim/ultimate.gd")
const Perch := preload("res://sim/perch.gd")
const StoneEcho := preload("res://sim/stone_echo.gd")
const Contact := preload("res://sim/contact.gd")


static func apply(state: Dictionary, rules: Dictionary, contacts: Array, tick: int,
		events: Array) -> void:
	var combat: Dictionary = rules.combat
	# What each was doing and how high, before any of this tick's blows told.
	var before: Array = state.fighters.map(func(fighter: Dictionary) -> Array:
			return [fighter.action, int(fighter.y), Perch.is_up(fighter, rules), int(fighter.perch),
					int(Contact.is_ducking(fighter, rules))])
	for contact: Dictionary in contacts:
		var attacker: Dictionary = state.fighters[contact.attacker]
		var move: Dictionary = contact.move
		# A projectile's contact leaves what its thrower is doing alone, as a
		# copy's leaves its owner.
		if contact.has("echo"):
			attacker.echo_hit = 1
		elif not contact.has("shot"):
			attacker.hit = 1
			if not contact.deflected:
				# What may follow a move that reached: a timed blow, or a climb.
				attacker.rhythm = move.rhythm_ticks
				attacker.opened = int(not contact.blocked and move.cancel != "")
		if not contact.blocked and not contact.deflected and move.on_hit == "runs_past" \
				and not contact.has("echo"):
			_run_past(attacker, state.fighters[1 - int(contact.attacker)], combat)
		var freeze: int = combat.freeze_light
		if contact.deflected:
			freeze = combat.freeze_deflect
		elif contact.blocked:
			freeze = combat.freeze_block
		elif int(move.damage) >= int(combat.heavy_damage):
			freeze = combat.freeze_heavy
		state.freeze = maxi(int(state.freeze), freeze)
	for contact: Dictionary in contacts:
		var index: int = contact.attacker
		var echo: bool = contact.has("echo")
		# What strikes: the fighter, or its copy where that stands.
		var attacker: Dictionary = StoneEcho.stand(state.fighters[index]) if echo \
				else state.fighters[index]
		var target: Dictionary = state.fighters[1 - index]
		var first: int = events.size()
		var at: Array = [target.x, int(target.y) + (int(rules.fighters[target.who].height) >> 1),
				target.z]
		if contact.deflected and echo:
			# It shatters, its owner is untouched, and nobody's bar moves.
			_free(target)
			Events.emit(events, tick, "deflected", 1 - index, at, contact.move.damage, contact.move.name)
			StoneEcho.clear(state, index, tick, events, true)
		elif contact.deflected and contact.has("shot"):
			# It is gone, and whoever threw it is too far off to stagger.
			_free(target)
			Energy.gain(target, combat, combat.energy_deflect)
			Events.emit(events, tick, "shot_deflected", 1 - index, at, contact.move.damage,
					contact.move.name)
		elif contact.deflected:
			Deflect.apply(attacker, target, combat)
			Energy.gain(target, combat, combat.energy_deflect)
			# Its "who" is the one who deflected.
			Events.emit(events, tick, "deflected", 1 - index, at, contact.move.damage, contact.move.name)
		elif contact.blocked:
			_block(attacker, target, combat, contact.move)
			if not echo:
				Energy.gain(target, combat, combat.energy_hurt)
			if contact.move.energy != 0:
				Energy.chip(target, combat, contact.move.damage,
						rules.fighters[int(attacker.who)].damage_percent)
			Events.emit(events, tick, "block", index, at, contact.move.damage, contact.move.name)
		elif contact.move.ultimate != 0:
			Ultimate.begin(state, contact, tick, events)
		else:
			_hit(rules, attacker, target, contact, tick, events, at, before, state.view)
		# The picture and the sounds must not take these for its owner's own.
		if echo:
			for i: int in range(first, events.size()):
				events[i].echo = true


# The attacker goes through to a gap behind where the target will be pushed to.
static func _run_past(attacker: Dictionary, target: Dictionary, combat: Dictionary) -> void:
	var dx: int = int(target.x) - int(attacker.x)
	var dz: int = int(target.z) - int(attacker.z)
	attacker.push_dir = Fx.angle_of(dx, dz) if dx != 0 or dz != 0 else int(attacker.facing)
	# A target already launched goes on at the drift's speed for as long as it is up.
	var moved: int = combat.stagger_push
	if target.action == Reactions.LAUNCHED:
		moved = int(combat.air_drift_speed) * mini(int(combat.run_past_ticks), _air_ticks(
				target.y, _air_rise(target, combat), int(target.gravity) + int(combat.air_hit_gravity)))
	attacker.push_left = Fx.isqrt(dx * dx + dz * dz) + moved + int(combat.run_past_gap)
	attacker.push_ticks = combat.run_past_ticks
	attacker.pass_ticks = combat.run_past_ticks


static func _free(fighter: Dictionary) -> void:
	Reactions.clear(fighter)
	fighter.action = "idle"
	fighter.action_tick = 1


static func _push(target: Dictionary, attacker: Dictionary, distance: int, ticks: int) -> void:
	var dx: int = int(target.x) - int(attacker.x)
	var dz: int = int(target.z) - int(attacker.z)
	target.push_dir = Fx.angle_of(dx, dz) if dx != 0 or dz != 0 else int(attacker.facing)
	target.push_left = distance
	target.push_ticks = ticks


static func _react(target: Dictionary, action: String) -> void:
	Reactions.clear(target)
	target.action = action
	target.action_tick = 0


static func _block(attacker: Dictionary, target: Dictionary, combat: Dictionary,
		move: Dictionary) -> void:
	_react(target, Reactions.BLOCKSTUN)
	target.stun = move.block_stun
	_push(target, attacker, combat.close_push if move.direction == "close" else combat.block_push,
			combat.push_ticks)


static func _hit(rules: Dictionary, attacker: Dictionary, target: Dictionary, contact: Dictionary,
		tick: int, events: Array, at: Array, before: Array, view: int) -> void:
	var combat: Dictionary = rules.combat
	var move: Dictionary = contact.move
	var index: int = contact.attacker
	var airborne: bool = int(target.y) > 0
	if int(move.cost) > 0:
		target.combo_energy = 1
	var lived: bool = int(target.health) > 0
	var damage: int = Combo.deal(target, combat, move.damage, contact.counter,
			rules.fighters[int(attacker.who)].damage_percent)
	# A clean grounded strike that takes the last of a standing fighter: what the
	# Final Stroke is offered on.
	if lived and int(target.health) == 0 and int(combat.endless) == 0 and before[1 - index][1] == 0 \
			and before[1 - index][0] != Reactions.LAUNCHED and before[index][0] != Actions.AIR \
			and not before[1 - index][2] \
			and not contact.has("shot") and not contact.has("echo") \
			and move.kind in ["horizontal", "vertical", "kick"]:
		attacker.felled = 1
	if not contact.has("echo"):
		Energy.landed(attacker, target, combat)
	if contact.counter:
		Events.emit(events, tick, "counter", index, at, damage, move.name)
	Events.emit(events, tick, "hit", index, at, damage, move.name)
	if target.action == Reactions.LAUNCHED:
		# Drawing only: the turn the blow found him at, and which blow it was.
		var turned: int = Tumble.at(target)
		var twisted: int = Tumble.twist(target)
		var rate: int = turned - Tumble.at(target, 1)
		var since: int = target.action_tick
		# How far down he was, in eighths, as flight.gd settles him: over 8 ticks, or
		# the whole of a shorter fall. Struck again before the last blow's was drawn
		# out of him, what is left of that goes on.
		var past: int = maxi(-int(target.rise), 0) / maxi(int(target.gravity), 1)
		var whole: int = past + _air_ticks(target.y, target.rise,
				maxi(int(target.gravity), 1))
		var fell: int = maxi(mini(past * 8 / clampi(whole, 1, 8), 8),
				mini(int(target.down_fell), 8) - since)
		var was: String = target.reeled_by if int(target.air_hits) > 0 else ""
		_air_hit(attacker, target, combat)
		Reactions.put_down(target, Reactions.LAUNCH)
		target.down_turn = turned
		target.down_twist = twisted
		target.down_rate = rate
		target.down_since = since
		target.down_was = was
		target.down_fell = fell
		target.reeled_by = move.name
	elif airborne or before[1 - index][2]:
		# Off the ground without having been launched: a knockdown.
		_fall(attacker, target, combat)
		# Off the floor nothing stops him: back he goes until he is down.
		# On top of the staff his height is not in y, but he is just as far up.
		_drift(target, attacker, combat, combat.fall_ticks)
		Reactions.put_down(target, Reactions.AIR)
		Events.emit(events, tick, "knockdown", index, at, damage, move.name)
		if before[1 - index][2]:
			target.off_perch = before[1 - index][3]
			Reactions.put_down(target, Reactions.PERCH)
			Events.emit(events, tick, "knocked_off", index, at, damage, move.name)
	elif move.on_hit == "launch":
		_react(target, Reactions.LAUNCHED)
		Reactions.put_down(target, Reactions.LAUNCH)
		target.down_turn = Tumble.LAUNCHED_AT
		target.rise = move.launch_speed
		target.gravity = move.gravity
		target.air_hits = 0
		# At its own speed for the whole flight, where that is the longer.
		var up: int = maxi(_air_ticks(0, move.launch_speed, move.gravity), int(combat.launch_drift_ticks))
		_push(target, attacker, Fx.div_round(int(move.launch_drift) * up, combat.launch_drift_ticks), up)
		Events.emit(events, tick, "launch", index, at, damage, move.name)
	elif move.on_hit == "knockdown" or int(target.health) == 0 and int(combat.endless) == 0:
		_fall(attacker, target, combat)
		Reactions.put_down(target, Reactions.BEAM if move.kind == "beam" else Reactions.STRIKE, view)
		Events.emit(events, tick, "knockdown", index, at, damage, move.name)
	else:
		_react(target, Reactions.STAGGER)
		# For drawing only: which heavy blow he reels from.
		target.reeled_by = move.name if move.on_hit == "heavy" else ""
		target.stun = int(move.hit_stun) + (int(combat.counter_bonus_ticks) if contact.counter else 0)
		if move.on_hit == "heavy":
			_push(target, attacker, combat.heavy_push, combat.heavy_push_ticks)
		elif move.on_hit == "push_back":
			_push(target, attacker, combat.far_push, combat.far_push_ticks)
		else:
			_push(target, attacker, combat.close_push if move.direction == "close" \
					else combat.stagger_push, combat.push_ticks)
	# For drawing only, after all that clears it: he was hit while holding low.
	target.struck_low = before[1 - index][4]


static func _fall(attacker: Dictionary, target: Dictionary, combat: Dictionary) -> void:
	_react(target, Reactions.FALL)
	_push(target, attacker, combat.stagger_push, combat.push_ticks)


# Each further hit in the air keeps the target up less and pulls it down harder.
static func _air_hit(attacker: Dictionary, target: Dictionary, combat: Dictionary) -> void:
	_react(target, Reactions.LAUNCHED)
	target.rise = _air_rise(target, combat)
	target.gravity = int(target.gravity) + int(combat.air_hit_gravity)
	target.air_hits = int(target.air_hits) + 1
	_drift(target, attacker, combat, _air_ticks(target.y, target.rise, target.gravity))


# What the next blow in the air throws him up at.
static func _air_rise(target: Dictionary, combat: Dictionary) -> int:
	return maxi(int(combat.air_hit_speed)
			- int(combat.air_hit_speed_step) * int(target.air_hits), 0)


# The ticks until one this high and rising this fast is on the floor, as
# motion.gd moves him.
static func _air_ticks(y: int, rise: int, gravity: int) -> int:
	var ticks: int = 0
	while true:
		y += maxi(rise, -y)
		rise -= gravity
		ticks += 1
		if y <= 0 and rise < 0:
			break
	return ticks


# Back at an even speed for this many ticks. Only a wall stops him.
static func _drift(target: Dictionary, attacker: Dictionary, combat: Dictionary,
		ticks: int) -> void:
	_push(target, attacker, int(combat.air_drift_speed) * ticks, ticks)
