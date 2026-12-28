# Small things thrown: each is one entry of state.projectiles, flies straight at
# a fixed speed and is gone once it has touched something or left the arena.
extends RefCounted

const Fx := preload("res://sim/fx.gd")
const Attacks := preload("res://sim/attacks.gd")
const Contact := preload("res://sim/contact.gd")
const Shapes := preload("res://sim/shapes.gd")
const Events := preload("res://sim/events.gd")


## Appears in front of the fighter, flying the way it faces.
static func spawn(state: Dictionary, rules: Dictionary, who: int, move: Dictionary, tick: int,
		events: Array) -> void:
	var fighter: Dictionary = state.fighters[who]
	var at: Array[int] = Fx.rotate(move.reach, 0, fighter.facing)
	var by: Array[int] = Fx.rotate(move.speed, 0, fighter.facing)
	var shot: Dictionary = {"who": who, "move": move.name, "x": int(fighter.x) + at[0],
			"y": int(rules.fighters[fighter.who].height) >> 1, "z": int(fighter.z) + at[1],
			"vx": by[0], "vz": by[1]}
	state.projectiles.append(shot)
	fighter.shot = 1
	Events.emit(events, tick, "projectile", who, Events.place(shot), move.damage, move.name)


static func advance(state: Dictionary, rules: Dictionary, tick: int, events: Array) -> void:
	var limit: int = rules.arena.radius
	var gone: Array[int] = []
	for i: int in state.projectiles.size():
		var shot: Dictionary = state.projectiles[i]
		shot.x = int(shot.x) + int(shot.vx)
		shot.z = int(shot.z) + int(shot.vz)
		if int(shot.x) * int(shot.x) + int(shot.z) * int(shot.z) > limit * limit:
			gone.append(i)
	remove(state, gone, tick, events)


## Opposing shots that touch both vanish, as does one the other's live beam reaches.
static func collide(state: Dictionary, rules: Dictionary, tick: int, events: Array) -> void:
	var shots: Array = state.projectiles
	var gone: Array[int] = []
	for i: int in shots.size():
		for j: int in range(i + 1, shots.size()):
			var near: int = _half(state, rules, shots[i]) + _half(state, rules, shots[j])
			if int(shots[i].who) != int(shots[j].who) and _within(shots[i], shots[j], near):
				gone.append_array([i, j])
	for who: int in state.fighters.size():
		var fighter: Dictionary = state.fighters[who]
		if fighter.attack == "":
			continue
		var move: Dictionary = Attacks.move_of(fighter, rules)
		if move.kind != "beam" or not Contact.is_live(fighter, rules):
			continue
		for i: int in shots.size():
			# A fighter's own beam passes what it threw.
			if int(shots[i].who) != who and Shapes.touches(move.kind, move.reach, move.cover, fighter.facing,
					int(shots[i].x) - int(fighter.x), int(shots[i].z) - int(fighter.z),
					_half(state, rules, shots[i]), move.from):
				gone.append(i)
	remove(state, gone, tick, events)


## The contacts of this tick's projectiles, each with "shot", its place in the list.
static func contacts(state: Dictionary, rules: Dictionary) -> Array:
	var result: Array = []
	for i: int in state.projectiles.size():
		var shot: Dictionary = state.projectiles[i]
		var who: int = shot.who
		var target: Dictionary = state.fighters[1 - who]
		var move: Dictionary = _move(state, rules, shot)
		var near: int = _half(state, rules, shot) + int(rules.movement.body_radius)
		if not Contact.can_touch(target, rules, move) or not _within(shot, target, near):
			continue
		# No answer to a follow-up is good against one: only a Deflect itself.
		var contact: Dictionary = Contact.judge({"riposte": 0}, target, rules, move)
		contact.attacker = who
		contact.shot = i
		result.append(contact)
	return result


## Removes the places listed, whatever their order or repeats.
static func remove(state: Dictionary, places: Array[int], tick: int, events: Array) -> void:
	var shots: Array = state.projectiles
	for i: int in range(shots.size() - 1, -1, -1):
		if places.has(i):
			var shot: Dictionary = shots[i]
			Events.emit(events, tick, "projectile_gone", shot.who, Events.place(shot), 0, shot.move)
			state.fighters[shot.who].shot = 0
			shots.remove_at(i)


static func _move(state: Dictionary, rules: Dictionary, shot: Dictionary) -> Dictionary:
	return rules.fighters[state.fighters[shot.who].who].moves[shot.move]


static func _half(state: Dictionary, rules: Dictionary, shot: Dictionary) -> int:
	return _move(state, rules, shot).cover


static func _within(first: Dictionary, second: Dictionary, distance: int) -> bool:
	var dx: int = int(second.x) - int(first.x)
	var dz: int = int(second.z) - int(first.z)
	return dx * dx + dz * dz < distance * distance
