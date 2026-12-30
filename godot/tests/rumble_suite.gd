# The rumble and its setting. No controller is here: stand-ins record what one
# would have been told.
extends RefCounted

const Rumble := preload("res://view/rumble.gd")
const Volume := preload("res://view/sound/volume.gd")
const Front := preload("res://modes/front.gd")
const Loader := preload("res://data/loader.gd")
const Router := preload("res://input/router.gd")
const InputWord := preload("res://sim/input_word.gd")
const Sound := preload("res://tests/sound_suite.gd")
const Kind := preload("res://tests/weight_suite.gd")
const Check := preload("res://tests/check.gd")

const FOLDER: String = "user://test_rumble/"
## The two pads of these tests.
const PADS: Array = [3, 5]


func run(t: Check) -> void:
	var rules: Dictionary = Loader.load_rules().rules
	DirAccess.make_dir_recursive_absolute(FOLDER)
	_rumble(t)
	_old_settings(t)
	_wiring(t, rules)
	await _match(t, rules)
	Volume.apply({"master": 10, "effects": 10})


# A node that records instead of shaking.
static func _stand_in(rumble: Rumble, calls: Array, stops: Array) -> void:
	rumble.start = func(device: int, weak: float, strong: float, seconds: float) -> void:
		calls.append([device, snappedf(weak, 0.001), snappedf(strong, 0.001), seconds])
	rumble.stop = func(device: int) -> void: stops.append(device)


static func _blow(id: int, tier: String, by: int = 0) -> Dictionary:
	return {"id": id, "tier": tier, "by": by, "on": 1 - by, "at": Vector3.ZERO}


func _rumble(t: Check) -> void:
	Volume.apply({"master": 10, "effects": 10, "rumble": 10})
	var rumble := Rumble.new()
	var calls: Array = []
	var stops: Array = []
	var held: Array = PADS.duplicate()
	Sound._root().add_child(rumble)
	_stand_in(rumble, calls, stops)
	rumble.devices = func() -> Array: return held
	rumble.feel([_blow(1, "heavy")])
	t.equal(calls, [[5, 0.0, 0.6, 0.12], [3, 0.0, 0.3, 0.12]], "struck in full, striker half")
	rumble.feel([_blow(1, "heavy")])
	t.equal(calls.size(), 2, "once, however often the tick is played")
	rumble.frame(1.0, false)
	calls.clear()
	rumble.feel([_blow(2, "block")])
	t.equal(calls, [[5, 0.3, 0.0, 0.06]], "a block is felt by the one blocking alone")
	rumble.frame(1.0, false)
	calls.clear()
	rumble.feel([_blow(3, "launch")])
	t.equal(calls.size(), 2, "a launch starts low")
	rumble.frame(0.08, false)
	t.equal(calls.slice(2), [[5, 0.3, 0.8, 0.18], [3, 0.15, 0.4, 0.18]], "and swells")
	calls.clear()
	rumble.feel([_blow(4, "light")])
	t.equal(calls, [], "a tick does not cut a thump short")
	rumble.frame(1.0, false)
	rumble.feel([_blow(5, "launch")])
	rumble.frame(0.0, true)
	t.equal(stops, [5, 3], "waiting stops both")
	calls.clear()
	rumble.frame(1.0, false)
	t.equal(calls, [], "and what was still to come is dropped")
	rumble.feel([_blow(6, "heavy")])
	stops.clear()
	rumble._connection(5, false)
	t.equal(stops, [5], "a lost controller is stopped")
	# Device -2 is no one, -1 the keyboard.
	for case: Array in [[[-1, 5], [true, true], [5]], [[-2, 5], [true, true], [5]],
			[[3, 5], [true, false], [3]]]:
		calls.clear()
		rumble.frame(1.0, false)
		held.assign(case[0])
		rumble.humans = case[1]
		rumble.feel([_blow(20, "heavy")])
		t.equal(calls.map(func(call: Array) -> int: return call[0]), case[2],
				"only a person's own controller: %s %s" % [case[0], case[1]])
		rumble.clear()
	held.assign(PADS)
	rumble.humans = [true, true]
	calls.clear()
	Volume.apply({"master": 10, "effects": 10, "rumble": 5})
	rumble.feel([_blow(30, "heavy")])
	t.equal(calls, [[5, 0.0, 0.3, 0.12], [3, 0.0, 0.15, 0.12]], "half strength")
	rumble.clear()
	calls.clear()
	Volume.apply({"master": 10, "effects": 10, "rumble": 0})
	rumble.feel([_blow(31, "heavy")])
	t.equal(calls, [], "none at nought")
	Sound._done(rumble)


func _old_settings(t: Check) -> void:
	FileAccess.open(Volume.path(FOLDER), FileAccess.WRITE).store_string("{\"master\":3,\"effects\":0}")
	t.equal(Volume.read(FOLDER), {"master": 3, "effects": 0, "rumble": 7, "shake": 10},
			"a file from before rumble keeps its volumes")
	DirAccess.remove_absolute(Volume.path(FOLDER))


# A real blow, played by the match itself, reaches the controllers.
func _wiring(t: Check, rules: Dictionary) -> void:
	var front := Front.new()
	front.save_folder = FOLDER
	Sound._root().add_child(front)
	front.start("two", "easy")
	var game: Node = front.running
	var calls: Array = []
	_stand_in(game.rumble, calls, [])
	Volume.apply({"master": 10, "effects": 10, "rumble": 10})
	game.hub_node.hub.router.devices[0] = PADS[0]
	game.hub_node.hub.router.devices[1] = PADS[1]
	var fighters: Array = game.session.state.fighters
	fighters[0].x = -5000
	fighters[1].x = 5000
	for tick: int in 200:
		game.step([InputWord.HORIZONTAL if tick % 60 == 30 else 0, 0])
		if not calls.is_empty():
			break
	t.ok(calls.any(func(call: Array) -> bool: return call[0] == PADS[1]), "a hit in play is felt")
	Sound._done(front)


# The match itself: its events reach the controllers once, and each mode leaves
# alone who is not a person.
func _match(t: Check, rules: Dictionary) -> void:
	var front := Front.new()
	front.save_folder = FOLDER
	Sound._root().add_child(front)
	for mode: String in ["two", "computer", "practice"]:
		front.start(mode, "easy")
		var game: Node = front.running
		var calls: Array = []
		var stops: Array = []
		_stand_in(game.rumble, calls, stops)
		var router: Router = game.hub_node.hub.router
		router.devices[0] = PADS[0]
		router.devices[1] = PADS[1]
		Volume.apply({"master": 10, "effects": 10, "rumble": 10})
		var move: String = Kind.moves(rules)[1]
		var hit: Array = [Sound._event(7, "hit", 0, move)]
		game.sounds.observe(hit, game.session.state, game.session.rules)
		game.rumble.feel(game.sounds.weight.blows)
		var both: Array = PADS if mode == "two" else [PADS[0]]
		var felt: Array = calls.map(func(call: Array) -> int: return call[0])
		felt.sort()
		t.equal(felt, both, "%s: who feels it" % mode)
		# Rewound, the same tick is new to the sounds but not to the hands.
		calls.clear()
		var back: Dictionary = game.session.state.duplicate(true)
		back.tick = int(back.tick) - 1
		game.sounds.observe([], back, game.session.rules)
		game.sounds.observe(hit, game.session.state, game.session.rules)
		t.equal(game.sounds.weight.blows.size(), 1, "the blow comes again")
		game.rumble.feel(game.sounds.weight.blows)
		t.equal(calls, [], "%s: and is not felt again" % mode)
		router.lost[0] = true
		game._process(0.01)
		t.equal(stops.size(), both.size(), "%s: a lost controller stops the shaking" % mode)
		router.lost[0] = false
		game.rumble.clear()
		game.rumble.feel([_blow(8, "heavy")])
		stops.clear()
		game.open_controls()
		game._process(0.01)
		t.equal(stops.size(), both.size(), "%s: so does a menu" % mode)
		front.back()
	Sound._done(front)
