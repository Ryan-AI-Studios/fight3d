# Connects a hub to the running game. Add it to a scene, then call
# hub.sample() once in each physics tick.
extends Node

const Hub := preload("res://input/hub.gd")

var hub: Hub


func _enter_tree() -> void:
	if hub == null:
		hub = Hub.new()
	Input.set_ignore_joypad_on_unfocused_application(true)
	if not Input.joy_connection_changed.is_connected(hub.connection_changed):
		Input.joy_connection_changed.connect(hub.connection_changed)


func _exit_tree() -> void:
	if hub != null and Input.joy_connection_changed.is_connected(hub.connection_changed):
		Input.joy_connection_changed.disconnect(hub.connection_changed)


func _input(event: InputEvent) -> void:
	# Out of focus, a controller's readings are not kept either.
	if hub.sampler.focused:
		hub.handle(hub.pads.filter(event))


func _notification(what: int) -> void:
	if hub != null and what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		hub.set_focus(false)
	elif hub != null and what == NOTIFICATION_APPLICATION_FOCUS_IN:
		hub.set_focus(true)
