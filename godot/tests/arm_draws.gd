# The draws of a strike as the game makes them, for the arm rows. Not a suite.
extends RefCounted

const Attacks := preload("res://sim/attacks.gd")
const InputWord := preload("res://sim/input_word.gd")


static func _begin(strike: RefCounted, name: String, far: int) -> void:
	if strike.moves.has(name):
		strike.begin(name, far)
		return
	strike.k.reset()
	strike.apart(far)
	strike.k.state.fighters[0].energy = 300
	Attacks.begin(strike.k.fighter(0), strike.k.fighter(1), name, true)


# Every draw of the move as the game makes it, the hold's too: the states on
# either side, the attack tick, and whether it is the first to show that tick.
# A timed second blow comes out of its first, whose draws lead in, none first.
# far is how far off the other stands; too far to touch, the strike misses.
# The second blow is pressed as the first lands, or, with press_from, every other
# draw from that attack tick of the first, whether or not it lands.
static func of(strike: RefCounted, name: String, far: int = 16000,
		press_from: int = -1) -> Array:
	var found: Array = []
	var last: int = 0
	var moves: Dictionary = strike.k.rules.fighters[0].moves
	var from: String = name
	for other: String in moves:
		if String(moves[other].get("rhythm", "")) == name:
			from = other
	_begin(strike, from, far)
	var down: bool = false
	for i: int in int(moves[from].total) + int(moves[name].total) + 120:
		var older: Dictionary = strike.k.state.duplicate(true)
		var again: bool = from != name and strike.k.fighter(0).attack == from \
				and int(strike.k.fighter(0).hit) != 0 and int(strike.k.state.freeze) == 0
		if press_from >= 0:
			down = not down and from != name and strike.k.fighter(0).attack == from \
					and int(strike.k.fighter(0).attack_tick) >= press_from
			again = down
		strike.k.hold(InputWord.VERTICAL if again else 0, 0)
		var fighter: Dictionary = strike.k.fighter(0)
		if fighter.attack == from and from != name:
			found.append([older, strike.k.state.duplicate(true), int(fighter.attack_tick), false, from])
			continue
		if fighter.attack != name:
			break
		var fresh: bool = int(fighter.attack_tick) > last and int(strike.k.state.freeze) == 0
		if fresh:
			last = int(fighter.attack_tick)
		found.append([older, strike.k.state.duplicate(true), int(fighter.attack_tick), fresh, name])
	return found
