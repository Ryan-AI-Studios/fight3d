# Tries combo routes and reports the best damage found and how often the limit
# was reached. A beam search: at each length it keeps the most damaging states,
# so it can miss a route. It tries every standing move and follow-up after each
# hit, first pressed through the buffer so it starts on the first tick it can,
# and if that does not combo, later. It does not try running or air attacks.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Strike := preload("res://tests/strike_kit.gd")
const Kit := preload("res://tests/sim_kit.gd")

const BEAM: int = 24
const DEPTH: int = 5
## Ticks after the earliest start. 0 is the tightest link there is.
const DELAYS: Array[int] = [0, 3, 7]
## Distances a combo is opened from.
const RANGES: Array[int] = [9000, 14000, 19000]

var s := Strike.new()
var k: Kit = s.k
## Every combo found, counted as the search goes, and the best of them.
var _tried: int = 0
var _capped: int = 0
var _best: Dictionary = {"damage": 0, "hits": 0, "route": []}
var _deepest: int = 0
## Swings in a tried link that were not the move being tried.
var _strays: Array = []
var _limit: int = 0
## Whether the Energy Attacks are searched too, on a full bar.
var _spending: bool = false
## How many states are carried on from each length.
var _beam: int = BEAM
## The least the best route must do: the page's easy combo.
var _least: int = 198
## Damage by route, for listing the strongest.
var _routes: Dictionary = {}


func run(t: Check) -> void:
	_search(t, k.rules.combat.combo_damage_limit)
	var best: int = _best.damage
	_spending = true
	s.moves = k.rules.fighters[0].moves
	_search(t, k.rules.combat.combo_damage_limit_energy)
	t.ok(_best.damage > best, "Energy adds to the best combo: %d over %d" % [_best.damage, best])


func _search(t: Check, limit: int) -> void:
	_limit = limit
	_strays = []
	_tried = 0
	_capped = 0
	_deepest = 0
	_best = {"damage": 0, "hits": 0, "route": []}
	_routes = {}
	var frontier: Array = _openings()
	for depth: int in DEPTH - 1:
		var next: Array = []
		for node: Dictionary in frontier:
			next.append_array(_children(node))
		frontier = _keep(next)
	print("Combo search: best %d damage in %d hits, %s. Longest %d hits. Limit reached by %d of %d." % [
			_best.damage, _best.hits, " > ".join(PackedStringArray(_best.route)), _deepest, _capped,
			_tried])
	t.equal(_strays.slice(0, 3), [], "each link performs the move it names and no other")
	t.ok(_best.damage >= _least, "the search finds at least the easy combo, got %d" % _best.damage)
	t.ok(_best.damage <= limit, "no route is above %d" % limit)
	t.ok(_deepest <= int(k.rules.combat.combo_hit_limit), "and every combo ends, at %d hits" % _deepest)


func _tally(node: Dictionary) -> void:
	_tried += 1
	_capped += int(int(node.damage) >= _limit)
	_deepest = maxi(_deepest, node.hits)
	var route: String = " > ".join(PackedStringArray(node.route))
	_routes[route] = maxi(int(_routes.get(route, 0)), int(node.damage))
	if int(node.damage) > int(_best.damage):
		_best = node


# What can be tried, by name. A suite may add ways of using a move under names
# of their own, and then says for each what it is and how it is pressed.
func _names() -> Array:
	return s.moves.keys()


func _move(name: String) -> Dictionary:
	return s.moves[name]


## The move a name performs.
func _real(name: String) -> String:
	return name


## Ticks before the move can begin, beyond being free.
func _lead(_name: String) -> int:
	return 0


func _open(name: String) -> void:
	k.hold(s.press(name))


func _tap(name: String) -> bool:
	return s.tap(name, 80)


# The most damaging node for each last move and way the target is left, and of
# those the most damaging, so that one strong opener cannot crowd out the rest.
func _keep(nodes: Array) -> Array:
	nodes.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.damage > b.damage)
	var seen: Dictionary = {}
	var kept: Array = []
	for node: Dictionary in nodes:
		var key: String = _key(node)
		if not seen.has(key) and kept.size() < _beam:
			seen[key] = true
			kept.append(node)
	return kept


# What two nodes must share for only the stronger of them to be carried on.
func _key(node: Dictionary) -> String:
	return "%s %s" % [node.route[-1], node.state.fighters[1].action]


func _better(best: Dictionary, node: Dictionary, limit: int) -> Dictionary:
	_tried += 1
	_capped += int(int(node.damage) >= limit)
	return node if int(node.damage) > int(best.damage) else best


# Every standing move that hits from neutral, plain and as a Counter Hit.
func _openings() -> Array:
	var found: Array = []
	for name: String in _names():
		if not _standing(name):
			continue
		for distance: int in RANGES:
			for counter: bool in [false, true]:
				# In the middle of the floor, and with the dummy's back to the wall.
				for walled: bool in [false, true]:
					k.reset()
					if _spending:
						k.fighter(0).energy = 300
					_prepare()
					s.apart(distance + int(_move(name).travel))
					if walled:
						_to_the_wall()
					if counter:
						# The dummy is in the start of a slow move.
						k.hold(0, Kit.D | Strike.V)
					_open(name)
					var node: Dictionary = _until_hit(name, 0, [name])
					if not node.is_empty():
						_tally(node)
						found.append(node)
	return _keep(found)


## Anything set up before an opening, on the fresh match.
func _prepare() -> void:
	pass


func _to_the_wall() -> void:
	var limit: int = int(k.rules.arena.radius) - int(k.rules.movement.body_radius)
	var shift: int = limit - absi(int(k.fighter(1).x))
	var way: int = 1 if int(k.fighter(1).x) >= int(k.fighter(0).x) else -1
	k.place(0, int(k.fighter(0).x) + way * shift, int(k.fighter(0).z))
	k.place(1, int(k.fighter(1).x) + way * shift, int(k.fighter(1).z))


func _standing(name: String) -> bool:
	var move: Dictionary = _move(name)
	return move.string == 1 and move.direction != "air" and move.direction != "run"


# Ticks something else already under way may yet hold the target for.
func _more_stun(_state: Dictionary) -> int:
	return 0


# From the state just after a hit, tries each move and keeps those that combo.
func _children(node: Dictionary) -> Array:
	var found: Array = []
	var last: Dictionary = _move(node.route[-1])
	var target: Dictionary = node.state.fighters[1]
	if target.action in ["fall", "lie"]:
		return found
	# Ticks left after the captured hit, which need not be the first live one.
	var hit_tick: int = node.state.fighters[0].attack_tick
	# A projectile may land after its thrower has recovered.
	var recovered: bool = node.state.fighters[0].attack == ""
	var busy: int = 0 if recovered else maxi(int(last.total) - hit_tick, 0)
	var live: int = 0 if recovered else int(last.start) + int(last.live) - 1 - hit_tick
	for name: String in _names():
		var move: Dictionary = _move(name)
		var follows: bool = (last.follow as Array).has(_real(name)) or last.rhythm == name
		if not follows and not _standing(name):
			continue
		# A staggered target is free before a slow move could reach it.
		var wait: int = (live if follows else busy) + _lead(name)
		if target.action == "stagger" \
				and wait + int(move.start) > int(target.stun) - int(target.action_tick) \
				+ _more_stun(node.state):
			continue
		for delay: int in DELAYS:
			k.state = (node.state as Dictionary).duplicate(true)
			k.events = []
			var child: Dictionary = {}
			if _press_after(name, delay):
				child = _until_hit(name, node.hits, node.route + [name])
			# A link that fails must not have swung anything else either.
			for event: Dictionary in k.events:
				if event.kind == "swing" and event.who == 0 and event.move != _real(name) \
						and not event.get("echo", false) and not _same_press(event.move, name):
					_strays.append("%s after %s, trying %s" % [event.move, node.route[-1], name])
			if not child.is_empty():
				_tally(child)
				found.append(child)
				break
	return found


# A plain blow and the close strike on its button are one press, and the distance
# says which comes out. Each is tried under its own name.
func _same_press(swung: String, asked: String) -> bool:
	var one: Dictionary = k.rules.fighters[0].moves[swung]
	return one.button == _move(asked).button and one.string == 1 and _move(asked).string == 1 \
			and [one.direction, _move(asked).direction] in [["", "close"], ["close", ""]]


# With no delay the button is tapped from the moment of the hit, so the buffer
# or the string takes it at the first chance. A delay waits until player 1 is
# free, or for a follow-up simply lets ticks pass, before pressing.
func _press_after(name: String, delay: int) -> bool:
	var f: Dictionary = k.fighter(0)
	if f.attack == "":
		k.hold(0, 0, delay)
		return _tap(name)
	var last: Dictionary = s.moves[f.attack]
	# Drawn out, its window closes later.
	if int(f.long) != 0:
		last = last.long
	if last.rhythm != name and not (last.follow as Array).has(_real(name)):
		# A follow-up on the same button would take the press, so hold back until
		# its window has closed. The buffer still starts this move in time.
		if _takes(last, name):
			var closes: int = int(last.start) + int(last.live) - 1 + int(k.rules.combat.follow_window)
			while f.attack != "" and (int(f.attack_tick) < closes or k.state.freeze > 0):
				k.hold(0)
		if delay > 0:
			while f.attack != "" or k.state.freeze > 0:
				k.hold(0)
	k.hold(0, 0, delay)
	return _tap(name)


func _takes(last: Dictionary, name: String) -> bool:
	# A timed second blow takes its button too, for as long as it may be asked for.
	if last.rhythm != "" and s.moves[last.rhythm].button == _move(name).button:
		return true
	return (last.follow as Array).any(
			func(next: String) -> bool: return s.moves[next].button == _move(name).button)


# Plays on until this move's hit, while the combo still holds. {} if it does not.
func _until_hit(name: String, hits: int, route: Array) -> Dictionary:
	var move: Dictionary = _move(name)
	var thrown: bool = move.kind == "projectile"
	# A projectile lands after its attack, and an Ultimate after its scene.
	for i: int in 420 if thrown or move.ultimate != 0 else 90:
		var target: Dictionary = k.fighter(1)
		if target.combo_hits > hits and _landed(_real(name), thrown):
			return {"state": k.state.duplicate(true), "damage": target.combo_damage,
					"hits": target.combo_hits, "route": route}
		# The combo broke, or the move ended without a hit.
		var flying: bool = thrown and _at("projectile", _real(name)) >= 0 and not k.state.projectiles.is_empty()
		if (hits > 0 and int(target.combo_hits) < hits) or (i > 2 and k.fighter(0).attack == ""
				and k.fighter(0).queued == "" and not flying):
			return {}
		k.hold(0)
	return {}


# Whether it was this move that hit, and for a projectile the one just thrown:
# one still flying from earlier is not credited to a press that did nothing.
func _landed(name: String, thrown: bool) -> bool:
	var at: int = _at("hit", name)
	return at >= 0 and (not thrown or _at("projectile", name) >= 0 and at > _at("projectile", name))


# Where in the events player 1 last did this, or -1.
func _at(kind: String, name: String) -> int:
	for i: int in range(k.events.size() - 1, -1, -1):
		var event: Dictionary = k.events[i]
		if event.kind == kind and event.who == 0 and event.move == name \
				and not event.get("echo", false):
			return i
	return -1
