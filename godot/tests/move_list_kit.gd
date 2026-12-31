# Performs a row of the move list with a player's own controls: the events of the
# bound keys or buttons go to the input hub, and its word to the simulation. Not
# a suite.
extends RefCounted

const Kit := preload("res://tests/sim_kit.gd")
const Hub := preload("res://input/hub.gd")
const Sampler := preload("res://input/sampler.gd")
const Events := preload("res://tests/input_events.gd")
const InputWord := preload("res://sim/input_word.gd")
const Rounds := preload("res://sim/rounds.gd")
const Attacks := preload("res://sim/attacks.gd")
const Throws := preload("res://sim/throws.gd")
const Reactions := preload("res://sim/reactions.gd")

## The two are this far apart for a fight at arm's length, in units.
const NEAR: int = 20000
## And this far for a close strike.
const CLOSE: int = 9000

var k: Kit
var hub: Hub
var device: int
var layout: Dictionary
## The physical inputs down now.
var _down: Array = []
## What was last read from them.
var word: int = 0
## What the other holds.
var other: int = 0
## Every move player 1 has been seen in, and every action.
var moves: Dictionary = {}
var actions: Dictionary = {}
var away_throw: bool = false
## How far to the side the last roll went.
var rolled: int = 0
## For a row of either direction, the side each one led to, or 0 where it failed.
var ways: Array[int] = []


func _init(fighter: String, preset: String, device_of_player: int, folder: String) -> void:
	var names: Array[String] = [fighter, "itsuki"]
	k = Kit.new(names)
	k.state.phase = Rounds.FIGHT
	device = device_of_player
	hub = Hub.new(folder)
	hub.profiles[0].use_preset(preset)
	hub.router.devices[0] = device
	layout = hub.profiles[0].layouts["kb_solo" if device == Sampler.KEYBOARD else "pad"]


## Holds these actions, and nothing else, for some ticks. "toward" and "away" are
## the screen direction player 1 reads them from.
func hold(held: Array, ticks: int = 1) -> void:
	var wanted: Array = []
	for action: String in held:
		var toward_right: bool = int(k.fighter(1).x) > int(k.fighter(0).x)
		var bound: String = action
		if action == "toward" or action == "away":
			bound = "right" if toward_right == (action == "toward") else "left"
		for id: String in layout[bound][0]:
			if not wanted.has(id):
				wanted.append(id)
	for id: String in _down.duplicate():
		if not wanted.has(id):
			_send(id, false)
			_down.erase(id)
	for id: String in wanted:
		if not _down.has(id):
			_send(id, true)
			_down.append(id)
	for i: int in ticks:
		word = hub.sample([true, false])[0]
		k.hold(word, other)
		var me: Dictionary = k.fighter(0)
		moves[me.attack] = true
		actions[me.action] = true
		away_throw = away_throw or int(me.throw_away) != 0


func _send(id: String, pressed: bool) -> void:
	for event: InputEvent in Events.input(id, pressed, device):
		hub.handle(event)


## Does what the row says.
func perform(row: Dictionary, groups: Array) -> void:
	if int(k.fighter(0).x) != -(NEAR >> 1):
		k.place(0, -(NEAR >> 1), 0)
		k.place(1, NEAR >> 1, 0)
	if row.state == "close":
		k.place(0, -(CLOSE >> 1), 0)
		k.place(1, CLOSE >> 1, 0)
	for gauge: int in 2:
		k.fighter(gauge).energy = int(k.rules.combat.energy_segment) * int(k.rules.combat.energy_segments)
	match String(row.state):
		"run":
			hold(["toward"], 20)
			_press(row, ["toward"])
		"air":
			hold(["jump"])
			while k.fighter(0).action != "air":
				hold([])
			_press(row, [])
		"perch":
			perform(_named(groups, "Perch"), groups)
			hold([], int(k.rules.fighters[0].perch.enter_ticks))
			_press(row, [])
		"lying":
			var me: Dictionary = k.fighter(0)
			me.action = "lie"
			me.action_tick = 1
			hold([])
			var from: int = me.z
			hold(row.dirs + row.presses, 2)
			hold([], 40)
			rolled = int(k.fighter(0).z) - from
		"held":
			_strike("Reed Cutter" if (row.dirs as Array).has("down") else "First Wind")
			hold(row.dirs + row.presses, 60)
		"incoming":
			var blow: Dictionary = _strike("Straight Cut")
			while int(k.fighter(1).attack_tick) < int(blow.start) - 4:
				hold([])
			hold(row.dirs + row.presses, 3)
			hold([], 40)
		"tap", "walk":
			for way: String in row.dirs:
				_side(way, row.state == "tap")
		"grabbed":
			k.place(0, -4000, 0)
			k.place(1, 4000, 0)
			other = InputWord.THROW
			hold([])
			other = 0
			while k.fighter(0).action != Throws.HELD and k.state.tick < 80:
				hold([])
			hold(row.presses, 2)
			hold([], 3)
		"offered":
			_to_the_offer()
			var dirs: Array = row.dirs
			for i: int in dirs.size() - 1:
				hold([dirs[i]], 2)
				hold([])
			hold(dirs.slice(-1) + row.presses, 3)
			hold([], 3)
		_:
			if not (row.either as Array).is_empty():
				return
			_press(row, [])


# The other begins a move from within its reach.
func _strike(name: String) -> Dictionary:
	k.place(0, -7000, 0)
	k.place(1, 7000, 0)
	Attacks.begin(k.fighter(1), k.fighter(0), name, true)
	return k.rules.fighters[1].moves[name]


# One side of a sidestep or of circling, from the start each time.
func _side(way: String, tapped: bool) -> void:
	k.reset()
	k.state.phase = Rounds.FIGHT
	hold([])
	actions.clear()
	var from: int = k.fighter(0).z
	hold([way], 3 if tapped else 60)
	hold([], 40 if tapped else 0)
	var meant: bool = actions.has("dash") and not actions.has("run") if tapped \
			else actions.has("run") and not actions.has("dash")
	ways.append(signi(int(k.fighter(0).z) - from) if meant else 0)


# Both have taken two rounds and the other one blow from losing: it is struck.
func _to_the_offer() -> void:
	k.state.wins = [2, 2]
	k.fighter(1).health = 1
	k.place(0, -7000, 0)
	k.place(1, 7000, 0)
	var plain: String = k.rules.fighters[0].by_input.H
	Attacks.begin(k.fighter(0), k.fighter(1), plain, true)
	while k.state.phase == Rounds.FIGHT and k.state.tick < 120:
		hold([])
	while (int(k.state.freeze) > 0 or k.fighter(0).attack != "") and k.state.tick < 300:
		hold([])


## A held button, for Long Staff.
func perform_held(action: String) -> void:
	hold([action], int(k.rules.fighters[0].long_staff.at_tick) + 2)


# Directions first, then the buttons one after another. held is kept down with
# them.
func _press(row: Dictionary, held: Array) -> void:
	var dirs: Array = row.dirs
	for i: int in dirs.size() - 1:
		hold([dirs[i]], 2)
		hold([])
	var with: Array = held.duplicate()
	if not dirs.is_empty():
		with = [dirs[-1]]
		hold(with)
	var presses: Array = row.presses
	if presses.is_empty():
		return
	hold(with + [presses[0]])
	hold(held)
	for i: int in range(1, presses.size()):
		if row.timed:
			while int(k.fighter(0).hit) == 0 and k.state.tick < 200:
				hold([])
			hold([], maxi(int(k.state.freeze) - 2, 0))
		hold([presses[i]])
		if i < presses.size() - 1:
			var started: String = k.fighter(0).attack
			while k.fighter(0).attack == started and k.state.tick < 200:
				hold([])
		else:
			hold([])
	hold([], 30)


static func _named(groups: Array, name: String) -> Dictionary:
	for group: Dictionary in groups:
		for row: Dictionary in group.rows:
			if row.name == name:
				return row
	return {}


func _blocked() -> bool:
	return k.events.any(func(e: Dictionary) -> bool: return e.kind == "block")


## Whether what was done made what the row names happen.
func came_out(row: Dictionary) -> bool:
	if moves.has(row.name):
		return true
	match String(row.name):
		"Guard":
			return _blocked() and actions.has("guard") and not actions.has("duck")
		"Low guard":
			return _blocked() and actions.has("duck")
		"Deflect":
			return k.events.any(func(e: Dictionary) -> bool: return e.kind == "deflected" and e.who == 0)
		"Sidestep", "Walk around":
			return ways.size() == 2 and ways[0] * ways[1] == -1
		"Perch":
			return actions.has("perch")
		"False Step":
			return actions.has("false_step")
		"Stone Echo":
			return actions.has("stone_echo")
		"Throw":
			return actions.has(Throws.REACH) and not away_throw
		"Throw behind you":
			return actions.has(Throws.REACH) and away_throw
		"Break a throw":
			return k.events.any(func(e: Dictionary) -> bool: return e.kind == "escape" and e.who == 0)
		"Final Stroke":
			return k.events.any(func(e: Dictionary) -> bool: return e.kind == "final_stroke")
		"Get up":
			return actions.has(Reactions.RISE) and not actions.has(Reactions.SPRING) \
					and not actions.has(Reactions.ROLL)
		"Kick-up", "Rising handspring":
			return actions.has(Reactions.SPRING)
		"Roll, one way", "Roll, the other way":
			return actions.has("roll")
	return false
