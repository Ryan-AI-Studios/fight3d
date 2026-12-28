# Widgets for the controls screen. It only shows what the model holds.
extends MarginContainer

const Actions := preload("res://input/actions.gd")
const Labels := preload("res://input/labels.gd")
const Model := preload("res://ui/controls_model.gd")
const PadCheck := preload("res://ui/pad_check.gd")
const Presets := preload("res://input/presets.gd")
const Styles := preload("res://ui/styles.gd")
const TestPanel := preload("res://ui/test_panel.gd")

const LAYOUT_TITLES: Dictionary = {"pad": "Controller", "kb_solo": "Keyboard, 1 player",
	"kb_shared": "Keyboard, 2 players"}
const FIXED: Dictionary = {"join": "Join devices", "test": "Test mode", "done": "Done",
	"menu": "Main menu"}

var model: Model
var buttons: Dictionary = {} # id -> Button
var titles: Dictionary = {} # id -> text, where a mode says a button otherwise
var bindings: Dictionary = {} # action -> Label
var title: Label
var message: Label
var dialog: PanelContainer
var shade: ColorRect # hides the list behind a warning
var dialog_text: Label
var dialog_row: HBoxContainer
var panel: TestPanel
var check: PadCheck


func build(screen_model: Model) -> void:
	model = screen_model
	theme = Styles.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		add_theme_constant_override("margin_" + side, 28)
	var page := _box(VBoxContainer.new(), self, 6)
	title = _text(page, "")
	var all: Array = model.rows()
	_button_row(page, all[0])
	_button_row(page, all[1])
	var body := _box(HBoxContainer.new(), page, 36)
	var table := _box(VBoxContainer.new(), body, 8)
	table.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for i: int in Actions.ALL.size():
		var action: String = Actions.ALL[i]
		var line := _box(HBoxContainer.new(), table, 8)
		_text(line, Actions.title(action)).custom_minimum_size.x = 170
		var shown := _text(line, "")
		shown.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		shown.clip_text = true
		shown.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		bindings[action] = shown
		for id: String in all[i + 2]:
			_button(line, id)
	panel = TestPanel.new()
	body.add_child(panel)
	panel.build()
	panel.custom_minimum_size.x = 470
	check = PadCheck.new()
	body.add_child(check)
	check.build()
	_button_row(page, all[all.size() - 1])
	message = _text(page, "")
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	message.add_theme_color_override("font_color", Styles.CURSOR)
	_build_dialog()


func _build_dialog() -> void:
	shade = ColorRect.new()
	shade.color = Color(Styles.BACKGROUND, 0.9)
	add_child(shade)
	dialog = PanelContainer.new()
	var backing := Styles.box(Styles.BACKGROUND, true)
	backing.set_content_margin_all(32)
	dialog.add_theme_stylebox_override("panel", backing)
	dialog.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	dialog.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	add_child(dialog)
	var inner := _box(VBoxContainer.new(), dialog, 24)
	dialog_text = _text(inner, "")
	dialog_row = _box(HBoxContainer.new(), inner, 12) as HBoxContainer


func _box(box: BoxContainer, parent: Control, gap: int) -> BoxContainer:
	box.add_theme_constant_override("separation", gap)
	parent.add_child(box)
	return box


func _text(parent: Control, text: String) -> Label:
	var label := Label.new()
	label.text = text
	parent.add_child(label)
	return label


func _button_row(parent: Control, ids: Array) -> void:
	var line := _box(HBoxContainer.new(), parent, 8)
	for id: String in ids:
		_button(line, id)


func _button(parent: Control, id: String) -> Button:
	var button := Button.new()
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(_on_clicked.bind(id))
	parent.add_child(button)
	buttons[id] = button
	return button


func _on_clicked(id: String) -> void:
	if model.capture == null and not model.hub.joining:
		model.activate(id)
		refresh()


func refresh() -> void:
	var profile: RefCounted = model.hub.profiles[model.player]
	var preset: String = Presets.TITLES[profile.preset]
	if profile.is_changed():
		preset += " (changed)"
	var devices: PackedStringArray = []
	for slot: int in 2:
		var device: int = model.hub.router.devices[slot]
		var held: String = "not joined"
		if device == model.hub.router.KEYBOARD:
			held = "keyboard"
		elif device >= 0:
			held = "controller %d" % (device + 1)
		devices.append("P%d %s" % [slot + 1, held])
	title.text = "Controls   |   Player %d: %s   |   %s" % [model.player + 1, preset, ",  ".join(devices)]
	message.text = model.message if model.message != "" else model.hint()
	for action: String in bindings:
		bindings[action].text = _binding_text(profile, action)
	_sync_dialog()
	var cursor: String = model.current()
	for id: String in buttons:
		_paint(id, id == cursor, preset)
	panel.source.text = "Player %d, %s" % [model.player + 1, LAYOUT_TITLES[model.layout]]


func _binding_text(profile: RefCounted, action: String) -> String:
	var parts: PackedStringArray = []
	var also: PackedStringArray = []
	for binding: Array in profile.layouts[model.layout][action]:
		parts.append(Labels.binding(binding, model.pad_style))
		for other: String in profile.conflicts(model.layout, action, binding):
			if not also.has(Actions.title(other)):
				also.append(Actions.title(other))
	var text: String = ",  ".join(parts) if not parts.is_empty() else "none"
	# Warnings go first, so a long list cannot push them out of sight.
	return text if also.is_empty() else "[also %s]  %s" % [", ".join(also), text]


func _sync_dialog() -> void:
	dialog.visible = not model.dialog.is_empty()
	shade.visible = dialog.visible
	var wanted: Array = model.dialog.get("options", [])
	var shown: Array = dialog_row.get_children().map(
			func(child: Node) -> Array: return child.get_meta("option"))
	if shown != wanted:
		for child: Node in dialog_row.get_children():
			buttons.erase((child.get_meta("option") as Array)[0])
			dialog_row.remove_child(child)
			child.queue_free() # it may be the button being clicked
		for option: Array in wanted:
			var button: Button = _button(dialog_row, option[0])
			button.text = option[1]
			button.set_meta("option", option)
	dialog_text.text = model.dialog.get("text", "")


func _paint(id: String, focused: bool, preset: String) -> void:
	var button: Button = buttons[id]
	var parts: PackedStringArray = id.split(":")
	var chosen: bool = false
	match parts[0]:
		"player":
			button.text = "Player %d" % (parts[1].to_int() + 1)
			chosen = parts[1].to_int() == model.player
		"layout":
			button.text = LAYOUT_TITLES[parts[1]]
			chosen = parts[1] == model.layout
		"preset":
			button.text = Presets.TITLES[parts[1]]
			chosen = parts[1] == model.hub.profiles[model.player].preset
		"change", "add", "clear":
			button.text = "Remove" if parts[0] == "clear" else parts[0].capitalize()
		"reset":
			button.text = "Reset to " + preset.trim_suffix(" (changed)")
		_:
			button.text = titles.get(id, FIXED.get(id, button.text))
	var style := Styles.box(Styles.CHOSEN if chosen else Styles.PLAIN, focused)
	for state: String in ["normal", "hover", "pressed"]:
		button.add_theme_stylebox_override(state, style)
	button.set_meta("focused", focused)
