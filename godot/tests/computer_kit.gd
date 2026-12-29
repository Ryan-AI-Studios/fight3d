# Plays rounds between computers, or scripts, without a window and counts what
# happened. Not a suite.
extends RefCounted

const Match := preload("res://sim/match.gd")
const Loader := preload("res://data/loader.gd")
const Actions := preload("res://sim/actions.gd")
const Computer := preload("res://modes/computer/computer.gd")

var rules: Dictionary
## Per side: moves begun by name, hits landed, hits blocked by that side.
var used: Array[Dictionary] = [{}, {}]
var landed: Array[int] = [0, 0]
var blocked: Array[int] = [0, 0]
## Per side: throws reached, grabs, throws broken, Deflects tried and worked.
var reached: Array[int] = [0, 0]
var grabbed: Array[int] = [0, 0]
var escaped: Array[int] = [0, 0]
var deflects: Array[int] = [0, 0]
var deflected: Array[int] = [0, 0]
var wins: Array[int] = [0, 0]
## Per side: health taken from the other, by the move that took it.
var damage: Array[Dictionary] = [{}, {}]
var draws: int = 0
## Per side: copies cast, blows of its copy that landed, those that landed while it
## was staggered by a Deflect, and rounds such a blow ended.
var copies: Array[int] = [0, 0]
var copy_hits: Array[int] = [0, 0]
var covered: Array[int] = [0, 0]
var decided: Array[int] = [0, 0]
var rounds: int = 0
## Per side: downward swings at it that ended without contact while it dashed.
var dodged: Array[int] = [0, 0]
var ticks: int = 0
## The longest time without a hit, and each side's longest time standing still.
var quiet: int = 0
var idle: Array[int] = [0, 0]
# A Callable does not keep its object alive.
var _players: Array[Computer] = []


func _init(names: Array[String] = ["itsuki", "itsuki"]) -> void:
	rules = Loader.load_rules(names).rules


func computer(level: String, seed_value: int, who: int) -> Callable:
	var made := Computer.new(rules, level, seed_value, who)
	# For measuring a level as it was before it could cast.
	if OS.has_environment("NO_ECHO"):
		made.mind.level = made.mind.level.duplicate()
		made.mind.level.echo_percent = 0
	_players.append(made)
	return made.word


## Plays one round. Each player is given the state and returns a word. Returns
## the final state, and keeps the words in log when it is given.
func play(first: Callable, second: Callable, log: Array = []) -> Dictionary:
	var state: Dictionary = Match.new_state(rules)
	var players: Array[Callable] = [first, second]
	var last_hit: int = 0
	var still: Array[int] = [0, 0]
	var before: Array[String] = ["", ""]
	var dashed: Array[bool] = [false, false]
	var touched: Array[bool] = [false, false]
	while int(state.clock) > 0 and state.fighters[0].health > 0 and state.fighters[1].health > 0:
		var words: Array = [players[0].call(state), players[1].call(state)]
		log.append(words)
		var was: Array = [[state.fighters[0].x, state.fighters[0].z],
				[state.fighters[1].x, state.fighters[1].z]]
		var health: Array = [state.fighters[0].health, state.fighters[1].health]
		var events: Array = Match.advance(state, rules, words)
		_tally_damage(state, health, events)
		_tally_copies(state, events)
		ticks += 1
		for event: Dictionary in events:
			if event.kind == "hit":
				landed[event.who] += 1
				quiet = maxi(quiet, int(state.tick) - last_hit)
				last_hit = state.tick
			elif event.kind == "throw":
				reached[event.who] += 1
			elif event.kind == "grab":
				grabbed[event.who] += 1
			elif event.kind == "escape" and event.strength == 0:
				escaped[event.who] += 1
			elif event.kind == "deflect":
				deflects[event.who] += 1
			elif event.kind == "deflected":
				deflected[event.who] += 1
			elif event.kind == "block":
				blocked[1 - int(event.who)] += 1
		for i: int in 2:
			var fighter: Dictionary = state.fighters[i]
			var name: String = fighter.attack
			var other: int = 1 - i
			if name != before[i]:
				if before[i] != "" and not touched[i] and dashed[other] \
						and rules.fighters[i].moves[before[i]].kind == "vertical":
					dodged[other] += 1
				dashed[other] = false
				touched[i] = false
			if name != "":
				touched[i] = touched[i] or int(fighter.hit) != 0
				dashed[other] = dashed[other] or state.fighters[other].action in ["dash", "step"]
			if name != "" and name != before[i]:
				used[i][name] = int(used[i].get(name, 0)) + 1
			before[i] = name
			var moved: bool = was[i] != [fighter.x, fighter.z] or name != "" \
					or not Actions.is_free(fighter.action)
			still[i] = 0 if moved else still[i] + 1
			idle[i] = maxi(idle[i], still[i])
	quiet = maxi(quiet, int(state.tick) - last_hit)
	rounds += 1
	var lead: int = int(state.fighters[0].health) - int(state.fighters[1].health)
	if lead == 0:
		draws += 1
	else:
		wins[0 if lead > 0 else 1] += 1
	return state


func _tally_damage(state: Dictionary, health: Array, events: Array) -> void:
	for i: int in 2:
		var lost: int = int(health[i]) - int(state.fighters[i].health)
		if lost <= 0:
			continue
		for event: Dictionary in events:
			# A hit names who landed it, a block who blocked it.
			var by_other: bool = event.who == 1 - i if event.kind == "hit" \
					else event.who == i and event.kind == "block"
			if by_other and event.move != "":
				var by: Dictionary = damage[1 - i]
				by[event.move] = int(by.get(event.move, 0)) + lost
				break


func _tally_copies(state: Dictionary, events: Array) -> void:
	for event: Dictionary in events:
		if event.kind == "echo":
			copies[event.who] += 1
		elif event.kind == "hit" and event.get("echo", false):
			var owner: int = event.who
			copy_hits[owner] += 1
			var fighter: Dictionary = state.fighters[owner]
			if fighter.action == "stagger" and int(fighter.parried) != 0:
				covered[owner] += 1
				decided[owner] += int(state.fighters[1 - owner].health == 0)


## Rounds between two levels, each round seeded differently.
func series(first: String, second: String, count: int, seed_value: int = 1) -> void:
	for i: int in count:
		play(computer(first, seed_value + i * 2, 0), computer(second, seed_value + i * 2 + 1, 1))


func block_rate(side: int) -> int:
	var taken: int = blocked[side] + landed[1 - side]
	return 0 if taken == 0 else blocked[side] * 100 / taken
