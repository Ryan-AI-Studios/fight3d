# A match of the real modes at its last blow, for the suites of what the Final
# Stroke shows and sounds like. Not a suite.
extends RefCounted

const Events := preload("res://tests/input_events.gd")
const Front := preload("res://modes/front.gd")
const MatchMode := preload("res://modes/match_mode.gd")
const InputWord := preload("res://sim/input_word.gd")
const Rounds := preload("res://sim/rounds.gd")
const Attacks := preload("res://sim/attacks.gd")

var front := Front.new()
var game: MatchMode
var words: Array[int] = [0, 0]


func _init() -> void:
	(Engine.get_main_loop() as SceneTree).root.add_child(front)


## scripted false reads the players' devices, as a match does.
func begin(mode: String = "two", scripted: bool = true) -> void:
	front.start(mode, "easy", Events.key(KEY_ENTER, true))
	game = front.running
	game.set_physics_process(false)
	game.set_process(false)
	game.effects.warming = false
	words = [0, 0]
	if scripted:
		game.input_source = func(player: int) -> int: return words[player]


## One frame of the engine's ticks, then drawn.
func frames(count: int = 1) -> void:
	for i: int in count:
		game._physics_process(0.0)
		draw()


func draw() -> void:
	game.view.draw_between(game._older, game.session.state, 1.0)


func state() -> Dictionary:
	return game.session.state


## The winner strikes the blow that takes the match; ends as the offer opens.
func offer(winner: int = 0, apart: int = 14000) -> void:
	var at: Dictionary = state()
	at.phase = Rounds.FIGHT
	at.wins = [2, 2]
	at.fighters[0].x = -(apart >> 1)
	at.fighters[1].x = apart >> 1
	var loser: Dictionary = at.fighters[1 - winner]
	loser.health = 1
	loser.action = "stagger"
	loser.stun = 60
	var rules: Dictionary = game.session.rules.fighters[at.fighters[winner].who]
	var blow: String = "Straight Cut" if rules.moves.has("Straight Cut") else str(rules.by_input["V"])
	Attacks.begin(at.fighters[winner], loser, blow, true)
	for i: int in 90:
		frames()
		if state().phase == Rounds.FINISH:
			return


func toward(winner: int) -> int:
	var fighters: Array = state().fighters
	return InputWord.RIGHT if int(fighters[1 - winner].x) > int(fighters[winner].x) \
			else InputWord.LEFT


## Waits for the winner to be free, then gives the input.
func stroke(winner: int = 0) -> void:
	frames(60)
	words[winner] = InputWord.DOWN
	frames(2)
	words[winner] = 0
	frames()
	words[winner] = toward(winner) | InputWord.ENERGY
	frames(2)
	words[winner] = 0


func end() -> void:
	(Engine.get_main_loop() as SceneTree).root.remove_child(front)
	front.queue_free()


## Leaves the match for the first screen.
func leave() -> void:
	front.back()
	await (Engine.get_main_loop() as SceneTree).process_frame
