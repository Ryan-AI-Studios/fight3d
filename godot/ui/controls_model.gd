# The controls screen without its widgets: what can be chosen, where the cursor
# is, and what each choice does.
extends RefCounted

const Actions := preload("res://input/actions.gd")
const Capture := preload("res://ui/capture.gd")
const Codes := preload("res://input/codes.gd")
const Hub := preload("res://input/hub.gd")
const Labels := preload("res://input/labels.gd")
const MenuInput := preload("res://ui/menu_input.gd")
const Presets := preload("res://input/presets.gd")
const Rows := preload("res://ui/controls_rows.gd")
const Words := preload("res://ui/controls_text.gd")

signal closed

var hub: Hub
var player: int = 0
var layout: String = "pad"
var row: int = 0
var col: int = 0
var message: String = ""
var testing: bool = false
var leaving: bool = false # closed to go back to the first screen
var capture: Capture
# Empty, or {"text": String, "options": [[id, label]]} plus what is waiting.
var dialog: Dictionary = {}
var menu := MenuInput.new()
# Set by the screen from the connected controller's name.
var pad_style: String = "xbox"
var _adding: bool = false
var _target: String = ""
# Where a captured input goes, fixed when listening begins.
var _target_player: int = 0
var _target_layout: String = ""
var _joined_now: bool = false


func _init(input_hub: Hub) -> void:
	hub = input_hub
	message = " ".join(hub.messages)
	attach()


# Listens to the hub. The screen calls this again if it is shown once more.
func attach() -> void:
	if not hub.router.joined.is_connected(_on_joined):
		hub.router.joined.connect(_on_joined)
		hub.router.device_lost.connect(_on_lost)


# Drops whatever was waiting: a capture, a question, joining or test mode.
func leave() -> void:
	# The prompt for what is dropped here would otherwise stay on screen.
	if capture != null or testing or hub.joining:
		message = "Nothing changed."
	capture = null
	testing = false
	hub.joining = false
	menu.held.clear()
	if not dialog.is_empty():
		_close_dialog("Nothing changed.")


# Leaves, and stops listening to the hub, so that a closed screen hears nothing.
func detach() -> void:
	leave()
	if hub.router.joined.is_connected(_on_joined):
		hub.router.joined.disconnect(_on_joined)
		hub.router.device_lost.disconnect(_on_lost)


func rows() -> Array:
	return Rows.of(dialog, hub.offers_first_screen)


func hint() -> String:
	return Words.hint(pad_style)


func current() -> String:
	var all: Array = rows()
	row = clampi(row, 0, all.size() - 1)
	return all[row][clampi(col, 0, all[row].size() - 1)]


func handle(event: InputEvent) -> void:
	if not hub.sampler.focused:
		return
	_joined_now = false
	hub.handle(event)
	var command: String = menu.read(event)
	if _joined_now:
		return # that press only joined; it chooses nothing
	if capture != null:
		_feed_capture(event)
	elif hub.joining:
		# Every other button joins, so only Start and Escape can leave.
		if command == "stop":
			hub.joining = false
			message = "Stopped waiting for players."
	elif testing:
		if command == "stop":
			testing = false
			message = "Test mode off."
	else:
		_navigate(command)


func _navigate(command: String) -> void:
	var all: Array = rows()
	row = clampi(row, 0, all.size() - 1)
	var width: int = (all[row] as Array).size()
	match command:
		"up", "down":
			# The column is remembered, so passing a short row does not lose it.
			row = posmod(row + (1 if command == "down" else -1), all.size())
		"left", "right":
			col = posmod(mini(col, width - 1) + (1 if command == "right" else -1), width)
		"accept":
			activate(current())
		"back", "stop":
			if dialog.is_empty():
				closed.emit()
			else:
				_close_dialog("Nothing changed.")


# One tick of waiting for an input.
func tick() -> void:
	if capture != null:
		capture.ticks_left -= 1
		if capture.ticks_left <= 0:
			_end_capture("No input heard. Nothing changed.")


func set_focus(value: bool) -> void:
	hub.set_focus(value)
	if not value:
		menu.held.clear() # releases are not heard while unfocused
	if not value and capture != null:
		_end_capture("The window lost focus. Nothing changed.")


func connection_changed(device: int, connected: bool) -> void:
	if not connected:
		menu.drop(device)
		if capture != null and capture.device == device:
			_end_capture("Controller disconnected. Nothing changed.")
	hub.connection_changed(device, connected)


func activate(id: String) -> void:
	var parts: PackedStringArray = id.split(":")
	match parts[0]:
		"player":
			player = parts[1].to_int()
			var joined_layout: String = hub.router.layout_for(player)
			layout = joined_layout if joined_layout != "" else layout
			message = "Editing player %d." % (player + 1)
		"layout":
			layout = parts[1]
		"preset":
			_choose_preset(parts[1])
		"reset":
			_choose_preset(hub.profiles[player].preset)
		"change", "add":
			_adding = parts[0] == "add"
			_target = parts[1]
			_target_player = player
			_target_layout = layout
			capture = Capture.new("pad" if layout == "pad" else "key", menu.held)
			var thing: String = "a controller button" if layout == "pad" else "a key"
			message = "Press %s for %s. Two together also work. %s cancels." % [thing,
					Actions.title(_target), Words.cancel_key(layout, pad_style)]
		"clear":
			_report(hub.profiles[player].remove_last(layout, parts[1]),
					"Removed the last input listed for %s." % Actions.title(parts[1]))
		"join":
			hub.router.leave_all()
			hub.joining = true
			message = ("Press any button on each player's device. A second player on the keyboard "
					+ "presses an arrow key. %s or Escape stops.") % Words.pad_name(JOY_BUTTON_START, pad_style)
		"test":
			testing = true
			message = "Test mode: buttons only light up. Press %s or Escape to leave." \
					% Words.pad_name(JOY_BUTTON_START, pad_style)
		"done", "menu":
			leaving = parts[0] == "menu"
			closed.emit()
		"move", "both":
			_resolve(parts[0] == "move")
		"replace":
			_apply_preset(dialog["preset"])
			_close_dialog(message)
		"cancel":
			_close_dialog("Nothing changed.")


func _choose_preset(name: String) -> void:
	if hub.profiles[player].is_changed():
		_open_dialog({"text": "This replaces the changes player %d made." % (player + 1),
				"preset": name, "options": [["replace", "Replace my changes"], ["cancel", "Cancel"]]})
	else:
		_apply_preset(name)


func _apply_preset(name: String) -> void:
	hub.profiles[player].use_preset(name)
	_report(PackedStringArray(), "Player %d now uses %s." % [player + 1, Presets.TITLES[name]])


func _feed_capture(event: InputEvent) -> void:
	match capture.feed(event):
		"cancel":
			_end_capture("Nothing changed.")
		"wrong":
			message = "That is the wrong kind of device for this list. %s cancels." % Words.cancel_key(layout, pad_style)
		"done":
			var binding: Array = Array(capture.inputs)
			capture = null
			var others: PackedStringArray = hub.profiles[_target_player].conflicts(_target_layout, _target, binding)
			if others.is_empty():
				_assign(binding, false)
				return
			var names: String = ", ".join(PackedStringArray(Array(others).map(Actions.title)))
			_open_dialog({"binding": binding, "text": "%s is already used by %s."
					% [Labels.binding(binding, pad_style), names],
					"options": [["move", "Move it to " + Actions.title(_target)],
					["both", "One press does both"], ["cancel", "Cancel"]]})


func _end_capture(text: String) -> void:
	capture = null
	message = text


func _resolve(take: bool) -> void:
	var binding: Array = dialog["binding"]
	dialog = {}
	_assign(binding, take)


func _assign(binding: Array, take: bool) -> void:
	player = _target_player
	layout = _target_layout
	var missing: PackedStringArray = hub.profiles[player].assign(layout, _target, binding,
			not _adding, take)
	_report(missing, "%s is now %s." % [Actions.title(_target), Labels.binding(binding, pad_style)])
	_point_at(("add:" if _adding else "change:") + _target)


# Saves after a change, or explains why it was refused.
func _report(missing: PackedStringArray, success: String) -> void:
	if not missing.is_empty():
		var names: String = ", ".join(PackedStringArray(Array(missing).map(Actions.title)))
		message = "Not allowed: %s would have no input left." % names
	elif hub.save(player):
		message = success + " Saved."
	else:
		message = success + " It could not be saved."


func _open_dialog(content: Dictionary) -> void:
	content["return"] = current()
	dialog = content
	message = "%s, Backspace or Cancel changes nothing." % Words.pad_name(MenuInput.back_button(pad_style), pad_style)
	row = 0
	col = content["options"].size() - 1


func _close_dialog(text: String) -> void:
	var back: String = dialog.get("return", "")
	dialog = {}
	message = text
	_point_at(back)


func _point_at(id: String) -> void:
	var all: Array = rows()
	for r: int in all.size():
		var c: int = (all[r] as Array).find(id)
		if c != -1:
			row = r
			col = c


func _on_joined(slot: int, device: int) -> void:
	_joined_now = true
	var who: String = "keyboard" if device == hub.router.KEYBOARD else "controller %d" % (device + 1)
	message = "Player %d joined with the %s." % [slot + 1, who]
	if hub.router.devices[0] != hub.router.NONE and hub.router.devices[1] != hub.router.NONE:
		hub.joining = false
	# Only the shown player's own join changes the list, and never mid-choice.
	if slot == player and capture == null and dialog.is_empty():
		layout = hub.router.layout_for(player)


func _on_lost(slot: int) -> void:
	message = "Player %d's controller disconnected. Press a button on it, or Enter for the keyboard." % (slot + 1)
