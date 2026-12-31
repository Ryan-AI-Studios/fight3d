# Plays one of Itsuki's moves with real inputs against a dummy. Not a suite.
extends RefCounted

const Kit := preload("res://tests/sim_kit.gd")
const InputWord := preload("res://sim/input_word.gd")
const Actions := preload("res://sim/actions.gd")

const H: int = InputWord.HORIZONTAL
const V: int = InputWord.VERTICAL
const K: int = InputWord.KICK
const BUTTONS: Array[int] = [H, V, K, InputWord.ENERGY, InputWord.THROW, InputWord.ULTIMATE]
## Words that hold the direction of a move from player 1's side.
const HOLDS: Dictionary = {"": 0, "toward": Kit.R, "away": Kit.L, "up": Kit.U, "down": Kit.D,
	"run": Kit.R}
## Body radius, in units: a lane is touched from reach plus this.
const RADIUS: int = 3500

var k: Kit
## Set when a move could not be performed. Tests check that it stays empty.
var error: String = ""
## The moves of the weapon and the legs. Those of Energy have their own suites.
var moves: Dictionary


func _init(names: Array[String] = ["itsuki", "itsuki"]) -> void:
	k = Kit.new(names)
	moves = plain(k.rules.fighters[0].moves)


static func plain(all: Dictionary) -> Dictionary:
	var result: Dictionary = {}
	for name: String in all:
		if int(all[name].energy) == 0 and int(all[name].ultimate) == 0 and not _stance(all, name):
			result[name] = all[name]
	return result


# The moves a stance or a timed press gives have suites of their own.
static func _stance(all: Dictionary, name: String) -> bool:
	return all[name].direction in ["perch", "down_toward"] \
			or all.values().any(func(move: Dictionary) -> bool: return move.rhythm == name)


func press(name: String) -> int:
	var move: Dictionary = moves[name]
	return int(HOLDS.get(move.direction, 0)) | BUTTONS[move.button]


## Which way along z a fighter goes from a fresh start with a direction held.
func sideways(word: int) -> int:
	k.reset()
	apart(12000)
	var from: int = k.fighter(1).z
	k.hold(0, word, 8)
	return signi(int(k.fighter(1).z) - from)


## Player 2 is this far in front of player 1, on the line they face along.
func apart(distance: int) -> void:
	var half: int = distance >> 1
	k.place(0, -half, 0)
	k.place(1, distance - half, 0)


## Brings player 1 to the first tick of the move, leaving the given distance
## between the two on the tick before it. The dummy holds dummy throughout.
## Returns the tick number on which the move began.
func begin(name: String, distance: int, dummy: int = 0) -> int:
	k.reset()
	var move: Dictionary = moves[name]
	if move.string > 1:
		return _follow(name, distance, dummy)
	if move.direction == "air":
		k.hold(Kit.J, dummy)
		k.hold(Kit.G, dummy, 3)
		apart(distance)
		k.hold(press(name), dummy)
		return k.state.tick
	if move.direction == "run":
		k.hold(Kit.R, dummy, 20)
	# From further off the same press is another strike.
	apart(mini(distance, 9000) if move.has("close") else distance)
	k.hold(press(name), dummy)
	return k.state.tick


# Plays the parent far away, then queues this follow-up and moves in.
func _follow(name: String, distance: int, dummy: int) -> int:
	var parent: String = ""
	for other: Dictionary in moves.values():
		if (other.follow as Array).has(name):
			parent = other.name
	begin(parent, 80000, dummy)
	var last: int = int(moves[parent].start) + int(moves[parent].live) - 1
	# Released first, or the same button again would not be a new press.
	k.hold(0, dummy)
	k.hold(BUTTONS[moves[name].button], dummy)
	while int(k.fighter(0).attack_tick) < last:
		if k.fighter(0).attack != parent:
			error = "%s ended before %s could follow it" % [parent, name]
			break
		k.hold(0, dummy)
	apart(distance)
	k.hold(0, dummy)
	return k.state.tick


## The distance before the move at which the lane's end is offset units past
## the dummy's near side: negative hits, positive misses.
func edge(name: String, offset: int) -> int:
	var move: Dictionary = moves[name]
	return int(move.travel) + int(move.reach) + RADIUS + offset


## Plays on until the first contact. Returns {"kind", "tick"} of the first hit
## or block event at player 2, or {} if the move ended without one.
func contact(began: int, dummy: int = 0, limit: int = 60) -> Dictionary:
	for i: int in limit:
		for event: Dictionary in k.events:
			if event.tick >= began and event.who == 0 and event.kind in ["hit", "block"]:
				return {"kind": event.kind, "tick": event.tick}
		k.hold(0, dummy)
	return {}


## Ticks each fighter can next act, after a contact. Player 1 gets no input.
func free_ticks(dummy: int, limit: int = 200) -> Array[int]:
	var free: Array[int] = [-1, -1]
	for i: int in limit:
		k.hold(0, dummy)
		for p: int in 2:
			var f: Dictionary = k.fighter(p)
			if free[p] < 0 and Actions.is_free(f.action):
				free[p] = k.state.tick
		if free[0] >= 0 and free[1] >= 0:
			break
	return free


## Presses the button of each move as early as it can be used, without waiting
## to see whether the last one hit. Returns player 2's hits, in order.
func route(names: Array, distance: int) -> Array:
	begin(names[0], distance)
	for name: String in names.slice(1):
		if not tap(name):
			error = "%s never started" % name
			return []
		# A queued move has not begun, even when it has the running one's name.
		var waited: int = 0
		while k.fighter(0).queued == name:
			if waited > 200:
				error = "%s stayed queued" % name
				return []
			k.hold(0)
			waited += 1
		var f: Dictionary = k.fighter(0)
		if (f.attack != name or int(f.attack_tick) != 1):
			error = "%s was dropped" % name
			return []
	k.hold(0, 0, 150)
	return k.events.filter(func(e: Dictionary) -> bool: return e.kind == "hit" and e.who == 0)


## Taps a move's input on every other tick until it starts or is queued, so it
## comes out through the buffer on the first tick it can.
func tap(name: String, limit: int = 200) -> bool:
	for i: int in limit:
		k.hold(press(name) if i % 2 == 0 else 0)
		var f: Dictionary = k.fighter(0)
		# The same move again counts only from its new first tick.
		if f.queued == name or (f.attack == name and int(f.attack_tick) == 1):
			return true
		# A close strike asked for from too far gives the plain blow: tapped on,
		# the button would go into that blow's string.
		if moves[name].has("close") and f.attack != "" and int(f.attack_tick) == 1 and f.attack != name \
				and moves[f.attack].button == moves[name].button and moves[f.attack].direction == "":
			return false
	return false


# Whether a swing of another name is no stray: a plain blow and its close strike
# are one press. A close strike asked for from too far gives the plain move of
# its button, and a plain move asked for from close gives the close strike.
func same_press(swung: String, asked: Dictionary) -> bool:
	var got: Dictionary = k.rules.fighters[0].moves[swung]
	var plain: Dictionary = got if asked.has("close") else asked
	var near: Dictionary = asked if asked.has("close") else got
	return near.has("close") and not plain.has("close") and plain.direction == "" \
			and plain.string == 1 and got.button == asked.button
