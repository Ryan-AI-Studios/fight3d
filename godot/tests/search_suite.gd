# Tries combo routes and reports the best damage found and how often the limit
# was reached. A beam search: at each length it keeps the most damaging states,
# so it can miss a route. It tries every standing move and follow-up, pressed as
# early as possible and a few ticks later, after each hit. It does not try
# running or air attacks.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Strike := preload("res://tests/strike_kit.gd")
const Kit := preload("res://tests/sim_kit.gd")

const BEAM: int = 24
const DEPTH: int = 5
const DELAYS: Array[int] = [0, 5]
## Distances a combo is opened from.
const RANGES: Array[int] = [9000, 14000, 19000]

var s := Strike.new()
var k: Kit = s.k
## Every combo found, counted as the search goes, and the best of them.
var _tried: int = 0
var _capped: int = 0
var _best: Dictionary = {"damage": 0, "hits": 0, "route": []}
var _deepest: int = 0


func run(t: Check) -> void:
	var limit: int = k.rules.combat.combo_damage_limit
	var frontier: Array = _openings()
	for depth: int in DEPTH - 1:
		var next: Array = []
		for node: Dictionary in frontier:
			next.append_array(_children(node))
		frontier = _keep(next)
	print("Combo search: best %d damage in %d hits, %s. Longest %d hits. Limit reached by %d of %d." % [
			_best.damage, _best.hits, " > ".join(PackedStringArray(_best.route)), _deepest, _capped,
			_tried])
	t.ok(_best.damage >= 198, "the search finds at least the easy combo, got %d" % _best.damage)
	t.ok(_best.damage <= limit, "no route is above %d" % limit)


func _tally(node: Dictionary) -> void:
	_tried += 1
	_capped += int(int(node.damage) >= int(k.rules.combat.combo_damage_limit))
	_deepest = maxi(_deepest, node.hits)
	if int(node.damage) > int(_best.damage):
		_best = node


# The most damaging node for each last move and way the target is left, and of
# those the most damaging, so that one strong opener cannot crowd out the rest.
func _keep(nodes: Array) -> Array:
	nodes.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.damage > b.damage)
	var seen: Dictionary = {}
	var kept: Array = []
	for node: Dictionary in nodes:
		var key: String = "%s %s" % [node.route[-1], node.state.fighters[1].action]
		if not seen.has(key) and kept.size() < BEAM:
			seen[key] = true
			kept.append(node)
	return kept


func _better(best: Dictionary, node: Dictionary, limit: int) -> Dictionary:
	_tried += 1
	_capped += int(int(node.damage) >= limit)
	return node if int(node.damage) > int(best.damage) else best


# Every standing move that hits from neutral, plain and as a Counter Hit.
func _openings() -> Array:
	var found: Array = []
	for name: String in s.moves:
		if not _standing(name):
			continue
		for distance: int in RANGES:
			for counter: bool in [false, true]:
				k.reset()
				s.apart(distance + int(s.moves[name].travel))
				if counter:
					# The dummy is in the start of a slow move.
					k.hold(0, Kit.D | Strike.V)
				k.hold(s.press(name))
				var node: Dictionary = _until_hit(name, 0, [name])
				if not node.is_empty():
					_tally(node)
					found.append(node)
	return _keep(found)


func _standing(name: String) -> bool:
	var move: Dictionary = s.moves[name]
	return move.string == 1 and move.direction != "air" and move.direction != "run"


# From the state just after a hit, tries each move and keeps those that combo.
func _children(node: Dictionary) -> Array:
	var found: Array = []
	var last: Dictionary = s.moves[node.route[-1]]
	var target: Dictionary = node.state.fighters[1]
	if target.action in ["fall", "lie"]:
		return found
	var busy: int = int(last.total) - int(node.state.fighters[0].attack_tick)
	for name: String in s.moves:
		var move: Dictionary = s.moves[name]
		var follows: bool = (last.follow as Array).has(name)
		if not follows and not _standing(name):
			continue
		# A staggered target is free before a slow move could reach it.
		var wait: int = int(last.live) - 1 if follows else busy
		if target.action == "stagger" and wait + int(move.start) > int(target.stun):
			continue
		for delay: int in DELAYS:
			k.state = (node.state as Dictionary).duplicate(true)
			k.events = []
			if not _press_after(name, move, follows, delay):
				continue
			var child: Dictionary = _until_hit(name, node.hits, node.route + [name])
			if not child.is_empty():
				_tally(child)
				found.append(child)
				break
	return found


# Presses a follow-up, or waits until free and taps the move's input.
func _press_after(name: String, move: Dictionary, follows: bool, delay: int) -> bool:
	var f: Dictionary = k.fighter(0)
	if not follows:
		while k.fighter(0).attack != "" or k.state.freeze > 0:
			k.hold(0)
	k.hold(0, 0, delay + 1)
	for tap: int in 6:
		k.hold(Strike.BUTTONS[move.button] if follows else s.press(name))
		f = k.fighter(0)
		if f.attack == name or f.queued == name:
			return true
		k.hold(0)
		if k.fighter(0).attack == name:
			return true
	return false


# Plays on until this move's hit, while the combo still holds. {} if it does not.
func _until_hit(name: String, hits: int, route: Array) -> Dictionary:
	for i: int in 90:
		var target: Dictionary = k.fighter(1)
		if target.combo_hits > hits and k.fighter(0).attack == name and k.fighter(0).hit != 0:
			return {"state": k.state.duplicate(true), "damage": target.combo_damage,
					"hits": target.combo_hits, "route": route}
		# The combo broke, or the move ended without a hit.
		if (hits > 0 and int(target.combo_hits) < hits) or (i > 2 and k.fighter(0).attack == ""
				and k.fighter(0).queued == ""):
			return {}
		k.hold(0)
	return {}
