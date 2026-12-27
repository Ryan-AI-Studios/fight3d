# The effects test scene. Keys play each effect on two stand-in fighters; the
# same actions drive the picture and timing scripts.
extends Node3D

const Look := preload("res://view/effects/look.gd")
const Effects := preload("res://view/effects/effects.gd")
const ArenaMood := preload("res://view/effects/arena_mood.gd")
const LabFighter := preload("res://view/effects/lab_fighter.gd")
const LabActions := preload("res://view/effects/lab_actions.gd")
const FightCamera := preload("res://view/fight_camera.gd")

const HELP: String = "1 swing  2 light  3 heavy  4 block  5 counter  6 deflect  7 launch  8 knockdown  9 land\n" \
		+ "0 charge  Q projectile  W beam  E aura  R ultimate  T worst moment\n" \
		+ "S style  Z/X/C quality  F reduced flash  G glow  P slow motion  Space clear"
const KEYS: Dictionary = {KEY_1: "swing", KEY_2: "light", KEY_3: "heavy", KEY_4: "block",
		KEY_5: "counter", KEY_6: "deflect", KEY_7: "launch", KEY_8: "knockdown", KEY_9: "land",
		KEY_0: "charge", KEY_Q: "projectile", KEY_W: "beam", KEY_E: "aura", KEY_R: "ultimate",
		KEY_T: "worst"}

## Set false to step the scene by hand.
var automatic: bool = true
var effects: Effects
var arena: ArenaMood
var actions: LabActions
var fighters: Array[LabFighter] = []
var camera: Camera3D
var style: int = 0
var _label: Label
var _slow: bool = false
var _times := PackedFloat32Array()
var _time_at: int = 0
var _until_text: float = 0.0


func _ready() -> void:
	arena = ArenaMood.new()
	add_child(arena)
	arena.build()
	camera = FightCamera.new()
	add_child(camera)
	effects = Effects.new()
	effects.automatic = false
	add_child(effects)
	for i: int in 2:
		var fighter := LabFighter.new()
		add_child(fighter)
		fighter.build(1.75 if i == 0 else 1.55, i == 1)
		fighter.position = Vector3(-1.0 if i == 0 else 1.0, 0.0, 0.0)
		fighter.rotation.y = 0.0 if i == 0 else PI
		effects.attach_blade(i, fighter.blade_inner, fighter.blade_outer)
		fighters.append(fighter)
	actions = LabActions.new(effects, fighters)
	set_style(0)
	var layer := CanvasLayer.new()
	add_child(layer)
	_label = Label.new()
	_label.position = Vector2(20.0, 16.0)
	_label.add_theme_constant_override("outline_size", 6)
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	layer.add_child(_label)
	_times.resize(120)
	frame_camera()
	await _warm_up()
	print("Effects lab ready")


## Draws one of everything behind a dark frame, so no shader or buffer is first
## used in the middle of a fight.
func _warm_up() -> void:
	var was: bool = automatic
	automatic = false
	var cover := ColorRect.new()
	cover.color = Color.BLACK
	cover.set_anchors_preset(Control.PRESET_FULL_RECT)
	_label.get_parent().add_child(cover)
	for round_style: int in 3:
		set_style(round_style)
		for action: String in LabActions.EVERYTHING:
			actions.run(action)
		for i: int in 3:
			step(0.12)
			await get_tree().process_frame
	clear()
	set_style(0)
	cover.queue_free()
	automatic = was


func frame_camera() -> void:
	camera.call("place", fighters[0].position, fighters[1].position, 0.0,
			get_viewport().get_visible_rect().size)
	var shake: Vector2 = effects.shake_offset()
	camera.position += camera.basis.x * shake.x + camera.basis.y * shake.y


func set_style(value: int) -> void:
	style = posmod(value, 3)
	for i: int in 2:
		# The two fighters wear different styles, to judge any pairing.
		var own: int = (style + i) % 3
		fighters[i].dress(own, Look.SIGNATURES[own])
	actions.styles = [style, (style + 1) % 3]


func set_quality(level: int) -> void:
	effects.set_quality(level)
	arena.set_quality(effects.quality)


func clear() -> void:
	actions.reset()
	effects.clear()


func step(delta: float) -> void:
	actions.advance(delta)
	effects.advance(delta)
	frame_camera()


func _process(delta: float) -> void:
	if not automatic:
		return
	step(delta * (0.15 if _slow else 1.0))
	_times[_time_at] = delta * 1000.0
	_time_at = (_time_at + 1) % _times.size()
	_until_text -= delta
	if _until_text <= 0.0:
		_until_text = 0.25
		_show_text()


func _show_text() -> void:
	var total: float = 0.0
	var worst: float = 0.0
	for time: float in _times:
		total += time
		worst = maxf(worst, time)
	_label.text = "%s\nframe %.1f ms average, %.1f worst of last %d    style %s    quality %s    reduced flash %s\n%s" % [
			HELP, total / _times.size(), worst, _times.size(), Look.STYLE_NAMES[style],
			["low", "medium", "high"][effects.quality], "on" if effects.reduced_flash else "off",
			RenderingServer.get_video_adapter_name()]


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if not key.pressed or key.echo:
		return
	if KEYS.has(key.physical_keycode):
		actions.run(KEYS[key.physical_keycode])
		return
	match key.physical_keycode:
		KEY_S:
			clear()
			set_style(style + 1)
		KEY_Z, KEY_X, KEY_C:
			set_quality([KEY_Z, KEY_X, KEY_C].find(key.physical_keycode))
		KEY_F:
			effects.set_reduced_flash(not effects.reduced_flash)
		KEY_G:
			arena.environment.glow_enabled = not arena.environment.glow_enabled
		KEY_P:
			_slow = not _slow
		KEY_SPACE:
			clear()
