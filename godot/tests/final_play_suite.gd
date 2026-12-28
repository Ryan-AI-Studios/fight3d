# The Final Stroke as it is played: from real key and controller events, and by
# the computer at each level.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Kit := preload("res://tests/final_kit.gd")
const Events := preload("res://tests/input_events.gd")
const Hub := preload("res://input/hub.gd")
const Attacks := preload("res://sim/attacks.gd")
const Computer := preload("res://modes/computer/computer.gd")
const Levels := preload("res://modes/computer/levels.gd")
const Rounds := preload("res://sim/rounds.gd")
const InputWord := preload("res://sim/input_word.gd")
const ComputerMatch := preload("res://modes/computer_match.gd")


func run(t: Check) -> void:
	_keyboard(t)
	_controller(t)
	_unspent(t)
	_computer(t)
	_walking(t)
	_against(t)


static func _offer() -> Kit:
	var kit := Kit.new()
	kit.setup()
	kit.kill(0, "Straight Cut")
	kit.settle()
	return kit


# Each entry is [events, ticks to hold].
func _play(hub: Hub, kit: Kit, script: Array) -> Array:
	var at: Array = [kit.state.fighters[0].x, kit.state.fighters[0].z]
	var moved: int = 0
	for entry: Array in script:
		for event: InputEvent in entry[0]:
			hub.handle(event)
		for i: int in int(entry[1]):
			kit.tick(0, hub.sample([true, false])[0])
			moved = maxi(moved, absi(int(kit.state.fighters[0].z) - int(at[1])))
	return [kit.kinds("final_stroke"), moved]


func _hub(press: InputEvent, release: InputEvent) -> Hub:
	var hub := Hub.new(Events.clean_folder("final"))
	hub.joining = true
	hub.handle(press)
	hub.handle(release)
	hub.sample()
	hub.joining = false
	return hub


func _keyboard(t: Check) -> void:
	var down := func(code: int) -> InputEvent: return Events.key(code, true)
	var up := func(code: int) -> InputEvent: return Events.key(code, false)
	for case: Array in [
			["tapped Down", [[[down.call(KEY_S)], 2], [[up.call(KEY_S)], 2],
					[[down.call(KEY_D), down.call(KEY_O)], 4]]],
			["held Down into toward", [[[down.call(KEY_S)], 20], [[down.call(KEY_D)], 2],
					[[up.call(KEY_S), down.call(KEY_O)], 4]]]]:
		var hub := _hub(down.call(KEY_J), up.call(KEY_J))
		var result: Array = _play(hub, _offer(), case[1])
		t.equal(result, [1, 0], "keyboard, %s: the stroke, and no sidestep" % case[0])


func _controller(t: Check) -> void:
	var stick := func(x: float, y: float) -> Array:
		return [Events.axis(JOY_AXIS_LEFT_X, x), Events.axis(JOY_AXIS_LEFT_Y, y)]
	var energy := func(pressed: bool) -> InputEvent:
		return Events.button(JOY_BUTTON_RIGHT_SHOULDER, pressed)
	for case: Array in [
			["a flicked stick", [[stick.call(0.0, 1.0), 3], [stick.call(0.0, 0.0), 2],
					[stick.call(1.0, 0.0) + [energy.call(true)], 4]]],
			["a rolled stick", [[stick.call(0.0, 1.0), 12], [stick.call(0.8, 0.8), 3],
					[stick.call(1.0, 0.0), 2], [[energy.call(true)], 4]]]]:
		var hub := _hub(Events.button(JOY_BUTTON_A, true), Events.button(JOY_BUTTON_A, false))
		var result: Array = _play(hub, _offer(), case[1])
		t.equal(result, [1, 0], "controller, %s: the stroke, and no sidestep" % case[0])


# Offered the stroke, nothing of Energy starts or is paid for, by any way in.
func _unspent(t: Check) -> void:
	for case: Array in [["Energy", InputWord.ENERGY], ["the Ultimate", InputWord.ULTIMATE]]:
		var kit := _offer()
		var full: int = _fill(kit)
		kit.run(2, 0, case[1])
		kit.run(2)
		var me: Dictionary = kit.state.fighters[0]
		t.ok(me.attack == "" and int(me.energy) == full, "%s: not started, not paid: %s %d" % [
				case[0], me.attack, me.energy])
	# No string leads into an Energy move yet, so one is made to.
	var kit := _offer()
	var moves: Dictionary = kit.rules.fighters[kit.state.fighters[0].who].moves
	moves["Straight Cut"].follow = ["Loose Wind"]
	_fill(kit)
	kit.run(2, 0, InputWord.VERTICAL)
	kit.run(2)
	kit.run(2, 0, InputWord.ENERGY)
	var me: Dictionary = kit.state.fighters[0]
	t.equal([me.attack, me.queued], ["Straight Cut", ""], "nor kept as the next of a string")


func _fill(kit: Kit) -> int:
	var full: int = int(kit.rules.combat.energy_segment) * int(kit.rules.combat.energy_segments)
	kit.state.fighters[0].energy = full
	return full


func _computer(t: Check) -> void:
	var taken: Dictionary = {}
	var soonest: int = 1000
	for level: String in ["easy", "normal", "hard"]:
		var count: int = 0
		var spent: int = 0
		var kit := _offer()
		var computer := Computer.new(kit.rules, level, 1, 1)
		for trial: int in 40:
			kit.setup(1, 14000 if trial % 2 == 0 else 34000)
			# The killing blow is placed, then the computer walks in from any distance.
			var far: int = kit.state.fighters[1].x
			kit.state.fighters[1].x = int(kit.state.fighters[0].x) + 14000
			# A full bar tempts it: a beam or a shot would pass through, and cost.
			var full: int = int(kit.rules.combat.energy_segment) * int(kit.rules.combat.energy_segments)
			kit.state.fighters[1].energy = full
			kit.kill(1, "Straight Cut")
			kit.state.fighters[1].x = far
			computer.reset()
			# It is asked from the blow on; its pause is counted from when it can move.
			while kit.state.phase == Rounds.FINISH and (kit.state.fighters[1].attack != ""
					or int(kit.state.freeze) > 0):
				kit.tick(1, computer.word(kit.state))
			var said: int = 0
			var ticks: int = 0
			while kit.state.phase == Rounds.FINISH and int(kit.state.scene_left) == 0 and ticks < 400:
				var word: int = computer.word(kit.state)
				said |= word
				kit.tick(1, word)
				ticks += 1
			spent += int(int(kit.state.fighters[1].energy) != full or said & InputWord.ULTIMATE != 0
					or not kit.state.projectiles.is_empty())
			if int(kit.state.scene_left) > 0:
				count += 1
				soonest = mini(soonest, ticks)
		taken[level] = count
		t.equal(spent, 0, level + ": no Energy move in the offer, with the bar full")
	t.ok(taken.hard >= 36, "Hard nearly always: %d of 40" % taken.hard)
	t.ok(taken.easy <= 12, "Easy seldom: %d of 40" % taken.easy)
	t.ok(taken.normal > taken.easy and taken.normal < taken.hard, "Normal between: %d" % taken.normal)
	t.ok(soonest >= int(Levels.of("hard").final_wait), "after a pause that looks human: %d" % soonest)


# Walking in with toward still held, Down only tapped, then Energy.
func _walking(t: Check) -> void:
	var keys := _hub(Events.key(KEY_J, true), Events.key(KEY_J, false))
	var kit := _offer()
	kit.state.fighters[0].x -= 12000
	var typed: Array = _play(keys, kit, [[[Events.key(KEY_D, true)], 40], [[Events.key(KEY_S, true)], 2],
			[[Events.key(KEY_S, false)], 2], [[Events.key(KEY_O, true)], 4]])
	t.equal(typed[0], 1, "keyboard: D held, S tapped, O")
	var pad := _hub(Events.button(JOY_BUTTON_A, true), Events.button(JOY_BUTTON_A, false))
	kit = _offer()
	kit.state.fighters[0].x -= 12000
	var stick := func(x: float, y: float) -> Array:
		return [Events.axis(JOY_AXIS_LEFT_X, x), Events.axis(JOY_AXIS_LEFT_Y, y)]
	var rolled: Array = _play(pad, kit, [[stick.call(1.0, 0.0), 40], [stick.call(0.8, 0.8), 3],
			[stick.call(1.0, 0.0), 2], [[Events.button(JOY_BUTTON_RIGHT_SHOULDER, true)], 4]])
	t.equal(rolled[0], 1, "controller: forward, down to it, forward, RB")


# The computer sits as player 2. Winning, it takes the stroke through the mode's
# own words; losing, it leaves the player's scene alone.
func _against(t: Check) -> void:
	for winner: int in 2:
		var game := ComputerMatch.new()
		game.seed_value = 7
		game.level = "hard"
		(Engine.get_main_loop() as SceneTree).root.add_child(game)
		game.set_physics_process(false)
		game.join_first(Events.key(KEY_ENTER, true))
		var kit := Kit.new()
		kit.rules = game.session.rules
		kit.setup(winner)
		for key: String in ["wins", "fighters"]:
			game.session.state[key] = kit.state[key]
		game.session.state.phase = Rounds.FIGHT
		kit.state = game.session.state
		# Reeling, so that it cannot guard the blow.
		kit.state.fighters[1 - winner].action = "stagger"
		kit.state.fighters[1 - winner].stun = 60
		Attacks.begin(kit.state.fighters[winner], kit.state.fighters[1 - winner], "Straight Cut", true)
		var mine: Array = []
		for i: int in 40:
			mine.append(0)
		mine.append_array([InputWord.DOWN, InputWord.DOWN, 0, -1, -1, -1])
		var scene: int = 0
		var pressed: int = 0
		for i: int in 900:
			var word: int = 0
			if winner == 0 and i < mine.size():
				word = mine[i] if mine[i] >= 0 else InputWord.RIGHT | InputWord.ENERGY
			game.input_source = func(player: int) -> int: return word if player == 0 else 0
			var words: Array = game._words()
			if kit.state.fighters[1].action == "dazed":
				pressed |= int(words[1])
			game.step(words)
			kit.state = game.session.state
			scene += int(int(kit.state.scene_left) > 0)
			if kit.state.phase == Rounds.OVER:
				break
		t.equal([kit.state.phase, kit.state.wins[winner], scene],
				["over", 3, int(kit.rules.fighters[winner].final_ticks)],
				"winner %d: the whole scene, then over" % winner)
		if winner == 0:
			t.equal(pressed, 0, "beaten, the computer presses nothing")
			# Nor on any dice: asked again of the same standing loser.
			kit.setup(0)
			kit.kill(0, "Straight Cut")
			for level: String in ["easy", "normal", "hard"]:
				var computer := Computer.new(kit.rules, level, 3, 1)
				var said: int = 0
				var beaten: Dictionary = kit.state.duplicate(true)
				for i: int in 400:
					said |= computer.word(beaten)
					beaten.tick += 1
				t.equal(said, 0, level + ": a beaten computer says nothing")
		game.get_parent().remove_child(game)
		game.queue_free()
