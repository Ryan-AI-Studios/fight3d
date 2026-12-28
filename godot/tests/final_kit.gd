# A match one blow from its end, for the Final Stroke's suites. Not a suite.
extends RefCounted

const Match := preload("res://sim/match.gd")
const Rounds := preload("res://sim/rounds.gd")
const Attacks := preload("res://sim/attacks.gd")
const InputWord := preload("res://sim/input_word.gd")
const Loader := preload("res://data/loader.gd")

var rules: Dictionary
var state: Dictionary
var events: Array = []


func _init() -> void:
	rules = Loader.load_rules().rules.duplicate(true)


## Both have taken two rounds; the other has one point of health left.
func setup(winner: int = 0, apart: int = 14000, at: int = 0) -> void:
	state = Match.new_state(rules)
	events = []
	state.wins = [2, 2]
	state.fighters[0].x = at - (apart >> 1)
	state.fighters[1].x = at + apart - (apart >> 1)
	state.fighters[1 - winner].health = 1


## Words as each sees it: "toward" is toward the other.
func word(player: int, toward: bool, bits: int = 0) -> int:
	if not toward:
		return bits
	var other: Dictionary = state.fighters[1 - player]
	return bits | (InputWord.RIGHT if int(other.x) > int(state.fighters[player].x) else InputWord.LEFT)


func tick(winner: int = 0, mine: int = 0, theirs: int = 0) -> Array:
	var words: Array = [mine, theirs] if winner == 0 else [theirs, mine]
	var happened: Array = Match.advance(state, rules, words)
	events.append_array(happened)
	return happened


func run(ticks: int, winner: int = 0, mine: int = 0, theirs: int = 0) -> void:
	for i: int in ticks:
		tick(winner, mine, theirs)


## The winner swings this move until the round is decided, or it has run out.
func kill(winner: int, move: String) -> void:
	Attacks.begin(state.fighters[winner], state.fighters[1 - winner], move, true)
	for i: int in 120:
		tick(winner)
		if state.phase != Rounds.FIGHT:
			return


## Until the winner can act and no freeze holds the fight.
func settle(winner: int = 0) -> void:
	for i: int in 200:
		var me: Dictionary = state.fighters[winner]
		if int(state.freeze) == 0 and me.attack == "" and me.action != "attack":
			return
		tick(winner)


## Down, let go, then toward with Energy, as the computer and a player do.
func input(winner: int = 0, gap: int = 1) -> void:
	run(2, winner, InputWord.DOWN)
	run(gap, winner)
	for i: int in 3:
		tick(winner, word(winner, true, InputWord.ENERGY))
	tick(winner)


func kinds(kind: String) -> int:
	return events.filter(func(event: Dictionary) -> bool: return event.kind == kind).size()
