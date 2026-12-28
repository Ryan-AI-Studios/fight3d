# The Final Stroke's rules: when it is offered, what the two can do while it is,
# and the input.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Kit := preload("res://tests/final_kit.gd")
const Match := preload("res://sim/match.gd")
const InputWord := preload("res://sim/input_word.gd")
const Rounds := preload("res://sim/rounds.gd")
const Reactions := preload("res://sim/reactions.gd")
const Attacks := preload("res://sim/attacks.gd")
const Loader := preload("res://data/loader.gd")
const MoveLoader := preload("res://data/move_loader.gd")


func run(t: Check) -> void:
	_offered(t)
	_not_offered(t)
	_dazed(t)
	_winner_moves(t)
	_input(t)
	_data(t)
	_launcher(t)
	_traded_for_a_scene(t)


static func _offer(winner: int = 0, move: String = "Straight Cut") -> Kit:
	var kit := Kit.new()
	kit.setup(winner)
	kit.kill(winner, move)
	kit.settle(winner)
	return kit


func _offered(t: Check) -> void:
	for winner: int in 2:
		for move: String in ["Straight Cut", "First Wind", "Heel", "Root Splitter", "Rising Moon",
				"Drawn Breath", "Turning Tide"]:
			var kit := _offer(winner, move)
			var loser: Dictionary = kit.state.fighters[1 - winner]
			t.equal([kit.state.phase, loser.action, loser.health, kit.state.final_by],
					[Rounds.FINISH, Reactions.DAZED, 0, winner], "%s by %d is offered" % [move, winner])
			t.equal([kit.kinds("final_offer"), kit.kinds("knockdown"), kit.kinds("launch"),
					kit.kinds("round_end")], [1, 0, 0, 0], move + ": told as an offer, not a fall")
	var ids: Dictionary = {}
	var kit := _offer(0, "Falling Leaf")
	for event: Dictionary in kit.events:
		ids[event.id] = true
	t.equal(ids.size(), kit.events.size(), "no two events share an id")
	# At the arena's edge.
	var edge := Kit.new()
	var limit: int = int(edge.rules.arena.radius) - 10000
	for at: int in [-limit, limit]:
		edge.setup(0, 14000, at)
		edge.kill(0, "Straight Cut")
		t.equal(edge.state.phase, Rounds.FINISH, "offered at the edge, %d" % at)
		edge.settle()
		edge.input()
		t.ok(edge.kinds("final_stroke") == 1, "and taken there, %d" % at)


func _refused(t: Check, kit: Kit, what: String) -> void:
	t.ok(kit.state.phase == Rounds.CLOSING, "not offered after " + what + ": " + kit.state.phase)
	t.equal([kit.kinds("final_offer"), kit.kinds("round_end")], [0, 1], "the round closes, " + what)


func _not_offered(t: Check) -> void:
	var kit := Kit.new()
	kit.setup()
	kit.state.wins = [1, 1]
	kit.kill(0, "Straight Cut")
	_refused(t, kit, "a round that is not the match")
	kit.setup()
	kit.state.clock = 1
	kit.state.fighters[1].health = 500
	kit.tick()
	_refused(t, kit, "time running out")
	for move: String in ["Loose Wind", "Horizon", "Eye of the Storm"]:
		kit.setup(0, 30000 if move == "Loose Wind" else 18000)
		kit.kill(0, move)
		for i: int in 500:
			if kit.state.phase != Rounds.FIGHT:
				break
			kit.tick()
		_refused(t, kit, move)
	# A throw.
	kit.setup(0, 8000)
	kit.run(2, 0, InputWord.THROW)
	kit.run(80)
	_refused(t, kit, "a throw")
	for case: Array in [["a hit in the air", "y", 3000], ["a hit in a juggle", "action", "launched"]]:
		kit.setup()
		var loser: Dictionary = kit.state.fighters[1]
		loser[case[1]] = case[2]
		if case[1] == "y":
			loser.action = "air"
		else:
			loser.y = 3000
			loser.gravity = 1
			loser.rise = 200
		kit.kill(0, "Straight Cut")
		_refused(t, kit, case[0])
	kit.setup()
	kit.state.fighters[0].action = "air"
	kit.state.fighters[0].action_tick = 1
	kit.run(2, 0, InputWord.HORIZONTAL)
	kit.run(60)
	_refused(t, kit, "a jumping attack")
	kit.setup()
	kit.state.fighters[0].health = 1
	Attacks.begin(kit.state.fighters[1], kit.state.fighters[0], "Straight Cut", true)
	kit.kill(0, "Straight Cut")
	_refused(t, kit, "a double knockout")
	kit.rules.fighters[0].final_ticks = 0
	kit.setup()
	kit.kill(0, "Straight Cut")
	_refused(t, kit, "a winner with no scene")
	var endless := Kit.new()
	endless.rules.combat.endless = 1
	endless.setup()
	endless.kill(0, "Straight Cut")
	endless.run(60)
	t.equal([endless.state.phase, endless.kinds("final_offer")], [Rounds.FIGHT, 0],
			"never in Lessons or Free Practice, which are endless")


func _dazed(t: Check) -> void:
	var kit := _offer()
	var loser: Dictionary = kit.state.fighters[1]
	var before: Array = [loser.x, loser.z, loser.health]
	for bits: int in [InputWord.HORIZONTAL, InputWord.GUARD, InputWord.JUMP, InputWord.UP,
			InputWord.VERTICAL | InputWord.RIGHT]:
		kit.run(8, 0, 0, bits)
		kit.run(2)
	loser = kit.state.fighters[1]
	t.equal([loser.action, loser.attack, loser.x, loser.z, loser.health],
			[Reactions.DAZED, ""] + before, "the loser can do nothing")
	for bits: int in [InputWord.HORIZONTAL, InputWord.VERTICAL, InputWord.KICK, InputWord.THROW]:
		kit.run(2, 0, bits)
		kit.run(50)
	var clock: int = kit.state.clock
	kit.run(1)
	t.equal([kit.kinds("hit"), kit.kinds("grab"), kit.state.clock], [1, 0, clock],
			"attacks pass through, and the clock stands")


func _winner_moves(t: Check) -> void:
	var kit := _offer()
	var energy: int = kit.state.fighters[0].energy
	for bits: int in [InputWord.ENERGY, InputWord.ULTIMATE]:
		kit.run(2, 0, bits)
		kit.run(10)
	kit.run(3, 0, kit.word(0, true, InputWord.ENERGY))
	kit.run(10)
	t.equal([kit.state.fighters[0].attack, kit.state.fighters[0].energy, kit.state.fighters[0].denied],
			["", energy, 0], "Energy, Horizon and the Ultimate spend nothing and do nothing")
	# The step toward the loser that went with it runs out.
	kit.run(30)
	var at: Array = [kit.state.fighters[0].x, kit.state.fighters[0].z]
	for ticks: int in [2, 40]:
		kit.run(ticks, 0, InputWord.DOWN)
		kit.run(20)
	t.equal([kit.state.fighters[0].x, kit.state.fighters[0].z], at, "in reach, Down moves nobody")
	kit.run(30, 0, InputWord.UP)
	t.ok(kit.state.fighters[0].z != at[1], "Up still walks round")
	kit = Kit.new()
	kit.setup()
	kit.kill(0, "Straight Cut")
	kit.settle()
	kit.state.fighters[0].x -= 30000
	var z: int = kit.state.fighters[0].z
	kit.run(3, 0, InputWord.DOWN)
	kit.run(30)
	t.ok(kit.state.fighters[0].z != z, "out of reach, Down sidesteps as ever")


func _struck(kit: Kit) -> bool:
	return kit.kinds("final_stroke") == 1


func _input(t: Check) -> void:
	for winner: int in 2:
		var kit := _offer(winner)
		kit.input(winner)
		t.ok(_struck(kit) and int(kit.state.scene_left) > 0, "Down, then toward and Energy: %d" % winner)
	# Down held long, then left for toward: the time is counted from when it was
	# let go.
	for case: Array in [[29, true], [31, false]]:
		var kit := _offer()
		kit.run(90, 0, InputWord.DOWN)
		kit.run(case[0])
		kit.run(3, 0, kit.word(0, true, InputWord.ENERGY))
		t.equal(_struck(kit), case[1], "Down held long, let go for %d ticks" % case[0])
	# Down may be up to 30 ticks before.
	for case: Array in [[20, true], [40, false]]:
		var kit := _offer()
		kit.input(0, case[0])
		t.equal(_struck(kit), case[1], "%d ticks after Down" % case[0])
	var kit := _offer()
	kit.run(3, 0, kit.word(0, true, InputWord.ENERGY))
	kit.run(10)
	t.ok(not _struck(kit), "without Down, nothing")
	# Down held into toward, as a rolled stick.
	kit.run(4, 0, InputWord.DOWN)
	kit.run(3, 0, kit.word(0, true, InputWord.DOWN))
	kit.run(3, 0, kit.word(0, true, InputWord.ENERGY))
	t.ok(_struck(kit), "rolled from Down to toward")
	# Pressed during the killing blow's recovery and in the hit freeze.
	kit = Kit.new()
	kit.setup()
	kit.kill(0, "Straight Cut")
	t.ok(int(kit.state.freeze) > 0 and kit.state.fighters[0].attack != "", "still busy")
	kit.input()
	t.ok(not _struck(kit), "not while busy")
	kit.run(80)
	t.ok(_struck(kit), "but kept until the winner is free")
	# Out of reach nothing happens; walking in and trying again does.
	kit = _offer()
	kit.state.fighters[0].x -= 20000
	kit.input()
	kit.run(5)
	t.ok(not _struck(kit) and kit.state.fighters[0].attack == "", "out of reach, nothing")
	for i: int in 90:
		if absi(int(kit.state.fighters[1].x) - int(kit.state.fighters[0].x)) < 18000:
			break
		kit.tick(0, kit.word(0, true))
	kit.run(30)
	kit.input()
	t.ok(_struck(kit), "walk in and try again")


func _data(t: Check) -> void:
	var rules: Dictionary = Loader.load_rules().rules
	var shihou: Dictionary = MoveLoader.load_file("res://data/moves/shihou.json", rules.combat)
	t.equal([rules.fighters[0].final_ticks, shihou.final_ticks], [300, 0],
			"Itsuki has a scene and Shihou none yet")
	var text: String = FileAccess.get_file_as_string("res://data/moves/itsuki.json")
	for bad: String in ["0", "-5", "1.5", "\"long\""]:
		var changed: String = text.replace('"final_scene_ticks": 300', '"final_scene_ticks": ' + bad)
		t.ok(changed != text and MoveLoader.read_text(changed, "x", rules.combat).error != "", bad + " is refused")


# A blow that would have launched leaves the loser on the ground.
func _launcher(t: Check) -> void:
	var kit := _offer(0, "Rising Moon")
	for i: int in 40:
		kit.tick()
		var loser: Dictionary = kit.state.fighters[1]
		if loser.y != 0 or loser.action != Reactions.DAZED:
			break
	t.equal([kit.state.fighters[1].y, kit.state.fighters[1].action], [0, Reactions.DAZED],
			"a launcher leaves the loser standing")


# The winning blow and the loser's Ultimate land on the same tick: the Ultimate's
# scene is played, and the match then closes with no offer.
func _traded_for_a_scene(t: Check) -> void:
	for winner: int in 2:
		var kit := Kit.new()
		kit.setup(winner)
		var mine: Dictionary = kit.state.fighters[winner]
		var theirs: Dictionary = kit.state.fighters[1 - winner]
		Attacks.begin(mine, theirs, "Straight Cut", true)
		kit.tick()
		Attacks.begin(kit.state.fighters[1 - winner], kit.state.fighters[winner], "Eye of the Storm", true)
		for i: int in 40:
			kit.tick()
			if int(kit.state.scene_left) > 0:
				break
		t.ok(int(kit.state.scene_left) > 0 and kit.state.fighters[1 - winner].health == 0
				and kit.state.fighters[winner].health > 0, "both landed, winner %d" % winner)
		var offered: bool = kit.state.phase == Rounds.FINISH
		for i: int in 500:
			kit.tick()
			offered = offered or kit.state.phase == Rounds.FINISH
		t.ok(not offered and kit.kinds("final_offer") == 0,
				"no offer, then or after the scene, winner %d" % winner)
		t.equal([kit.state.phase, kit.state.wins[winner]], [Rounds.OVER, 3], "the match closes")
