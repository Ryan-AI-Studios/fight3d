# The live test panel: a cross of directions and a lamp for every other action.
extends VBoxContainer

const Actions := preload("res://input/actions.gd")
const Styles := preload("res://ui/styles.gd")

var lamps: Dictionary = {} # action -> PanelContainer
var source: Label


func build() -> void:
	add_theme_constant_override("separation", 10)
	_label("Live test")
	source = _label("")
	source.add_theme_color_override("font_color", Styles.DIM)
	source.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var cross := GridContainer.new()
	cross.columns = 3
	add_child(cross)
	for name: String in ["", "up", "", "left", "", "right", "", "down", ""]:
		if name == "":
			var gap := Control.new()
			gap.custom_minimum_size = Vector2(150, 52)
			cross.add_child(gap)
		else:
			_lamp(cross, name, 150)
	var grid := GridContainer.new()
	grid.columns = 2
	add_child(grid)
	for action: String in Actions.ALL:
		if not lamps.has(action):
			_lamp(grid, action, 228)


func _label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	add_child(label)
	return label


func _lamp(parent: Control, action: String, width: int) -> void:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(width, 52)
	var label := Label.new()
	label.text = Actions.title(action)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	panel.add_child(label)
	parent.add_child(panel)
	lamps[action] = panel
	_paint(action, false)


func _paint(action: String, on: bool) -> void:
	var panel: PanelContainer = lamps[action]
	panel.add_theme_stylebox_override("panel", Styles.box(Styles.LIT if on else Styles.PLAIN))
	(panel.get_child(0) as Label).add_theme_color_override("font_color",
			Styles.BACKGROUND if on else Styles.DIM)
	panel.set_meta("lit", on)


func show_lit(lit: Dictionary) -> void:
	for action: String in lamps:
		if (lamps[action] as PanelContainer).get_meta("lit") != lit.has(action):
			_paint(action, lit.has(action))
