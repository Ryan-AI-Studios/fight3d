# Short text for an input. Controller buttons are named by the pad's maker.
extends RefCounted

# Positions: bottom, right, left, top face buttons, then the shoulders and triggers.
const STYLES: Dictionary = {
	"xbox": {0: "A", 1: "B", 2: "X", 3: "Y", 4: "View", 6: "Menu", 9: "LB", 10: "RB", "lt": "LT", "rt": "RT"},
	"playstation": {0: "Cross", 1: "Circle", 2: "Square", 3: "Triangle", 4: "Create", 6: "Options",
		9: "L1", 10: "R1", "lt": "L2", "rt": "R2"},
	"nintendo": {0: "B", 1: "A", 2: "Y", 3: "X", 4: "Minus", 6: "Plus", 9: "L", 10: "R", "lt": "ZL", "rt": "ZR"},
}
const OTHER_BUTTONS: Dictionary = {7: "L3", 8: "R3", 11: "D-pad Up", 12: "D-pad Down",
	13: "D-pad Left", 14: "D-pad Right"}


static func style_for(joy_name: String) -> String:
	var name: String = joy_name.to_lower()
	for word: String in ["playstation", "dualsense", "dualshock", "ps3", "ps4", "ps5", "sony"]:
		if name.contains(word):
			return "playstation"
	for word: String in ["nintendo", "switch", "joy-con", "joycon"]:
		if name.contains(word):
			return "nintendo"
	return "xbox"


static func text(id: String, style: String) -> String:
	var parts: PackedStringArray = id.split(":")
	var names: Dictionary = STYLES[style]
	match parts[0]:
		"ls", "rs":
			return "%s %s" % [parts[0].to_upper(), parts[1].capitalize()]
		"trig":
			return names["lt" if parts[1].to_int() == JOY_AXIS_TRIGGER_LEFT else "rt"]
		"btn":
			var number: int = parts[1].to_int()
			return names.get(number, OTHER_BUTTONS.get(number, "Button %d" % number))
		"key":
			return _key_text(parts[1].to_int())
	return id


static func _key_text(code: int) -> String:
	# Show what is printed on this keyboard's key, where the system can say.
	var label: int = code
	if DisplayServer.get_name() != "headless":
		var printed: int = DisplayServer.keyboard_get_label_from_physical(code as Key)
		if printed != KEY_NONE:
			label = printed
	var name: String = OS.get_keycode_string(label as Key)
	name = name.replace("Kp ", "Num ").replace("Num Add", "Num Plus")
	if code >= KEY_LEFT and code <= KEY_DOWN:
		return name + " arrow"
	var symbols: Dictionary = {"Semicolon": ";", "Apostrophe": "'", "BracketLeft": "[", "Comma": ",",
		"Period": ".", "Slash": "/", "BracketRight": "]"}
	return symbols.get(name, name if name != "" else "Key %d" % code)


static func binding(inputs: Array, style: String) -> String:
	return " + ".join(PackedStringArray(inputs.map(
			func(id: String) -> String: return text(id, style))))
