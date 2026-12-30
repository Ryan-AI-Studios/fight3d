# A row of the move list in a player's own buttons. Toward, away, up and down are
# words, since the sides change.
extends RefCounted

const Labels := preload("res://input/labels.gd")

const BEFORE: Dictionary = {"run": "Running + ", "perch": "On the staff: ", "lying": "Lying: ",
	"grabbed": "As you are grabbed: ", "offered": "When offered, up close: "}
const HELD: String = "Hold "


## layout is one of a profile's, and style the maker's names on a controller.
static func input(row: Dictionary, layout: Dictionary, style: String) -> String:
	var either: PackedStringArray = []
	for action: String in row.either:
		either.append(button(action, layout, style))
	if not either.is_empty():
		return HELD + " or ".join(either)
	var presses: PackedStringArray = []
	for action: String in row.presses:
		presses.append(button(action, layout, style))
	var dirs: PackedStringArray = []
	for direction: String in row.dirs:
		dirs.append(direction.capitalize())
	var text: String = ", ".join(dirs)
	if not presses.is_empty():
		if text != "":
			text += " + "
		if row.timed:
			# The last is pressed as the blow before it lands.
			text += "%s, then %s as it lands" % [", ".join(presses.slice(0, -1)), presses[-1]]
		else:
			text += ", ".join(presses)
	if row.state == "air":
		return "%s, then %s" % [button("jump", layout, style), text]
	return BEFORE.get(row.state, "") + text


static func button(action: String, layout: Dictionary, style: String) -> String:
	var bindings: Array = layout.get(action, [])
	return "none" if bindings.is_empty() else Labels.binding(bindings[0], style)
