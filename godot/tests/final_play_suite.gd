# The Final Stroke as it is played: from real key and controller events, and by
# the computer at each level.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Kit := preload("res://tests/final_kit.gd")
const Events := preload("res://tests/input_events.gd")
const Hub := preload("res://input/hub.gd")
const Computer := preload("res://modes/computer/computer.gd")
const Rounds := preload("res://sim/rounds.gd")


func run(t: Check) -> void:
	_keyboard(t)
	_controller(t)
	_computer(t)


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


func _computer(t: Check) -> void:
	var taken: Dictionary = {}
	var soonest: int = 1000
	for level: String in ["easy", "normal", "hard"]:
		var count: int = 0
		var kit := _offer()
		var computer := Computer.new(kit.rules, level, 1, 0)
		for trial: int in 40:
			kit.setup(0, 14000 if trial % 2 == 0 else 34000)
			# The killing blow is placed, then the computer walks in from any distance.
			var far: int = kit.state.fighters[1].x
			kit.state.fighters[1].x = int(kit.state.fighters[0].x) + 14000
			kit.kill(0, "Straight Cut")
			kit.state.fighters[1].x = far + 0
			computer.reset()
			var ticks: int = 0
			while kit.state.phase == Rounds.FINISH and int(kit.state.scene_left) == 0 and ticks < 400:
				kit.tick(0, computer.word(kit.state))
				ticks += 1
			if int(kit.state.scene_left) > 0:
				count += 1
				soonest = mini(soonest, ticks)
		taken[level] = count
	t.ok(taken.hard >= 36, "Hard nearly always: %d of 40" % taken.hard)
	t.ok(taken.easy <= 12, "Easy seldom: %d of 40" % taken.easy)
	t.ok(taken.normal > taken.easy and taken.normal < taken.hard, "Normal between: %d" % taken.normal)
	t.ok(soonest >= 25, "after a pause that looks human: %d" % soonest)
