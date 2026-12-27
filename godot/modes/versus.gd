# Two players on one machine: steps the session and hands states to the view.
extends Node3D

const Loader := preload("res://data/loader.gd")
const Session := preload("res://session/session.gd")
const MatchView := preload("res://view/match_view.gd")
const TempKeys := preload("res://modes/temp_keys.gd")

## Returns the input word for a player. Replaceable for scripted runs.
var input_source: Callable = TempKeys.word
var session: Session
var _view: MatchView
var _older: Dictionary
var _clock: Label


func _ready() -> void:
	var loaded: Dictionary = Loader.load_rules()
	if loaded.error != "":
		push_error(loaded.error)
		_label(loaded.error, 40.0)
		set_physics_process(false)
		set_process(false)
		return
	session = Session.new(loaded.rules)
	_older = session.state.duplicate(true)
	_view = MatchView.new()
	add_child(_view)
	_view.build(loaded.rules)
	_clock = _label("", 30.0)
	_label(TempKeys.HELP, 1020.0)
	# The verifier requires this line, so a scene that fails to load is noticed.
	print("Main scene ready")


func _physics_process(_delta: float) -> void:
	_older = session.state.duplicate(true)
	session.advance([input_source.call(0), input_source.call(1)])
	# Nothing listens to events until effects and sound exist.
	session.take_confirmed()


func _process(_delta: float) -> void:
	_view.draw_between(_older, session.state, Engine.get_physics_interpolation_fraction())
	_clock.text = str(ceili(float(session.state.clock) / 60.0))


func _unhandled_input(event: InputEvent) -> void:
	if _view == null:
		return
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.physical_keycode == KEY_F1:
		_view.debug.visible = not _view.debug.visible


func _label(text: String, top: float) -> Label:
	var layer := CanvasLayer.new()
	var label := Label.new()
	label.text = text
	label.set_anchors_preset(Control.PRESET_TOP_WIDE)
	label.offset_top = top
	label.offset_bottom = top + 40.0
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 32)
	layer.add_child(label)
	add_child(layer)
	return label
