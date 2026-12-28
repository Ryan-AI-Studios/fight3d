# What a player sees and the match does while a controller is lost and after.
extends "res://tests/lost_kit.gd"

const Check := preload("res://tests/check.gd")
const Kit := preload("res://tests/sim_kit.gd")
const Labels := preload("res://input/labels.gd")
const PauseOverlay := preload("res://ui/pause_overlay.gd")
const StateHash := preload("res://session/state_hash.gd")


func run(t: Check) -> void:
	_screen(t)
	_sharing_hint(t)
	_enter_in_the_controls(t)
	_taking_back_holds(t)
	_ready_hold(t)
	_same_match(t)


func _screen(t: Check) -> void:
	var scene := _lost_match()
	var shown: PauseOverlay = scene.pause
	scene._process(0.0)
	t.ok(shown.visible, "the pause screen is up")
	t.equal(shown.title.text, "Paused", "it says so")
	t.ok(shown.detail.text.contains("Player 1"), "and who lost their controller")
	t.ok(shown.detail.text.contains("Enter"), "and how to go on")
	scene.open_controls()
	scene._process(0.0)
	t.ok(not shown.visible, "it stays out of the way of the controls")
	scene.close_controls()
	scene.free()
	scene = _duel()
	scene._process(0.0)
	t.ok(not scene.pause.visible, "no pause screen in a normal match")
	_unplug(scene, 0)
	_unplug(scene, 1)
	scene._process(0.0)
	t.ok(scene.pause.detail.text.contains("Players 1 and 2"), "both are named")
	scene.free()


# Every key the screen names must really bring the lost player back, whichever
# of the two has the keyboard.
func _sharing_hint(t: Check) -> void:
	for lost: int in 2:
		var scene := _match()
		if lost == 0:
			_pad(scene, 0)
			_type(scene, KEY_U)
		else:
			_type(scene, KEY_U)
			_pad(scene, 0)
		_unplug(scene, 0)
		var named: Array[Key] = scene.pause.share_keys()
		t.ok(not named.is_empty(), "keys are named for player %d" % (lost + 1))
		scene._process(0.0)
		for code: Key in named:
			t.ok(scene.pause.detail.text.contains(Labels.text("key:%d" % code, "xbox")), "and shown")
		for code: Key in named:
			_type(scene, code)
			t.equal(_router(scene).devices[lost], Router.KEYBOARD,
					"%s brings player %d back" % [OS.get_keycode_string(code), lost + 1])
			# Lose them again for the next key.
			_router(scene).devices[lost] = Router.NONE
			_router(scene).lost[lost] = true
		scene.free()


func _enter_in_the_controls(t: Check) -> void:
	var scene := _lost_match()
	scene.open_controls()
	var row: int = scene.controls.model.row
	var col: int = scene.controls.model.col
	scene.controls.handle(Events.key(KEY_ENTER, true))
	t.equal(_router(scene).devices[0], Router.KEYBOARD, "Enter also rejoins from the controls")
	t.equal([scene.controls.model.row, scene.controls.model.col,
			scene.controls.model.player], [row, col, 0], "and chooses nothing there")
	scene.free()


# A controller taken back from the keyboard holds the match too.
func _taking_back_holds(t: Check) -> void:
	var scene := _duel()
	_unplug(scene, 0)
	_type(scene, KEY_ENTER)
	_ticks(scene, PauseOverlay.READY_TICKS + 1)
	_plug(scene, 0, PAD_A)
	var tick: int = scene.session.state.tick
	_pad(scene, 0)
	_ticks(scene, PauseOverlay.READY_TICKS)
	t.equal(scene.session.state.tick, tick, "nothing moves for half a second")
	_ticks(scene, 1)
	t.equal(scene.session.state.tick, tick + 1, "then it goes on")
	scene.free()


# Half a second of Ready, in which nothing steps and no press is kept.
func _ready_hold(t: Check) -> void:
	var scene := _duel()
	_ticks(scene, 5)
	_unplug(scene, 0)
	_ticks(scene, 5)
	# Player 2 taps while the match waits.
	_pad(scene, 1, JOY_BUTTON_X)
	_plug(scene, 0, PAD_A)
	var tick: int = scene.session.state.tick
	scene.hub_node._input(Events.button(JOY_BUTTON_X, true, 0))
	scene._process(0.0)
	t.equal(scene.pause.title.text, "Ready", "the screen says Ready")
	_ticks(scene, PauseOverlay.READY_TICKS)
	t.equal(scene.session.state.tick, tick, "nothing moves for half a second")
	var quiet: bool = true
	for i: int in 60:
		_ticks(scene, 1)
		quiet = quiet and scene.session.state.fighters[0].attack == "" \
				and scene.session.state.fighters[1].attack == ""
	t.equal(scene.session.state.tick, tick + 60, "then the match goes on")
	t.ok(quiet, "neither the rejoining press nor a tap made while waiting attacks")
	scene._process(0.0)
	t.ok(not scene.pause.visible, "and the screen is gone")
	scene.free()


func _same_match(t: Check) -> void:
	var hashes: Array = []
	for interrupted: bool in [false, true]:
		var scene := _duel()
		var toward: Array = [Kit.R, Kit.L]
		scene.input_source = func(player: int) -> int:
			return toward[player] if scene.session.state.tick < 100 else 0
		_ticks(scene, 50)
		if interrupted:
			_unplug(scene, 0)
			_ticks(scene, 40)
			_plug(scene, 0, PAD_A)
			_pad(scene, 0)
			_ticks(scene, PauseOverlay.READY_TICKS)
		_ticks(scene, 100)
		hashes.append([scene.session.state.tick, StateHash.of(scene.session.state)])
		scene.free()
	t.equal(hashes[1], hashes[0], "a wait in the middle leaves the match as it was")
