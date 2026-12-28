# A controller lost in the middle of a match: what brings its player back.
extends "res://tests/lost_kit.gd"

const Check := preload("res://tests/check.gd")


func run(t: Check) -> void:
	_keys_do_not_take_over(t)
	_enter_hands_over_the_keyboard(t)
	_keyboard_held_by_the_other(t)
	_controller_takes_back(t)
	_new_number(t)
	_two_lost(t)
	_others_cannot(t)
	_leave_all_forgets(t)


func _keys_do_not_take_over(t: Check) -> void:
	for code: Key in [KEY_D, KEY_W, KEY_U, KEY_J, KEY_SPACE, KEY_LEFT]:
		var scene := _lost_match()
		_type(scene, code)
		var router := _router(scene)
		t.equal([router.lost[0], router.devices[0], router.devices[1]], [true, Router.NONE, Router.NONE],
				"key %s does not stand in for the lost controller" % OS.get_keycode_string(code))
		scene.free()


func _enter_hands_over_the_keyboard(t: Check) -> void:
	for code: Key in [KEY_ENTER, KEY_KP_ENTER]:
		var scene := _lost_match()
		_type(scene, code)
		var router := _router(scene)
		t.equal([router.lost[0], router.devices[0], router.devices[1]],
				[false, Router.KEYBOARD, Router.NONE], "Enter goes on with the keyboard")
		scene.free()


# Enter may be the other player's doing, so the lost player shares the keyboard
# the way a second player joins it.
func _keyboard_held_by_the_other(t: Check) -> void:
	var scene := _match()
	_type(scene, KEY_U)
	_pad(scene, 1)
	var router := _router(scene)
	t.equal(Array(router.devices), [Router.KEYBOARD, 1], "one on keys, one on a controller")
	_unplug(scene, 1)
	_type(scene, KEY_ENTER)
	_type(scene, KEY_D)
	_type(scene, KEY_U)
	t.equal([router.lost[1], router.devices[1]], [true, Router.NONE], "the keyboard player's keys do nothing")
	_type(scene, KEY_LEFT)
	t.equal([router.devices[0], router.devices[1], router.layout_for(1)],
			[Router.KEYBOARD, Router.KEYBOARD, "kb_shared"], "a key of the lost player's half shares it")
	scene.free()


func _controller_takes_back(t: Check) -> void:
	# Player 2 never joined, and open joining must not give them the returning pad.
	var scene := _lost_match()
	_plug(scene, 0, PAD_A)
	_pad(scene, 0)
	var router := _router(scene)
	t.equal(Array(router.devices), [0, Router.NONE], "the returning controller is player 1's")
	scene.free()
	# Player 1 went on with the keyboard.
	scene = _lost_match()
	_type(scene, KEY_ENTER)
	router = _router(scene)
	_plug(scene, 0, PAD_A)
	_pad(scene, 0)
	t.equal(Array(router.devices), [0, Router.NONE], "it takes player 1 back, not player 2")
	scene.free()
	# The same once both players are seated, when nothing else listens for joins.
	scene = _duel()
	_unplug(scene, 0)
	_type(scene, KEY_ENTER)
	router = _router(scene)
	t.equal([Array(router.devices), scene.hub_node.hub.joining], [[Router.KEYBOARD, 1], false],
			"both seated again")
	_plug(scene, 0, PAD_A)
	_pad(scene, 0)
	t.equal(Array(router.devices), [0, 1], "a button on the returning controller takes it back")
	scene.free()


func _new_number(t: Check) -> void:
	var scene := _lost_match()
	_type(scene, KEY_ENTER)
	_plug(scene, 5, PAD_A)
	_pad(scene, 5)
	t.equal(Array(_router(scene).devices), [5, Router.NONE], "matched by identity under a new number")
	scene.free()


func _two_lost(t: Check) -> void:
	# Player 2's controller returns first and goes to player 2.
	var scene := _duel()
	_unplug(scene, 0)
	_unplug(scene, 1)
	_plug(scene, 3, PAD_B)
	_pad(scene, 3)
	var router := _router(scene)
	t.equal(Array(router.devices), [Router.NONE, 3], "each controller returns to its own player")
	_plug(scene, 4, PAD_A)
	_pad(scene, 4)
	t.equal(Array(router.devices), [4, 3], "and so does the other")
	scene.free()
	# Two of one model cannot be told apart: the first to press takes the first place.
	scene = _match()
	_plugged = {0: PAD_A, 1: PAD_A}
	_pad(scene, 0)
	_pad(scene, 1)
	router = _router(scene)
	t.equal(Array(router.devices), [0, 1], "two of one model get a player each")
	_unplug(scene, 0)
	_unplug(scene, 1)
	_plug(scene, 1, PAD_A)
	_pad(scene, 1)
	t.equal(Array(router.devices), [1, Router.NONE], "the first to press takes the first place")
	_plug(scene, 0, PAD_A)
	_pad(scene, 0)
	t.equal(Array(router.devices), [1, 0], "the second takes the other")
	scene.free()
	# A waiting player is served before one who moved to the keyboard.
	scene = _match()
	_plugged = {0: PAD_A, 1: PAD_A}
	_pad(scene, 0)
	_pad(scene, 1)
	_unplug(scene, 0)
	_type(scene, KEY_ENTER)
	_unplug(scene, 1)
	_plug(scene, 1, PAD_A)
	_pad(scene, 1)
	t.equal(Array(_router(scene).devices), [Router.KEYBOARD, 1], "the waiting place comes first")
	scene.free()


func _others_cannot(t: Check) -> void:
	var scene := _duel()
	_unplug(scene, 0)
	var router := _router(scene)
	_pad(scene, 1)
	_pad(scene, 1, JOY_BUTTON_X)
	t.equal(Array(router.devices), [Router.NONE, 1], "the other controller stays where it is")
	_plug(scene, 0, PAD_A)
	_pad(scene, 0, JOY_BUTTON_START)
	t.ok(router.lost[0], "Start is for the menu, not for rejoining")
	for press: InputEvent in [Events.button(JOY_BUTTON_START, true, 1), Events.key(KEY_ESCAPE, true)]:
		scene._unhandled_input(press)
		t.ok(scene.controls != null, "the controls still open while waiting")
		scene.close_controls()
	scene.free()


func _leave_all_forgets(t: Check) -> void:
	var scene := _duel()
	_unplug(scene, 0)
	_type(scene, KEY_ENTER)
	var router := _router(scene)
	router.leave_all()
	_plug(scene, 0, PAD_A)
	t.ok(not router.can_reclaim(0), "choosing devices afresh forgets the old owners")
	scene.free()
