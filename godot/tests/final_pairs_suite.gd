# The end of a match between every pair of fighters, through the whole of the
# match scene: view, effects, sounds and HUD. Only Itsuki has a Final Stroke, and
# none of what shows an Ultimate takes it for one.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Events := preload("res://tests/input_events.gd")
const Front := preload("res://modes/front.gd")
const MatchMode := preload("res://modes/match_mode.gd")
const InputWord := preload("res://sim/input_word.gd")
const Rounds := preload("res://sim/rounds.gd")
const Attacks := preload("res://sim/attacks.gd")
const Reactions := preload("res://sim/reactions.gd")
const UltimateScene := preload("res://view/energy/ultimate_scene.gd")

var _word: int = 0


func run(t: Check) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var front := Front.new()
	tree.root.add_child(front)
	for first: String in ["itsuki", "shihou"]:
		for second: String in ["itsuki", "shihou"]:
			front.fighters.chosen.assign([first, second])
			front.start("two")
			_played(t, front.running, "%s against %s" % [first, second], first == "itsuki")
			front.back()
			await tree.process_frame
	tree.root.remove_child(front)
	front.queue_free()


func _played(t: Check, game: MatchMode, who: String, has_stroke: bool) -> void:
	game.set_physics_process(false)
	_word = 0
	game.input_source = func(player: int) -> int: return _word if player == 0 else 0
	var state: Dictionary = game.session.state
	state.phase = Rounds.FIGHT
	state.wins = [2, 2]
	state.fighters[0].x = -7000
	state.fighters[1].x = 7000
	state.fighters[1].health = 1
	state.fighters[1].action = Reactions.STAGGER
	state.fighters[1].stun = 90
	var rules: Dictionary = game.session.rules
	Attacks.begin(state.fighters[0], state.fighters[1],
			rules.fighters[state.fighters[0].who].by_input["V"], true)
	for i: int in 90:
		_tick(game)
	state = game.session.state
	if not has_stroke:
		t.equal([state.phase, state.wins[0], state.final_by, state.scene_left],
				[Rounds.CLOSING, 3, -1, 0], who + ": the round ends as before")
		t.ok(state.fighters[1].action != Reactions.DAZED, who + ": and the loser falls")
		return
	t.equal([state.phase, state.fighters[1].action], [Rounds.FINISH, Reactions.DAZED], who + ": offered")
	# Watched from the input on, the scene's first ticks among them.
	var seen: Array = [false, false, []]
	for word: Array in [[InputWord.DOWN, 2], [0, 1], [InputWord.RIGHT | InputWord.ENERGY, 3], [0, 5]]:
		_word = word[0]
		for i: int in int(word[1]):
			_tick(game)
			_watch(game, seen)
	state = game.session.state
	var length: int = int(state.scene_left)
	t.ok(length > 0, who + ": the scene is held")
	for i: int in length + 5:
		_tick(game)
		_watch(game, seen)
	t.equal(seen + [game.session.state.phase], [false, false, [], Rounds.CLOSING],
			who + ": no Ultimate is shown or heard, the bottom line stays, and the match closes")


# seen: an Ultimate was shown, the bottom line was hidden, its sounds asked for.
func _watch(game: MatchMode, seen: Array) -> void:
	var state: Dictionary = game.session.state
	if int(state.scene_left) > 0:
		seen[0] = seen[0] or UltimateScene.striker(state) >= 0
		seen[1] = seen[1] or not game.hud._help.visible
	seen[2].append_array(game.sounds._energy.cues.filter(
			func(cue: Array) -> bool: return String(cue[0]).begins_with("storm")))


func _tick(game: MatchMode) -> void:
	game.step(game._words())
	game._process(1.0 / 60.0)
