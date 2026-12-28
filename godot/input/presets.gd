# The four presets. Each names positions on a controller, and every keyboard
# layout puts keys in those same positions.
extends RefCounted

const Codes := preload("res://input/codes.gd")

const NAMES: PackedStringArray = ["standard", "weapon", "classic3d", "arcade"]
const TITLES: Dictionary = {"standard": "Standard", "weapon": "Classic Weapon Fighter",
	"classic3d": "Classic 3D Fighter", "arcade": "Arcade Stick"}
const LAYOUTS: PackedStringArray = ["pad", "kb_solo", "kb_shared"]

const TABLE: Dictionary = {
	"standard": {"horizontal": ["x"], "vertical": ["y"], "kick": ["b"], "energy": ["rb"],
		"guard": ["rt"], "throw": ["lt"], "ultimate": ["lb"], "jump": ["a"]},
	"weapon": {"guard": ["a"], "horizontal": ["x"], "vertical": ["y"], "kick": ["b"],
		"throw": ["rb"], "energy": ["rt"], "ultimate": ["lt"], "jump": ["lb"]},
	"classic3d": {"horizontal": ["x"], "vertical": ["y"], "kick": ["a"], "energy": ["b"],
		"guard": ["rb"], "throw": ["lb"], "ultimate": ["rt"], "jump": ["lt"]},
	# Top row of a stick: x y rb lb. Bottom row: a b rt lt.
	"arcade": {"horizontal": ["x"], "vertical": ["y"], "kick": ["rb"], "energy": ["lb"],
		"guard": ["a"], "throw": ["b"], "ultimate": ["rt"], "jump": ["lt"]},
}
# Where a preset differed before Jump had a button.
const BEFORE_JUMP: Dictionary = {"standard": {"energy": ["a"], "ultimate": ["lb", "rb"]}}

const PAD: Dictionary = {"a": "btn:0", "b": "btn:1", "x": "btn:2", "y": "btn:3",
	"lb": "btn:9", "rb": "btn:10", "lt": "trig:4", "rt": "trig:5"}
const PAD_DPAD: Dictionary = {"up": 11, "down": 12, "left": 13, "right": 14}

const WASD: Dictionary = {"up": [KEY_W], "down": [KEY_S], "left": [KEY_A], "right": [KEY_D]}
const ARROWS: Dictionary = {"up": [KEY_UP], "down": [KEY_DOWN], "left": [KEY_LEFT], "right": [KEY_RIGHT]}
# One player: left hand moves, right hand has two rows of four.
const SOLO: Dictionary = {"x": [KEY_U], "y": [KEY_I], "rb": [KEY_O], "lb": [KEY_P],
	"a": [KEY_J], "b": [KEY_K], "rt": [KEY_L], "lt": [KEY_SEMICOLON]}
# Two players: player 1 keeps to the left half.
const SHARED_LEFT: Dictionary = {"x": [KEY_R], "y": [KEY_T], "rb": [KEY_Y], "lb": [KEY_U],
	"a": [KEY_F], "b": [KEY_G], "rt": [KEY_H], "lt": [KEY_J]}
# Player 2 has the number pad, with letter keys for keyboards without one.
const SHARED_RIGHT: Dictionary = {"x": [KEY_KP_4, KEY_I], "y": [KEY_KP_5, KEY_O],
	"rb": [KEY_KP_6, KEY_P], "lb": [KEY_KP_ADD, KEY_BRACKETLEFT], "a": [KEY_KP_1, KEY_K],
	"b": [KEY_KP_2, KEY_L], "rt": [KEY_KP_3, KEY_SEMICOLON], "lt": [KEY_KP_ENTER, KEY_APOSTROPHE]}


static func build(preset: String, slot: int) -> Dictionary:
	var layouts: Dictionary = _build(TABLE[preset], slot)
	# One player has the whole keyboard, so Space jumps too.
	(layouts.kb_solo.jump as Array).append([Codes.key(KEY_SPACE)])
	return layouts


## The preset as it was before there was a Jump to bind.
static func build_before_jump(preset: String, slot: int) -> Dictionary:
	var table: Dictionary = (TABLE[preset] as Dictionary).duplicate()
	table.erase("jump")
	table.merge(BEFORE_JUMP.get(preset, {}), true)
	return _build(table, slot)


static func _build(table: Dictionary, slot: int) -> Dictionary:
	var right: bool = slot == 1
	return {
		"pad": _layout(table, _pad_positions(), _pad_directions()),
		"kb_solo": _layout(table, _key_positions(SOLO), _key_directions(WASD)),
		"kb_shared": _layout(table, _key_positions(SHARED_RIGHT if right else SHARED_LEFT),
				_key_directions(ARROWS if right else WASD)),
	}


# positions: button name -> ids, any one of which presses it.
static func _layout(table: Dictionary, positions: Dictionary, directions: Dictionary) -> Dictionary:
	var layout: Dictionary = directions
	for action: String in table:
		var names: Array = table[action]
		var bindings: Array = []
		if names.size() == 1:
			for id: String in positions[names[0]]:
				bindings.append([id])
		else:
			# A two-button action pairs the alternatives in order.
			for i: int in (positions[names[0]] as Array).size():
				bindings.append([positions[names[0]][i], positions[names[1]][i]])
		layout[action] = bindings
	layout["toward"] = []
	return layout


static func _pad_positions() -> Dictionary:
	var result: Dictionary = {}
	for name: String in PAD:
		result[name] = [PAD[name]]
	return result


static func _pad_directions() -> Dictionary:
	var result: Dictionary = {}
	for direction: String in PAD_DPAD:
		result[direction] = [[Codes.button(PAD_DPAD[direction])], ["ls:" + direction], ["rs:" + direction]]
	return result


static func _key_positions(keys: Dictionary) -> Dictionary:
	var result: Dictionary = {}
	for name: String in keys:
		result[name] = (keys[name] as Array).map(func(code: int) -> String: return Codes.key(code))
	return result


static func _key_directions(keys: Dictionary) -> Dictionary:
	var result: Dictionary = {}
	for direction: String in keys:
		result[direction] = [[Codes.key(keys[direction][0])]]
	return result
