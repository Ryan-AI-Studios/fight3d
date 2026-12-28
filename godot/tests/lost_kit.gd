# A match with stand-in controllers that can be unplugged, shared by the lost
# controller suites.
extends RefCounted

const Events := preload("res://tests/input_events.gd")
const Router := preload("res://input/router.gd")
const Versus := preload("res://modes/versus.gd")

const PAD_A: String = "model-a"
const PAD_B: String = "model-b"

# device number -> identity, standing in for what the engine reports.
var _plugged: Dictionary = {}


func _match() -> Versus:
	_plugged = {0: PAD_A, 1: PAD_B}
	var scene := Versus.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(scene)
	scene.set_physics_process(false)
	scene.hub_node.hub.router.identity_of = func(device: int) -> String:
		return _plugged.get(device, "")
	return scene


# Player 1 on a controller, player 2 never joined, and then the controller goes.
func _lost_match() -> Versus:
	var scene := _match()
	_pad(scene, 0)
	_unplug(scene, 0)
	return scene


# Both players on controllers.
func _duel() -> Versus:
	var scene := _match()
	_pad(scene, 0)
	_pad(scene, 1)
	return scene


func _router(scene: Versus) -> Router:
	return scene.hub_node.hub.router


func _unplug(scene: Versus, device: int) -> void:
	_plugged.erase(device)
	scene.hub_node.hub.connection_changed(device, false)


func _plug(scene: Versus, device: int, identity: String) -> void:
	_plugged[device] = identity
	scene.hub_node.hub.connection_changed(device, true)


func _tap(scene: Versus, press: InputEvent, release: InputEvent) -> void:
	scene.hub_node._input(press)
	scene.hub_node._input(release)


func _pad(scene: Versus, device: int, button: int = JOY_BUTTON_A) -> void:
	_tap(scene, Events.button(button, true, device), Events.button(button, false, device))


func _type(scene: Versus, code: Key) -> void:
	_tap(scene, Events.key(code, true), Events.key(code, false))


func _ticks(scene: Versus, count: int) -> void:
	for i: int in count:
		scene._physics_process(0.0)
