# Poses two stand-ins as the match draws a hit and measures how far the blade or
# foot is from where it lands, for every move of every fighter. Not a suite.
extends RefCounted

const Match := preload("res://sim/match.gd")
const Contact := preload("res://sim/contact.gd")
const Loader := preload("res://data/loader.gd")
const StandIn := preload("res://view/stand_in.gd")
const MatchView := preload("res://view/match_view.gd")
const Contacts := preload("res://view/match_contacts.gd")
const ContactPoint := preload("res://view/contact_point.gd")
const Units := preload("res://view/units.gd")

const TARGETS: Array[String] = ["standing", "crouching", "airborne"]
const REACHES: Array[String] = ["close", "middle", "full"]
## Feet this high for an opponent who has jumped, in sim units.
const AIRBORNE: int = 6000

var rules: Dictionary = Loader.load_rules().rules
var _bodies: Array[Node3D] = []


func _init() -> void:
	for i: int in 2:
		var body := StandIn.new()
		body.build(float(rules.fighters[i].height) / Units.METER, Color.WHITE)
		_bodies.append(body)


func free_bodies() -> void:
	for body: Node3D in _bodies:
		body.free()


func moves() -> Array:
	var all: Array = []
	for who: int in rules.fighters.size():
		for name: String in rules.fighters[who].moves:
			all.append([who, name])
	return all


## One entry for each case the rules let hit, and each tick it can hit on:
## {"target", "reach", "tick", "fixed", "placed", "gap", "height"}. fixed is how
## far the weapon is from the named height, placed how far from the flash, gap
## how far the weapon is from the body, height the flash's from the named one.
func measure(who: int, name: String) -> Array:
	var move: Dictionary = rules.fighters[who].moves[name]
	var cases: Array = []
	for target: String in TARGETS:
		var full: int = _farthest(who, move, target)
		if full < 0:
			continue
		var close: int = 2 * int(rules.movement.body_radius)
		var distances: Array[int] = [mini(close, full), (mini(close, full) + full) / 2, full]
		for i: int in 3:
			for tick: int in int(move.live):
				var result: Dictionary = _case(who, move, target, distances[i], tick)
				result.merge({"target": target, "reach": REACHES[i], "tick": tick})
				cases.append(result)
	return cases


func _state(who: int, move: Dictionary, target: String, distance: int, tick: int) -> Dictionary:
	var state: Dictionary = Match.new_state(rules)
	var attacker: Dictionary = state.fighters[0]
	var other: Dictionary = state.fighters[1]
	attacker.who = who
	other.who = who
	attacker.x = 0
	other.x = distance
	attacker.z = 0
	other.z = 0
	attacker.facing = 0
	other.facing = int(Units.TURN) >> 1
	attacker.action = "attack"
	attacker.attack = move.name
	attacker.attack_tick = int(move.start) + tick
	attacker.action_tick = attacker.attack_tick
	if move.direction == "air":
		attacker.y = AIRBORNE
	elif move.direction == "up" and int(attacker.attack_tick) >= int(rules.combat.up_off_ground_from):
		attacker.y = rules.combat.up_height
	if target == "crouching":
		other.action = "duck"
	elif target == "airborne":
		other.action = "air"
		other.action_tick = int(rules.movement.air_ticks) / 2
		other.y = AIRBORNE
	return state


# The farthest the rules let this move touch, or -1 if it cannot at all.
func _farthest(who: int, move: Dictionary, target: String) -> int:
	var low: int = -1
	for distance: int in range(2 * int(rules.movement.body_radius), int(move.reach) + 8000, 100):
		if not Contact.find(_state(who, move, target, distance, 0), rules, 0).is_empty():
			low = distance
	return low


func _case(who: int, move: Dictionary, target: String, distance: int, tick: int) -> Dictionary:
	var state: Dictionary = _state(who, move, target, distance, tick)
	for i: int in 2:
		var fighter: Dictionary = state.fighters[i]
		var body: Node3D = _bodies[i]
		body.position = Units.point(fighter.x, fighter.y, fighter.z)
		body.rotation.y = -Units.radians(fighter.facing)
	for i: int in [1, 0]:
		var other: Dictionary = state.fighters[1 - i]
		var chest: Vector3 = _bodies[i].transform.affine_inverse() * (Units.point(other.x, other.y, other.z)
				+ Vector3.UP * MatchView.CHEST * float(rules.fighters[1 - i].height) / Units.METER)
		var fighter: Dictionary = state.fighters[i]
		# As drawn in a hit's freeze: one tick back and no blend.
		_bodies[i].call("pose", fighter, rules, float(fighter.action_tick) - 1.0,
				float(fighter.attack_tick) - 1.0, {"chest": chest})
	var event: Dictionary = {"id": 1, "tick": 1, "kind": "hit", "who": 0, "x": state.fighters[1].x,
			"y": int(state.fighters[1].y) + (int(rules.fighters[who].height) >> 1), "z": 0,
			"strength": move.damage, "move": move.name}
	var aim: Vector3 = Contacts.read([event], state, rules)[0].position
	var weapon: Array = ContactPoint.weapon(_bodies[0], move)
	var skeleton: Array = ContactPoint.skeleton(_bodies[1])
	var flash: Vector3 = ContactPoint.place(aim, weapon, skeleton)
	var gap: float = INF
	for part: Array in weapon:
		for i: int in ContactPoint.SAMPLES + 1:
			gap = minf(gap, ContactPoint.outside(
					(part[0] as Vector3).lerp(part[1], float(i) / ContactPoint.SAMPLES), skeleton))
	return {"fixed": ContactPoint.apart(aim, weapon), "placed": ContactPoint.apart(flash, weapon),
			"gap": maxf(gap, 0.0), "height": flash.y - aim.y}
