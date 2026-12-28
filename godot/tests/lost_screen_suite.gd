# What a player sees and the match does while a controller is lost and after.
extends "res://tests/lost_kit.gd"

const Check := preload("res://tests/check.gd")
const Kit := preload("res://tests/sim_kit.gd")
const PauseOverlay := preload("res://ui/pause_overlay.gd")
const StateHash := preload("res://session/state_hash.gd")


func run(t: Check) -> void:
	_screen(t)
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
