# Poses two stand-ins as the match draws a hit and measures how far the blade or
# foot is from where it lands, for every move of every fighter. Not a suite.
extends RefCounted

const Match := preload("res://sim/match.gd")
const Contact := preload("res://sim/contact.gd")
const Loader := preload("res://data/loader.gd")
const Bodies := preload("res://view/bodies.gd")
const MatchView := preload("res://view/match_view.gd")
const Contacts := preload("res://view/match_contacts.gd")
const ContactPoint := preload("res://view/contact_point.gd")
const Units := preload("res://view/units.gd")

const TARGETS: Array[String] = ["standing", "crouching", "airborne"]
const REACHES: Array[String] = ["close", "middle", "full"]
## Feet this high for an opponent who has jumped, in sim units.
const AIRBORNE: int = 6000

var rules: Dictionary
## True to hit the other fighter of the two in the rules, not one like itself,
## and from a little to each side as well.
var cross: bool = false
# For each fighter in the rules, one body to attack and one to be hit.
var _bodies: Array = []


func _init(loaded: Dictionary = {}) -> void:
	rules = loaded if not loaded.is_empty() else Loader.load_rules().rules
	for fighter: Dictionary in rules.fighters:
		var pair: Array[Node3D] = []
		for i: int in 2:
			var body: Node3D = Bodies.make(fighter.name, float(fighter.height) / Units.METER, i)
			pair.append(body)
		_bodies.append(pair)


func free_bodies() -> void:
	for pair: Array in _bodies:
		for body: Node3D in pair:
			body.free()


## Each fighter once: the two of a test match may be the same.
func moves() -> Array:
	var all: Array = []
	var named: Array = []
	for who: int in rules.fighters.size():
		if named.has(rules.fighters[who].name):
			continue
		named.append(rules.fighters[who].name)
		for name: String in rules.fighters[who].moves:
			# What a projectile or a beam touches is not on a weapon.
			if not rules.fighters[who].moves[name].kind in ["projectile", "beam"]:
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
			for side: int in ([-1, 0, 1] if cross else [0]):
				var aside: int = side * _aside(move, distances[i])
				for tick: int in int(move.live):
					var result: Dictionary = _case(who, move, target, distances[i], tick, aside)
					if side != 0 and not result.hit:
						continue
					result.merge({"target": target, "reach": REACHES[i], "tick": tick, "side": side})
					cases.append(result)
	return cases


# Half as far to the side as the move still covers.
func _aside(move: Dictionary, distance: int) -> int:
	if move.kind == "horizontal":
		return roundi(sin(Units.radians(float(move.cover)) * 0.5) * distance)
	return int(move.cover) / 2 + 1500


## The same hit on an opponent drawn already reacting, as the frame of a hit
## shows one and as a combo finds one: the farthest the flash is from the weapon.
func reeling(who: int, name: String) -> float:
	var move: Dictionary = rules.fighters[who].moves[name]
	var most: float = 0.0
	for target: String in ["stagger", "launched"]:
		var full: int = _farthest(who, move, target)
		if full < 0:
			continue
		var close: int = mini(2 * int(rules.movement.body_radius), full)
		for distance: int in [close, (close + full) / 2, full]:
			var placed: float = _case(who, move, target, distance, 0).placed
			# At once: maxf() would let a later number hide one that is none.
			if not is_finite(placed):
				return INF
			most = maxf(most, placed)
	return most


## The cases the rules call a miss, where the drawn weapon must stay off the
## body: {"name", "gap"} at the first live tick and the ones after.
func misses(who: int, name: String) -> Array:
	var move: Dictionary = rules.fighters[who].moves[name]
	var radius: int = rules.movement.body_radius
	var full: int = _farthest(who, move, "standing")
	var places: Array = []
	if full >= 0:
		places.append(["beyond full reach", "standing", full + 1500, 0, 0])
	if move.kind == "horizontal":
		var round_to: float = Units.radians(float(move.cover)) + 0.7
		if round_to < PI * 0.85:
			places.append(["outside the arc", "standing", roundi(cos(round_to) * 14000.0),
					roundi(sin(round_to) * 14000.0), 0])
	else:
		var aside: int = int(move.cover) + radius + 2500
		places.append(["beside the lane", "standing", 10000, aside, 0])
		places.append(["beside the other side", "standing", 10000, -aside, 0])
	if move.height == "low":
		places.append(["jumping it", "airborne", 12000, 0, int(rules.combat.low_clear_height) + 500])
		places.append(["jumping high", "airborne", 12000, 0, AIRBORNE])
	var cases: Array = []
	for place: Array in places:
		for tick: int in int(move.live):
			var result: Dictionary = _case(who, move, place[1], place[2], tick, place[3], place[4])
			cases.append({"name": "%s, live tick %d" % [place[0], tick], "gap": result.gap,
					"hit": result.hit})
	return cases


## The most the drawn blade turns, in degrees, and the hips and the kicking foot
## move, in meters, in one tick of the move, aimed at an opponent there.
func speeds(who: int, name: String, x: int, z: int) -> Dictionary:
	var move: Dictionary = rules.fighters[who].moves[name]
	var body: Node3D = _bodies[who][0]
	var most: Dictionary = {"blade": 0.0, "hips": 0.0, "foot": 0.0}
	var before: Array = []
	for tick: int in int(move.total) + 1:
		var state: Dictionary = _state(who, move, "standing", x, 0)
		var fighter: Dictionary = state.fighters[0]
		fighter.attack_tick = tick
		fighter.action_tick = tick
		if move.direction == "up":
			# Off the floor as the rules have it on that tick.
			var last: int = int(move.start) + int(move.live) - 1
			fighter.y = rules.combat.up_height \
					if tick >= int(rules.combat.up_off_ground_from) and tick <= last else 0
		# Placed and aimed as the match does it: from how high the body is.
		body.position = Vector3.UP * float(fighter.y) / Units.METER
		body.rotation.y = 0.0
		var chest := Vector3(float(x) / Units.METER, MatchView.CHEST * _height(state.fighters[1])
				- body.position.y, float(z) / Units.METER)
		body.call("pose", fighter, rules, float(tick), float(tick), {"chest": chest})
		var foot: Node3D = body.call("kicking_foot")
		var hips: Node3D = foot.get_parent().get_parent().get_parent()
		var now: Array = [body.call("blade_direction"), ContactPoint._out(body, hips, Vector3.ZERO),
				body.call("ankle", 1)]
		if not before.is_empty():
			most.blade = maxf(most.blade, rad_to_deg((before[0] as Vector3).angle_to(now[0])))
			most.hips = maxf(most.hips, (before[1] as Vector3).distance_to(now[1]))
			most.foot = maxf(most.foot, (before[2] as Vector3).distance_to(now[2]))
		before = now
	return most


## Places an opponent may stand that bend the aim the farthest.
func corners(who: int, name: String) -> Array:
	var move: Dictionary = rules.fighters[who].moves[name]
	var full: int = _farthest(who, move, "standing")
	var spots: Array = [[2 * int(rules.movement.body_radius), 0]]
	if full >= 0:
		spots.append([full, 0])
	if move.kind == "horizontal":
		for side: float in [-1.0, 1.0]:
			var round_to: float = Units.radians(float(move.cover)) * side
			spots.append([roundi(cos(round_to) * 12000.0), roundi(sin(round_to) * 12000.0)])
	return spots


func _state(who: int, move: Dictionary, target: String, distance: int, tick: int) -> Dictionary:
	var state: Dictionary = Match.new_state(rules)
	var attacker: Dictionary = state.fighters[0]
	var other: Dictionary = state.fighters[1]
	attacker.who = who
	other.who = 1 - who if cross else who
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
	if target == "stagger" or target == "launched":
		other.action = target
		other.y = 100 if target == "launched" else 0
	elif target == "crouching":
		other.action = "duck"
	elif target == "airborne":
		other.action = "air"
		other.action_tick = int(rules.movement.air_ticks) / 2
		other.y = AIRBORNE
	return state


func _height(fighter: Dictionary) -> float:
	return float(rules.fighters[fighter.who].height) / Units.METER


# The farthest the rules let this move touch, or -1 if it cannot at all.
func _farthest(who: int, move: Dictionary, target: String) -> int:
	var low: int = -1
	for distance: int in range(2 * int(rules.movement.body_radius), int(move.reach) + 8000, 100):
		if not Contact.find(_state(who, move, target, distance, 0), rules, 0).is_empty():
			low = distance
	return low


func _case(who: int, move: Dictionary, target: String, distance: int, tick: int,
		aside: int = 0, up: int = -1) -> Dictionary:
	var state: Dictionary = _state(who, move, target, distance, tick)
	state.fighters[1].z = aside
	if up >= 0:
		state.fighters[1].y = up
	for i: int in 2:
		var fighter: Dictionary = state.fighters[i]
		var body: Node3D = _bodies[fighter.who][i]
		body.position = Units.point(fighter.x, fighter.y, fighter.z)
		body.rotation.y = -Units.radians(fighter.facing)
	for i: int in [1, 0]:
		var other: Dictionary = state.fighters[1 - i]
		var fighter: Dictionary = state.fighters[i]
		var body: Node3D = _bodies[fighter.who][i]
		var chest: Vector3 = body.transform.affine_inverse() * (Units.point(other.x, other.y, other.z)
				+ Vector3.UP * MatchView.CHEST * _height(other))
		# As drawn in a hit's freeze: one tick back and no blend.
		body.call("pose", fighter, rules, float(fighter.action_tick) - 1.0,
				float(fighter.attack_tick) - 1.0, {"chest": chest})
	var seen: Vector3 = _bodies[who][0].transform.affine_inverse() * (Units.point(
			state.fighters[1].x, state.fighters[1].y, state.fighters[1].z)
			+ Vector3.UP * MatchView.CHEST * _height(state.fighters[1]))
	var event: Dictionary = {"id": 1, "tick": 1, "kind": "hit", "who": 0, "x": state.fighters[1].x,
			"y": int(state.fighters[1].y) + (int(rules.fighters[state.fighters[1].who].height) >> 1), "z": 0,
			"strength": move.damage, "move": move.name}
	event.z = aside
	var aim: Vector3 = Contacts.read([event], state, rules)[0].position
	var weapon: Array = ContactPoint.weapon(_bodies[who][0], move)
	var skeleton: Array = ContactPoint.skeleton(_bodies[state.fighters[1].who][1])
	var flash: Vector3 = ContactPoint.place(aim, weapon, skeleton)
	var gap: float = INF
	for part: Array in weapon:
		for i: int in ContactPoint.SAMPLES + 1:
			gap = minf(gap, ContactPoint.outside(
					(part[0] as Vector3).lerp(part[1], float(i) / ContactPoint.SAMPLES), skeleton))
	return {"chest": seen, "flash": flash, "aim": aim, "fixed": ContactPoint.apart(aim, weapon), "placed": ContactPoint.apart(flash, weapon),
			"gap": maxf(gap, 0.0), "height": flash.y - aim.y,
			"hit": not Contact.find(state, rules, 0).is_empty()}
