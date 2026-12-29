# The combo search over Shihou's moves, with and without Energy, against himself
# and against Itsuki, and the page's two combos performed. Each opponent, without
# and with Energy, is a shihou_search_*_suite.gd of its own. Everything a player
# can do is tried: a press held for Long Staff, Down then Toward, the timed
# second poke, and a climb into Perch with a blow from the top.
extends "res://tests/search_suite.gd"

const InputWord := preload("res://sim/input_word.gd")
const Perch := preload("res://sim/perch.gd")
const Match := preload("res://sim/match.gd")

const Easy: Array = ["Skyhook", "Lazy Swing", "Other Way"]
const Advanced: Array = ["Root and Branch", "Dive Kick"]
## Before the name of a move drawn out by holding its button.
const HELD: String = "long "
## Ticks on top of Perch before the blow, for each tick of a later press.
const PATIENT: int = 3
## How far from the dummy Stone Echo is cast before a combo is opened.
const CAST_FROM: Array[int] = [9000, 19000]
## The most a copy's blow still on its way is taken to add to a stagger.
const COPY_STUN: int = 60

var _wait: int = 0
## How far off the copy was cast in this search, or 0 for none.
var _cast_from: int = 0
## The best combo found with a copy's blow in it.
var _copied: int = 0


func run(t: Check) -> void:
	# More ways to begin than the other fighter has, so more are carried on.
	_beam = BEAM * 4
	for other: String in [_other]:
		var names: Array[String] = ["shihou", other]
		s = Strike.new(names)
		k = s.k
		var hits: Array = s.route(Easy, 15000)
		t.equal([hits.size(), s.error], [3, ""], "the easy combo lands on " + other)
		var all: Dictionary = k.rules.fighters[0].moves
		s.moves = {}
		for name: String in all:
			if int(all[name].energy) == 0 and int(all[name].ultimate) == 0:
				s.moves[name] = all[name]
		_least = 1
		_spending = false
		_routes.clear()
		if not _energy:
			_search(t, k.rules.combat.combo_damage_limit)
			t.ok(_routes.has(" > ".join(PackedStringArray(Easy))), "the search finds the easy combo too")
			t.ok(_routes.has(" > ".join(PackedStringArray(Advanced))),
					"and the advanced one, through Perch")
			var strongest: Array = _routes.keys()
			strongest.sort_custom(func(a: String, b: String) -> bool: return _routes[a] > _routes[b])
			for route: String in strongest.slice(0, 5):
				print("  Shihou on %s: %d  %s" % [other, _routes[route], route])
			t.ok(_best.damage <= PLAIN_BEST,
					"the best without Energy is at most %d, got %d" % [PLAIN_BEST, _best.damage])
			continue
		var best: int = PLAIN_BEST
		_spending = true
		s.moves = all
		_search(t, k.rules.combat.combo_damage_limit_energy)
		t.ok(_best.damage > best, "Energy adds to the best combo: %d over %d" % [_best.damage, best])
		# A copy's search takes as long again, so one small one is run here, and
		# all of them when asked for by name.
		if other == "itsuki":
			var full: bool = OS.has_environment("FULL_SEARCH")
			_beam = BEAM if full else BEAM / 3
			_with_a_copy(t, other, all, [false, true] if full else [false],
					CAST_FROM if full else CAST_FROM.slice(0, 1))
			_beam = BEAM * 4


# A copy left standing before the combo, its blow among the others. It was paid
# for outside the combo, so the limit is the lower one unless Energy is spent
# inside it.
func _with_a_copy(t: Check, other: String, all: Dictionary, bars: Array,
		casts: Array) -> void:
	for spending: bool in bars:
		_spending = spending
		s.moves = all.duplicate()
		if not spending:
			for name: String in all:
				if int(all[name].energy) != 0 or int(all[name].ultimate) != 0:
					s.moves.erase(name)
		var limit: int = k.rules.combat.combo_damage_limit_energy if spending \
				else k.rules.combat.combo_damage_limit
		for distance: int in casts:
			_cast_from = distance
			_copied = 0
			_search(t, limit)
			t.ok(_copied > 0, "the copy's blow is in some combo, cast at %d" % distance)
			print("  with a copy cast %d off, on %s: best with its blow %d" % [distance, other, _copied])
	_cast_from = 0


func _prepare() -> void:
	if _cast_from == 0:
		return
	k.fighter(0).energy = 300
	s.apart(_cast_from)
	k.hold(Kit.L | InputWord.ENERGY)
	k.hold(0, 0, 40)


func _more_stun(state: Dictionary) -> int:
	return COPY_STUN if state.fighters[0].echo_move != "" else 0


# The copy's blow may still be on its way as a move's own hit is counted.
func _tally(node: Dictionary) -> void:
	if _cast_from != 0:
		_play_out(node)
	super(node)


func _play_out(node: Dictionary) -> void:
	var state: Dictionary = (node.state as Dictionary).duplicate(true)
	var copied: bool = k.events.any(_echo_hit)
	var hits: int = int(state.fighters[1].combo_hits)
	for tick: int in 150:
		if state.fighters[0].echo_move == "":
			break
		var events: Array = Match.advance(state, k.rules, [0, 0])
		# Gone, or a new combo begun on the very tick the old one ended.
		var now: int = int(state.fighters[1].combo_hits)
		if now == 0 or now < hits or now == hits and events.any(_hit):
			break
		hits = now
		node.damage = maxi(int(node.damage), int(state.fighters[1].combo_damage))
		copied = copied or events.any(_echo_hit)
	if copied:
		_copied = maxi(_copied, int(node.damage))


static func _hit(event: Dictionary) -> bool:
	return event.kind == "hit" and event.who == 0


static func _echo_hit(event: Dictionary) -> bool:
	return event.kind == "hit" and event.who == 0 and event.get("echo", false)


func _names() -> Array:
	var names: Array = s.moves.keys()
	for name: String in s.moves:
		if s.moves[name].has("long"):
			names.append(HELD + name)
	return names


func _real(name: String) -> String:
	return name.trim_prefix(HELD)


func _move(name: String) -> Dictionary:
	var move: Dictionary = s.moves[_real(name)]
	return move.long if name.begins_with(HELD) else move


func _lead(name: String) -> int:
	if _move(name).direction != "perch" or k.rules.fighters[0].perch.is_empty():
		return 0
	return int(k.rules.fighters[0].perch.enter_ticks)


func _standing(name: String) -> bool:
	return super(name) and _move(name).direction != "perch" \
			or _move(name).direction == "perch"


func _open(name: String) -> void:
	_wait = 0
	_tap(name)


# A way in is not crowded out by a stronger one with the same end.
func _key(node: Dictionary) -> String:
	return "%s %s" % [node.route[0], super(node)]


# A later press of a blow from Perch is one made later on top of it: the climb
# itself, which may cut the last move short, is always asked for at once.
func _press_after(name: String, delay: int) -> bool:
	_wait = delay * PATIENT
	if _move(name).direction == "perch":
		# In a kick string the Kick that climbs is the next kick: that comes first.
		var string: String = k.fighter(0).attack
		if string != "" and (s.moves[string].follow as Array).any(func(next: String) -> bool:
				return s.moves[next].button == InputWord.BUTTONS.find(InputWord.KICK)):
			while k.fighter(0).attack != "":
				k.hold(0)
		return _tap(name)
	# A held follow-up is asked for at once: later, its window is past and the
	# press is the first blow of the string again.
	var last: String = k.fighter(0).attack
	# Another first blow on the button of the string's next waits for the string
	# to be over, or the press would be that next blow.
	if last != "" and not (s.moves[last].follow as Array).has(_real(name)) \
			and (s.moves[last].follow as Array).any(func(next: String) -> bool:
				return s.moves[next].button == _move(name).button):
		while k.fighter(0).attack != "":
			k.hold(0)
		last = ""
	if name.begins_with(HELD) and _move(name).string > 1 \
			and (last == "" or delay > 0 and (s.moves[last].follow as Array).has(_real(name))):
		return false
	return super(name, delay)


func _tap(name: String) -> bool:
	var move: Dictionary = _move(name)
	if move.direction == "perch":
		return _from_above(move)
	# Up on the staff the buttons are other moves: he hops down first.
	for i: int in 90:
		if int(k.fighter(0).perch) == 0:
			break
		k.hold(InputWord.GUARD if k.fighter(0).attack == "" else 0)
	if s.moves.values().any(func(other: Dictionary) -> bool: return other.rhythm == name):
		while int(k.state.freeze) > 0:
			k.hold(0)
		k.hold(Strike.V)
		return k.fighter(0).attack == name
	if move.direction != "down_toward" and not name.begins_with(HELD):
		return s.tap(name, 80)
	var button: int = Strike.BUTTONS[move.button]
	var word: int = button | (Kit.R if move.direction == "down_toward"
			else int(Strike.HOLDS.get(move.direction, 0)))
	for i: int in 80:
		if move.direction == "down_toward":
			k.hold(Kit.D if i % 3 == 1 else (word if i % 3 == 2 else 0))
		else:
			k.hold(word if i % 2 == 0 else 0)
		var f: Dictionary = k.fighter(0)
		var real: String = _real(name)
		if f.queued == real or (f.attack == real and int(f.attack_tick) == 1):
			return not name.begins_with(HELD) or _draw_out(real, button, word)
	return false


# Holds on until the move has grown, or says that it never did.
func _draw_out(real: String, button: int, word: int) -> bool:
	# The press that started it is taken to be still down, so that holding on
	# is no new press, which would ask for the next of the string.
	k.fighter(0).word = int(k.fighter(0).word) | button
	for i: int in 60:
		k.hold(word)
		if k.fighter(0).attack == real and int(k.fighter(0).long) != 0:
			return true
	return false


# Climbs, or cuts the last move short into the climb, and strikes from the top.
func _from_above(move: Dictionary) -> bool:
	var away_kick: int = Kit.L | Strike.K
	for i: int in 80:
		if int(k.fighter(0).perch) > 0:
			break
		k.hold(away_kick if i % 2 == 0 else 0)
	var button: int = Strike.BUTTONS[move.button]
	for i: int in 60:
		if Perch.is_settled(k.fighter(0), k.rules):
			break
		k.hold(0)
	k.hold(0, 0, _wait)
	for i: int in 40:
		k.hold(button if Perch.is_settled(k.fighter(0), k.rules) and i % 2 == 0 else 0)
		if k.fighter(0).attack == move.name:
			return true
	return false


## The best the search without Energy may reach. The search with Energy, in a
## suite of its own, must beat it.
const PLAIN_BEST: int = 229
## Set by each suite: the dummy, and whether the bar is full.
var _other: String = ""
var _energy: bool = false
