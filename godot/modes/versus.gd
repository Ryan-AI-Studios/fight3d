# Two players on one machine: reads both controllers, steps the session and
# hands states to the view. Escape or Start opens the controls screen.
extends Node3D

const Loader := preload("res://data/loader.gd")
const Session := preload("res://session/session.gd")
const MatchView := preload("res://view/match_view.gd")
const Advantage := preload("res://view/advantage.gd")
const Hud := preload("res://ui/fight_hud.gd")
const HubNode := preload("res://input/hub_node.gd")
const Hub := preload("res://input/hub.gd")
const Intent := preload("res://sim/intent.gd")
const InputWord := preload("res://sim/input_word.gd")

const CONTROLS: PackedScene = preload("res://ui/controls_screen.tscn")
const ControlsScreen := preload("res://ui/controls_screen.gd")
const HELP: String = "Esc or Start: controls     F1: hitboxes and advantage"

## Given a player, returns an input word. Set for scripted runs; otherwise the
## players' own devices are read.
var input_source: Callable
var session: Session
var controls: ControlsScreen
var hub_node: HubNode
var view: MatchView
var hud: Hud
var advantage := Advantage.new()
var _older: Dictionary
var _controls_layer: CanvasLayer
## Attack buttons per player that are ignored until let go, so that the press
## which closed the controls does not also attack.
var _swallowed: Array[int] = [0, 0]


func _ready() -> void:
	var loaded: Dictionary = Loader.load_rules()
	if loaded.error != "":
		push_error(loaded.error)
		_fail(loaded.error)
		return
	session = Session.new(loaded.rules)
	_older = session.state.duplicate(true)
	view = MatchView.new()
	add_child(view)
	view.build(loaded.rules)
	hud = Hud.new()
	add_child(hud)
	hud.build(int(loaded.rules.movement.max_health),
			[loaded.rules.fighters[0].name, loaded.rules.fighters[1].name], MatchView.COLORS)
	hub_node = HubNode.new()
	hub_node.hub = Hub.new()
	add_child(hub_node)
	hub_node.hub.router.joined.connect(_on_joined)
	hub_node.hub.joining = true
	# The verifier requires this line, so a scene that fails to load is noticed.
	print("Main scene ready")


func _exit_tree() -> void:
	if hub_node != null and hub_node.hub.router.joined.is_connected(_on_joined):
		hub_node.hub.router.joined.disconnect(_on_joined)


func _on_joined(_slot: int, _device: int) -> void:
	var devices: Array[int] = hub_node.hub.router.devices
	if controls == null and not devices.has(hub_node.hub.router.NONE):
		hub_node.hub.joining = false


func _physics_process(_delta: float) -> void:
	# The match waits behind the controls screen, and for a lost controller.
	if session == null or controls != null or hub_node.hub.router.lost.has(true):
		return
	step(_words())


## Plays one tick with a word for each player.
func step(words: Array) -> void:
	_older = session.state.duplicate(true)
	session.advance(words)
	# Effects and sounds will follow these events.
	advantage.observe(session.take_confirmed(), session.state)
	hud.update(session.state)


func _words() -> Array:
	if input_source.is_valid():
		return [input_source.call(0), input_source.call(1)]
	var state: Dictionary = session.state
	var toward_right: Array[bool] = []
	for i: int in 2:
		toward_right.append(Intent.side_of(state.fighters[i], state.fighters[1 - i], state.view) > 0)
	var words: Array[int] = hub_node.hub.sample(toward_right)
	for i: int in 2:
		_swallowed[i] &= words[i]
		words[i] &= ~_swallowed[i]
	return words


func _process(_delta: float) -> void:
	if view == null:
		return
	view.draw_between(_older, session.state, Engine.get_physics_interpolation_fraction())
	var hub_router: Object = hub_node.hub.router
	var notice: String = ""
	if hub_router.lost.has(true):
		notice = "A controller was lost. Press any button to rejoin."
	elif hub_router.devices.has(hub_router.NONE):
		notice = "Press any button on each player's controller or keyboard to join."
	hud.set_lines(HELP, notice, advantage.text if view.debug.visible else "")


func _unhandled_input(event: InputEvent) -> void:
	if view == null or controls != null:
		return
	var key := event as InputEventKey
	var button := event as InputEventJoypadButton
	if key != null and key.pressed and not key.echo:
		if key.physical_keycode == KEY_F1:
			view.debug.visible = not view.debug.visible
		elif key.physical_keycode == KEY_ESCAPE:
			open_controls()
	elif button != null and button.pressed and button.button_index == JOY_BUTTON_START:
		open_controls()


func open_controls() -> void:
	if controls != null or session == null:
		return
	# The screen feeds the hub itself while it is open.
	hub_node.set_process_input(false)
	hub_node.hub.joining = false
	_controls_layer = CanvasLayer.new()
	_controls_layer.layer = 2
	add_child(_controls_layer)
	controls = CONTROLS.instantiate() as ControlsScreen
	controls.setup(hub_node.hub)
	controls.closed.connect(close_controls)
	_controls_layer.add_child(controls)


func close_controls() -> void:
	if controls == null:
		return
	_controls_layer.queue_free()
	controls = null
	var buttons: int = 0
	for bit: int in InputWord.BUTTONS:
		buttons |= bit
	_swallowed = [buttons, buttons]
	hub_node.set_process_input(true)
	var router: Object = hub_node.hub.router
	hub_node.hub.joining = router.devices.has(router.NONE)


func _fail(message: String) -> void:
	var layer := CanvasLayer.new()
	var label := Label.new()
	label.text = message
	label.set_anchors_preset(Control.PRESET_FULL_RECT)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	layer.add_child(label)
	add_child(layer)
	set_physics_process(false)
