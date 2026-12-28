# The controls screen. It runs alone, or inside a menu that listens for closed.
extends Control

const Hub := preload("res://input/hub.gd")
const Labels := preload("res://input/labels.gd")
const Model := preload("res://ui/controls_model.gd")
const Styles := preload("res://ui/styles.gd")
const TestState := preload("res://ui/test_state.gd")
const View := preload("res://ui/controls_view.gd")

signal closed

var hub: Hub
var model: Model
var view: View
var lights := TestState.new()


# Call before adding to the tree to share a hub or to save somewhere else.
func setup(input_hub: Hub) -> void:
	hub = input_hub
	model = Model.new(hub)
	model.closed.connect(_on_closed)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var background := ColorRect.new()
	background.color = Styles.BACKGROUND
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	view = View.new()
	add_child(view)
	view.build(model)
	view.refresh()


func _ready() -> void:
	if hub == null:
		setup(Hub.new())
	Input.set_ignore_joypad_on_unfocused_application(true)
	# The model may only just have been made, and the screen may start hidden.
	_listen()
	_update_style()


func _enter_tree() -> void:
	if model != null:
		_listen()
	if not Input.joy_connection_changed.is_connected(_on_connection):
		Input.joy_connection_changed.connect(_on_connection)


func _exit_tree() -> void:
	if Input.joy_connection_changed.is_connected(_on_connection):
		Input.joy_connection_changed.disconnect(_on_connection)
	if model != null:
		model.detach()


# Only a screen that can be seen hears the hub.
func _listen() -> void:
	if is_visible_in_tree():
		model.attach()
	else:
		model.detach()


func handle(event: InputEvent) -> void:
	model.handle(hub.pads.filter(event))
	_update_style()


# One physics tick: the capture timeout and the test panel.
func tick() -> void:
	var before: String = model.message
	model.tick()
	view.panel.show_lit(lights.update(hub, model.player, model.layout))
	view.check.update(hub, model.player)
	if model.message != before:
		view.refresh()


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion:
		# Marked first: closing takes the screen out of the tree, and the press
		# that closed it must not go on to open it again.
		get_viewport().set_input_as_handled()
		handle(event)


func _physics_process(_delta: float) -> void:
	if is_visible_in_tree():
		tick()


func _notification(what: int) -> void:
	if model == null:
		return
	if what == NOTIFICATION_VISIBILITY_CHANGED:
		_listen()
		view.refresh()
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		model.set_focus(what == NOTIFICATION_APPLICATION_FOCUS_IN)
		view.refresh()


func _on_connection(device: int, connected: bool) -> void:
	model.connection_changed(device, connected)
	_update_style()


# Names buttons after the controller the shown player holds, or the first one.
func _update_style() -> void:
	var device: int = hub.router.devices[model.player]
	if device < 0:
		var pads: Array[int] = Input.get_connected_joypads()
		device = pads[0] if not pads.is_empty() else -1
	model.pad_style = Labels.style_for(Input.get_joy_name(device)) if device >= 0 else "xbox"
	view.refresh()


func _on_closed() -> void:
	model.detach()
	closed.emit()
	if is_inside_tree() and get_tree().current_scene == self:
		get_tree().quit()
