# Real input events in the versus scene: joining, and the controls screen
# opening over a fight and closing again.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Events := preload("res://tests/input_events.gd")
const Versus := preload("res://modes/versus.gd")
const Hub := preload("res://input/hub.gd")
const Screen := preload("res://ui/controls_screen.gd")

var _tree: SceneTree = Engine.get_main_loop() as SceneTree


func run(t: Check) -> void:
	_pause(t)
	_keys(t)
	_presses(t)
	await _close_in_tree(t)
	await _shown_again(t)


func _key(code: Key, pressed: bool = true) -> InputEventKey:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = pressed
	return event


# A match nobody has joined, stepped by hand.
func _match() -> Versus:
	var scene := Versus.new()
	scene._ready()
	return scene


func _send(scene: Versus, code: Key, pressed: bool) -> void:
	scene.hub_node._input(_key(code, pressed))


func _attack(scene: Versus, player: int = 0) -> String:
	return scene.session.state.fighters[player].attack


func _ticks(scene: Versus, count: int) -> void:
	for i: int in count:
		scene._physics_process(0.0)


# The match waits behind the controls screen and goes on when it closes.
func _pause(t: Check) -> void:
	var scene := _match()
	_ticks(scene, 1)
	t.equal(scene.session.state.tick, 1, "the match runs")
	scene.open_controls()
	t.ok(scene.controls != null and not scene.hub_node.is_processing_input(),
			"the screen takes the input")
	_ticks(scene, 1)
	t.equal(scene.session.state.tick, 1, "and the match waits")
	scene.controls.model.activate("done")
	t.ok(scene.controls == null and scene.hub_node.is_processing_input() and scene.hub_node.hub.joining,
			"Done closes it, and players may join again")
	_ticks(scene, 1)
	t.equal(scene.session.state.tick, 2, "the match goes on")
	scene.free()


# A real key event joins a player, and only a later press reaches the fight.
func _keys(t: Check) -> void:
	var scene := _match()
	_send(scene, KEY_U, true)
	_ticks(scene, 20)
	t.equal(_attack(scene), "", "the press that joins does not attack, however long it is held")
	t.equal(scene.hub_node.hub.router.devices[0], scene.hub_node.hub.router.KEYBOARD, "it joins")
	_send(scene, KEY_U, false)
	_ticks(scene, 1)
	_send(scene, KEY_U, true)
	_ticks(scene, 1)
	t.equal([_attack(scene), _attack(scene, 1)], ["First Wind", ""], "the next press cuts")
	# A button still down when the controls close does nothing until pressed anew.
	scene.open_controls()
	scene.close_controls()
	_ticks(scene, 60)
	t.equal(_attack(scene), "", "a held button is ignored after closing")
	_send(scene, KEY_U, false)
	_ticks(scene, 1)
	_send(scene, KEY_U, true)
	_ticks(scene, 1)
	t.equal(_attack(scene), "First Wind", "until it is pressed again")
	scene.free()


# Only what is really held when the controls close waits to be let go.
func _presses(t: Check) -> void:
	var scene := _match()
	_send(scene, KEY_U, true)
	_send(scene, KEY_U, false)
	_ticks(scene, 2)
	t.equal(_attack(scene), "", "a joining tap does not attack either")
	scene.open_controls()
	scene.close_controls()
	_send(scene, KEY_U, true)
	_ticks(scene, 1)
	t.equal(_attack(scene), "First Wind", "a new press on the first tick after closing counts")
	_send(scene, KEY_U, false)
	_ticks(scene, 60)
	scene.open_controls()
	scene.controls.handle(_key(KEY_U))
	scene.controls.handle(_key(KEY_U, false))
	scene.close_controls()
	_ticks(scene, 3)
	t.equal(_attack(scene), "", "a tap made in the menu does not attack")
	scene.free()


# The screen leaves the tree when it closes, which a scene outside one cannot show.
func _close_in_tree(t: Check) -> void:
	var scene := Versus.new()
	_tree.root.add_child(scene)
	scene.set_physics_process(false)
	_send(scene, KEY_U, true)
	scene.open_controls()
	_tree.root.push_input(_key(KEY_ESCAPE))
	t.ok(scene.controls == null, "Escape closes the controls and does not open them again")
	await _tree.process_frame
	await _tree.process_frame
	t.ok(scene.hub_node.hub.joining, "a player who has not joined still can")
	_send(scene, KEY_LEFT, true)
	t.equal(scene.hub_node.hub.router.devices[1], scene.hub_node.hub.router.KEYBOARD, "and does")
	scene.free()


func _shown_again(t: Check) -> void:
	var hub := Hub.new(Events.clean_folder("shown"))
	var screen := Screen.new()
	screen.setup(hub)
	_tree.root.add_child(screen)
	screen.model.activate("done")
	t.ok(not hub.router.joined.is_connected(screen.model._on_joined), "closed, it stops listening")
	screen.hide()
	screen.show()
	await _tree.process_frame
	t.ok(hub.router.joined.is_connected(screen.model._on_joined)
			and hub.router.device_lost.is_connected(screen.model._on_lost),
			"shown again, it listens again")
	screen.free()
