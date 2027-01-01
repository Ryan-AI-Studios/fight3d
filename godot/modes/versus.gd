# Two players on one machine: reads both controllers, steps the session and
# hands states to the view. Escape or Start opens the controls screen.
extends Node3D

const Loader := preload("res://data/loader.gd")
const Session := preload("res://session/session.gd")
const Match := preload("res://sim/match.gd")
const MatchView := preload("res://view/match_view.gd")
const MatchEffects := preload("res://view/match_effects.gd")
const MatchSounds := preload("res://view/sound/match_sounds.gd")
const Rumble := preload("res://view/rumble.gd")
const BlowStage := preload("res://view/stage/blow_stage.gd")
const Advantage := preload("res://view/advantage.gd")
const Units := preload("res://view/units.gd")
const Picture := preload("res://view/picture.gd")
const Bodies := preload("res://view/bodies.gd")
const Hud := preload("res://ui/fight_hud.gd")
const PauseOverlay := preload("res://ui/pause_overlay.gd")
const HubNode := preload("res://input/hub_node.gd")
const Hub := preload("res://input/hub.gd")
const Intent := preload("res://sim/intent.gd")
const InputWord := preload("res://sim/input_word.gd")

const CONTROLS: PackedScene = preload("res://ui/controls_screen.tscn")
const ControlsScreen := preload("res://ui/controls_screen.gd")
const HELP: String = "Esc or Start: menu   F1: hitboxes and advantage   F3: effect quality   F4: reduced flash"

## Given a player, returns an input word. Set for scripted runs; otherwise the
## players' own devices are read.
var input_source: Callable
var session: Session
## The names of the two fighters, as the data files have them. Set before the
## scene is added.
var fighters: Array[String] = ["itsuki", "itsuki"]
var controls: ControlsScreen
var hub_node: HubNode
var view: MatchView
var effects: MatchEffects
var sounds: MatchSounds
var rumble: Rumble
var stage: BlowStage
var hud: Hud
var pause: PauseOverlay
var advantage := Advantage.new()
## F3 and F4 as chosen before; kept nowhere unless the first screen gives its own.
var picture := Picture.new()
var _older: Dictionary
var _controls_layer: CanvasLayer
## Attack buttons per player that are ignored until let go, so that the press
## which joined or closed the controls does not also attack.
var _swallowed: Array[int] = [0, 0]


func _ready() -> void:
	var loaded: Dictionary = Loader.load_rules(fighters)
	if loaded.error != "":
		push_error(loaded.error)
		_fail(loaded.error)
		return
	loaded.rules = _match_rules(loaded.rules)
	session = Session.new(loaded.rules, _start_state(loaded.rules))
	_older = session.state.duplicate(true)
	view = MatchView.new()
	add_child(view)
	view.build(loaded.rules)
	effects = MatchEffects.new()
	add_child(effects)
	effects.build(view)
	view.final.effects = effects.effects
	# In the view's own space, where the fighters are.
	stage = BlowStage.new()
	view.add_child(stage)
	view.final.effects.hits.puffs = stage.puff
	effects.warm_up(_uncovered)
	if not effects.warming:
		picture.apply(effects)
	# Behind the same cover.
	stage.warm_up()
	sounds = MatchSounds.new()
	add_child(sounds)
	for i: int in 2:
		effects.landings.crumples[i] = view.crumples(i)
		sounds.landings.crumples[i] = view.crumples(i)
	hud = Hud.new()
	add_child(hud)
	hud.build([loaded.rules.fighters[0].health, loaded.rules.fighters[1].health],
			[loaded.rules.fighters[0].name, loaded.rules.fighters[1].name],
			[Bodies.shade(loaded.rules.fighters[0].name, 0),
			Bodies.shade(loaded.rules.fighters[1].name, 1)])
	# A bar that fills with nothing to spend it on would offer what is not there.
	for i: int in 2:
		if not loaded.rules.fighters[i].moves.values().any(func(move: Dictionary) -> bool:
				return int(move.energy) != 0 or int(move.ultimate) != 0):
			hud.hide_energy(i)
	hub_node = HubNode.new()
	hub_node.hub = Hub.new()
	add_child(hub_node)
	hub_node.hub.router.joined.connect(_on_joined)
	rumble = Rumble.new()
	rumble.devices = func() -> Array: return hub_node.hub.router.devices
	add_child(rumble)
	pause = PauseOverlay.new()
	add_child(pause)
	pause.watch(hub_node.hub)
	hub_node.hub.joining = true
	# The verifier requires this line, so a scene that fails to load is noticed.
	print("Main scene ready")


# Clears what loading drew on the floor and fills in the bars and the round
# text: no tick has run yet when the cover goes.
func _uncovered() -> void:
	picture.apply(effects)
	stage.clear()
	hud.update(session.state)


# A mode's own settings, made before anything is built from the rules.
func _match_rules(rules: Dictionary) -> Dictionary:
	return rules


func _start_state(rules: Dictionary) -> Dictionary:
	return Match.opening_state(rules)


func _exit_tree() -> void:
	if hub_node != null and hub_node.hub.router.joined.is_connected(_on_joined):
		hub_node.hub.router.joined.disconnect(_on_joined)


func _on_joined(slot: int, _device: int) -> void:
	# Taken now, so that an attack pressed before the next tick is not lost too.
	_swallowed[slot] = hub_node.hub.peek_buttons(slot) & _attack_buttons()
	var devices: Array[int] = hub_node.hub.router.devices
	if controls == null and not devices.has(hub_node.hub.router.NONE):
		hub_node.hub.joining = false


func _physics_process(_delta: float) -> void:
	if not _is_waiting():
		step(_words())
	elif session != null and controls == null:
		pause.tick()
		hub_node.hub.sample() # what is pressed and let go while waiting is dropped


# How far the picture is from the older state to the newest.
func _blend() -> float:
	return Engine.get_physics_interpolation_fraction()


# The match waits behind the controls screen, for a lost controller, and for a
# moment after its player is back.
func _is_waiting() -> bool:
	return session == null or effects.warming or controls != null or pause.waiting()


## Plays one tick with a word for each player.
func step(words: Array) -> void:
	_older = session.state.duplicate(true)
	session.advance(words)
	view.observe(session.state)
	var events: Array = session.take_confirmed()
	advantage.observe(events, session.state, session.rules)
	stage.turn(session.state)
	effects.observe(events, session.state, session.rules)
	sounds.observe(events, session.state, session.rules)
	rumble.feel(sounds.weight.blows)
	stage.feel(sounds.weight.blows, session.state, [view.model(0), view.model(1)])
	hud.update(session.state, events)
	_observed(events, words)


# A mode that follows what happens reads it here.
func _observed(_events: Array, _words_of_tick: Array) -> void:
	pass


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


func _process(delta: float) -> void:
	if view == null:
		return
	# While waiting no newer state is coming, so the latest one is held.
	view.draw_between(_older, session.state, 1.0 if _is_waiting() else _blend())
	effects.frame(delta, _is_waiting(), session.state, session.rules)
	sounds.frame(_is_waiting(), get_viewport().get_camera_3d())
	rumble.frame(delta, _is_waiting())
	frame_stage(_is_waiting())
	var hub_router: Object = hub_node.hub.router
	var notice: String = ""
	pause.refresh(controls != null)
	if not pause.waiting() and hub_router.devices.has(hub_router.NONE):
		# What became of saved controls is said here too, before anyone plays.
		var lines: PackedStringArray = hub_node.hub.messages.duplicate()
		lines.append("Press any button on each player's controller or keyboard to join.")
		notice = "\n".join(lines)
	hud.set_lines(_keys() + "     Jump: " + hub_node.hub.jump_keys(), notice, advantage.text if view.debug.visible else "")


## The camera's and the stage's answer to a blow. Last in a frame: the view has
## placed the camera and the effects have shaken it. waiting holds the camera.
func frame_stage(waiting: bool) -> void:
	var fighters: Array = session.state.fighters
	var mid: Vector3 = (Units.point(fighters[0].x, 0, fighters[0].z)
			+ Units.point(fighters[1].x, 0, fighters[1].z)) * 0.5 + Vector3.UP * 0.95
	stage.frame(null if waiting else get_viewport().get_camera_3d(), session.state,
			effects.effects.shake_offset(), mid, effects.effects.reduced_flash)


func _keys() -> String:
	return HELP + (" (on)" if effects.effects.reduced_flash else " (off)")


func _unhandled_input(event: InputEvent) -> void:
	if view != null:
		picture.heard(event, effects)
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


## What Escape or Start opens. A mode with a menu of its own shows that first.
func open_controls() -> void:
	show_controls()


func show_controls() -> void:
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
	# Out of the tree now, not at the end of the frame: a screen that leaves the
	# tree stops joining, which must not undo what is set here.
	remove_child(_controls_layer)
	_controls_layer.queue_free()
	controls = null
	hub_node.set_process_input(true)
	var hub: Hub = hub_node.hub
	hub.joining = hub.router.devices.has(hub.router.NONE)
	# The first read drops what was pressed and let go in the menu, so the
	# second holds only what is down now.
	hub.sample()
	var held: Array[int] = hub.sample()
	for i: int in 2:
		_swallowed[i] = held[i] & _attack_buttons()


# Jump among them: a press that only joins or closes a screen does nothing else.
static func _attack_buttons() -> int:
	var buttons: int = InputWord.JUMP
	for bit: int in InputWord.BUTTONS:
		buttons |= bit
	return buttons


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
