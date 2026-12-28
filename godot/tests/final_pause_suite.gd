# The Final Stroke behind the pause menu and a lost controller: nothing runs,
# a request is kept, and a match left there leaves nothing for the next.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Events := preload("res://tests/input_events.gd")
const Front := preload("res://modes/front.gd")
const MatchMode := preload("res://modes/match_mode.gd")
const InputWord := preload("res://sim/input_word.gd")
const Rounds := preload("res://sim/rounds.gd")
const Attacks := preload("res://sim/attacks.gd")
const Match := preload("res://sim/match.gd")
const StateHash := preload("res://session/state_hash.gd")

var _word: int = 0


func run(t: Check) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var front := Front.new()
	tree.root.add_child(front)
	for mode: String in ["two", "computer"]:
		var game: MatchMode = _begin(front, mode)
		_offer_with_request(t, game, mode)
		_behind_menu(t, game, mode)
		_without_controller(t, game, mode)
		_ticks(game, 100)
		t.ok(int(game.session.state.scene_left) > 0, mode + ": then the kept request is met")
		# Left from the pause menu during the offer.
		game.restart(Match.opening_state(game.session.rules))
		_offer_with_request(t, game, mode)
		game.open_controls()
		game._on_chosen("first", 0)
		game._on_chosen("first", 0)
		await tree.process_frame
		t.ok(front.running == null, mode + ": the match is left from the offer")
		game = _begin(front, mode)
		var state: Dictionary = game.session.state
		t.equal([state.phase, state.wins, state.final_by, state.final_left, state.scene_by],
				["opening", [0, 0], -1, 0, [0, 0]], mode + ": the next match starts clean")
		for fighter: Dictionary in state.fighters:
			t.equal([fighter.felled, fighter.offered, fighter.asked, fighter.action],
					[0, 0, 0, "idle"], mode + ": and so do its fighters")
		front.back()
		await tree.process_frame
	tree.root.remove_child(front)
	front.queue_free()


func _begin(front: Front, mode: String) -> MatchMode:
	front.start(mode, "easy", Events.key(KEY_ENTER, true))
	var game: MatchMode = front.running
	game.set_physics_process(false)
	game.effects.warming = false
	_word = 0
	game.input_source = func(player: int) -> int: return _word if player == 0 else 0
	return game


# Ticks as the engine would give them, so that whatever holds the match back does.
func _ticks(game: MatchMode, count: int) -> void:
	for i: int in count:
		game._physics_process(0.0)


# Player 1 has struck the winning blow and asked while still swinging.
func _offer_with_request(t: Check, game: MatchMode, mode: String) -> void:
	var state: Dictionary = game.session.state
	state.phase = Rounds.FIGHT
	state.wins = [2, 2]
	state.fighters[0].x = -7000
	state.fighters[1].x = 7000
	state.fighters[1].health = 1
	state.fighters[1].action = "stagger"
	state.fighters[1].stun = 60
	Attacks.begin(state.fighters[0], state.fighters[1], "Straight Cut", true)
	for i: int in 60:
		_ticks(game, 1)
		if game.session.state.phase == Rounds.FINISH:
			break
	_word = InputWord.DOWN
	_ticks(game, 2)
	_word = 0
	_ticks(game, 1)
	_word = InputWord.RIGHT | InputWord.ENERGY
	_ticks(game, 2)
	_word = 0
	state = game.session.state
	t.equal([state.phase, state.fighters[0].asked, int(state.scene_left)], [Rounds.FINISH, 1, 0],
			mode + ": offered, with a request waiting")


func _behind_menu(t: Check, game: MatchMode, mode: String) -> void:
	var before: int = StateHash.of(game.session.state)
	game.open_controls()
	_ticks(game, 400)
	t.equal(StateHash.of(game.session.state), before, mode + ": the pause menu stops everything")
	game.close_menu()


func _without_controller(t: Check, game: MatchMode, mode: String) -> void:
	var before: int = StateHash.of(game.session.state)
	game.hub_node.hub.router.lost[0] = true
	_ticks(game, 400)
	t.equal(StateHash.of(game.session.state), before, mode + ": so does a lost controller")
	game.hub_node.hub.router.lost[0] = false
