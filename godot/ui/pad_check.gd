# The controller check: what one controller is, how it reaches the game, and
# what the game hears from each trigger, stick and button.
extends VBoxContainer

const Hub := preload("res://input/hub.gd")
const Labels := preload("res://input/labels.gd")
const Styles := preload("res://ui/styles.gd")

const WIDTH: float = 380.0
const SMALL: int = 20
## Buttons from this one up are on few controllers, so each is shown only once
## it has been pressed.
const RARE_FROM: int = 15
const STICKS: Array = [[JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y], [JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y]]

var _shown_device: int = -1
var device_name: Label
var route: Label
var id_line: Label
var bars: Array[ProgressBar] = []
var trigger_texts: Array[Label] = []
var stick_texts: Array[Label] = []
var lamps: Dictionary = {} # button number -> Label
var _dots: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO]
var _pads: Array[Control] = []
var _style: String = ""


func build() -> void:
	custom_minimum_size.x = WIDTH
	add_theme_constant_override("separation", 8)
	_text(self, "Controller check", Styles.FONT_SIZE)
	device_name = _text(self, "", SMALL)
	route = _text(self, "", SMALL)
	id_line = _text(self, "", 16)
	id_line.add_theme_color_override("font_color", Styles.DIM)
	for i: int in 2:
		trigger_texts.append(_text(self, "", SMALL))
		var bar := ProgressBar.new()
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(WIDTH, 16)
		bar.add_theme_stylebox_override("background", Styles.box(Styles.PLAIN))
		bar.add_theme_stylebox_override("fill", Styles.box(Styles.LIT))
		add_child(bar)
		bars.append(bar)
	var sticks := HBoxContainer.new()
	sticks.add_theme_constant_override("separation", 20)
	add_child(sticks)
	for i: int in 2:
		var column := VBoxContainer.new()
		sticks.add_child(column)
		var square := Control.new()
		square.custom_minimum_size = Vector2(120, 120)
		square.draw.connect(_draw_stick.bind(square, i))
		column.add_child(square)
		_pads.append(square)
		stick_texts.append(_text(column, "", 16))
		stick_texts[i].autowrap_mode = TextServer.AUTOWRAP_OFF
		stick_texts[i].custom_minimum_size.x = 180
	var grid := GridContainer.new()
	grid.name = "Buttons"
	grid.columns = 4
	add_child(grid)
	for number: int in JOY_BUTTON_SDL_MAX:
		var lamp := _text(grid, "", SMALL)
		lamp.autowrap_mode = TextServer.AUTOWRAP_OFF
		lamp.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lamp.custom_minimum_size.x = 92
		lamp.visible = number < RARE_FROM
		lamps[number] = lamp


func _text(parent: Control, text: String, size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = WIDTH if parent == self else 0.0
	parent.add_child(label)
	return label


# The player's own controller, else the one last used, else the first one.
static func shown_device(hub: Hub, player: int) -> int:
	if hub.router.devices[player] >= 0:
		return hub.router.devices[player]
	if hub.pads.last_used >= 0:
		return hub.pads.last_used
	var connected: Array[int] = Input.get_connected_joypads()
	return connected[0] if not connected.is_empty() else -1


# Once per tick.
func update(hub: Hub, player: int) -> void:
	var device: int = shown_device(hub, player)
	var found: bool = device >= 0
	var name: String = hub.pads.name_of.call(device) if found else ""
	device_name.text = "%s (controller %d)" % [name, device + 1] if found else "No controller found."
	route.text = hub.pads.route(device) if found else ""
	id_line.text = "ID %s" % hub.pads.id_of.call(device) if found else ""
	var style: String = Labels.style_for(name)
	if style != _style:
		_style = style
		for number: int in lamps:
			(lamps[number] as Label).text = Labels.text("btn:%d" % number, style)
	for i: int in 2:
		var axis: int = JOY_AXIS_TRIGGER_LEFT + i
		var used: float = hub.sampler.axis(device, axis)
		var raw: Variant = hub.pads.raw_trigger(device, axis)
		bars[i].value = used * 100.0
		bars[i].visible = found
		trigger_texts[i].visible = found
		var title: String = Labels.text("trig:%d" % axis, style)
		trigger_texts[i].text = "%s: no reading yet. Squeeze it once." % title if raw == null \
				else "%s: game reads %d%%, system sends %d%%" % [title, roundi(used * 100.0),
				roundi(float(raw) * 100.0)]
	for i: int in 2:
		_dots[i] = Vector2(hub.sampler.axis(device, STICKS[i][0]), hub.sampler.axis(device, STICKS[i][1]))
		stick_texts[i].text = "%s x %d  y %d" % [["Left", "Right"][i], roundi(_dots[i].x * 100.0),
				roundi(_dots[i].y * 100.0)]
		_pads[i].queue_redraw()
	# The rare lamps one controller lit up are not another's.
	if device != _shown_device:
		_shown_device = device
		for number: int in lamps:
			(lamps[number] as Label).visible = number < RARE_FROM
	for number: int in lamps:
		var lit: bool = hub.sampler.is_down(device, "btn:%d" % number)
		var lamp: Label = lamps[number]
		lamp.visible = lamp.visible or lit
		lamp.set_meta("lit", lit)
		lamp.add_theme_color_override("font_color", Styles.BACKGROUND if lit else Styles.DIM)
		lamp.add_theme_stylebox_override("normal", Styles.box(Styles.LIT if lit else Styles.PLAIN))


func _draw_stick(square: Control, stick: int) -> void:
	var middle: Vector2 = square.size / 2.0
	var radius: float = minf(middle.x, middle.y) - 8.0
	square.draw_circle(middle, radius, Styles.PLAIN)
	square.draw_circle(middle + _dots[stick].limit_length(1.0) * radius, 8.0, Styles.CURSOR)
