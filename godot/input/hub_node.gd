# Connects a hub to the running game. Add it to a scene, then call
# hub.sample() once in each physics tick.
extends Node

const Hub := preload("res://input/hub.gd")

var hub: Hub


func _ready() -> void:
	if hub == null:
		hub = Hub.new()
	Input.set_ignore_joypad_on_unfocused_application(true)
	Input.joy_connection_changed.connect(hub.connection_changed)


func _input(event: InputEvent) -> void:
	hub.handle(event)


func _notification(what: int) -> void:
	if hub != null and what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		hub.set_focus(false)
	elif hub != null and what == NOTIFICATION_APPLICATION_FOCUS_IN:
		hub.set_focus(true)
