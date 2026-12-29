# Reads a fighter's moves and turns the written advantage, centimeters and
# degrees into the ticks and units the simulation uses. Runs outside sim.
extends RefCounted

const JsonInts := preload("res://data/json_ints.gd")
const StanceLoader := preload("res://data/stance_loader.gd")
const Fx := preload("res://sim/fx.gd")

const REQUIRED: Dictionary = {"name": TYPE_STRING, "input": TYPE_STRING, "kind": TYPE_STRING,
	"start": TYPE_INT, "live": TYPE_INT, "rest": TYPE_INT, "height": TYPE_STRING,
	"reach_cm": TYPE_INT, "cover": TYPE_INT, "damage": TYPE_INT, "on_block": TYPE_INT,
	"on_hit": TYPE_NIL} # TYPE_NIL: a number of ticks, or one of the words
## cost is in segments of the bar. A projectile and a beam give their whole width
## as cover, and a projectile its speed and how high the feet must be to pass over
## it; a beam begins from_cm in front.
const OPTIONAL: Dictionary = {"follow": TYPE_ARRAY, "travel_cm": TYPE_INT, "cost": TYPE_INT,
	"speed_cm_s": TYPE_INT, "cleared_cm": TYPE_INT, "from_cm": TYPE_INT, "scene_ticks": TYPE_INT,
	"scene_leaves": TYPE_STRING, "grows": TYPE_INT, "keeps_perch": TYPE_INT, "cancel": TYPE_STRING,
	"rhythm": TYPE_STRING, "rhythm_ticks": TYPE_INT,
	"rhythm_early": TYPE_INT,
	"launch_speed": TYPE_INT, "gravity": TYPE_INT, "launch_drift_cm": TYPE_INT}

const KINDS: Array[String] = ["horizontal", "vertical", "kick", "projectile", "beam"]
const HEIGHTS: Array[String] = ["high", "mid", "low"]
const WORDS: Array[String] = ["knockdown", "launch", "push_back", "runs_past", "heavy"]
## In the order of the input word's button bits.
const BUTTONS: Array[String] = ["H", "V", "K", "E", "", "U"]
const ENERGY_BUTTON: int = 3
const ULTIMATE_BUTTON: int = 5
## down_toward is Down then Toward, and perch is a press made on top of Perch.
const DIRECTIONS: Array[String] = ["toward", "away", "up", "down", "run", "air", "down_toward",
	"perch"]
## A push or a run past is worth this much advantage.
const PUSH_ADVANTAGE: int = 4
## A heavy stagger's: less than any strike takes to start.
const HEAVY_ADVANTAGE: int = 8


## Returns {"moves": {name: move}, "by_input": {input: name}, "easy_combo": [...],
## "final_ticks": how long the fighter's Final Stroke is held, 0 for none,
## "error": ""}. combat is the loaded combat.json. A file may also list not_yet:
## inputs whose move is not in the game, so that they do nothing rather than give
## the plain attack. It is returned only if the file has it.
static func load_file(path: String, combat: Dictionary) -> Dictionary:
	if not FileAccess.file_exists(path):
		return _refuse(path + ": file not found")
	return read_text(FileAccess.get_file_as_string(path), path, combat)


static func read_text(text: String, label: String, combat: Dictionary) -> Dictionary:
	var parsed: Dictionary = JsonInts.parse(text, label)
	if parsed.error != "":
		return _refuse(parsed.error)
	var data: Variant = parsed.value
	var scene: Variant = data.get("final_scene_ticks", 0) if data is Dictionary else 0
	if data is Dictionary and data.has("final_scene_ticks") \
			and (typeof(scene) != TYPE_INT or int(scene) < 1):
		return _refuse(label + ": final_scene_ticks must be at least 1")
	if typeof(data) != TYPE_DICTIONARY \
			or data.size() != 2 + int(data.has("final_scene_ticks")) + int(data.has("not_yet")) \
			+ StanceLoader.count(data) \
			or typeof(data.get("moves")) != TYPE_ARRAY or typeof(data.get("easy_combo")) != TYPE_ARRAY:
		return _refuse(label + ": expected exactly the lists moves and easy_combo")
	var moves: Dictionary = {}
	var by_input: Dictionary = {}
	var inputs: Dictionary = {}
	for entry: Variant in data.moves:
		var read: Dictionary = _move(entry, label, combat)
		if read.error != "":
			return _refuse(read.error)
		var move: Dictionary = read.move
		if moves.has(move.name):
			return _refuse("%s: two moves are called %s" % [label, move.name])
		if inputs.has(move.input):
			return _refuse("%s: two moves use the input %s" % [label, move.input])
		moves[move.name] = move
		inputs[move.input] = move.name
		if move.string == 1:
			by_input[move.input] = move.name
	var error: String = _check_follows(moves, label, combat)
	for name: Variant in data.easy_combo:
		if error == "" and not moves.has(name):
			error = "%s: easy_combo names no move %s" % [label, name]
	if error != "":
		return _refuse(error)
	var result: Dictionary = {"moves": moves, "by_input": by_input, "easy_combo": data.easy_combo,
			"final_ticks": int(scene), "error": ""}
	error = StanceLoader.read(data, inputs, result)
	if error != "":
		return _refuse("%s: %s" % [label, error])
	if result.has("long_staff"):
		StanceLoader.grow(moves, result.long_staff)
	if data.has("not_yet"):
		if typeof(data.not_yet) != TYPE_ARRAY or not _unused(data.not_yet, inputs):
			return _refuse(label + ": not_yet must list, once each, inputs that no move uses")
		result.not_yet = data.not_yet
	return result


# Whether each is one button, with or without a direction, that no move has.
static func _unused(list: Array, inputs: Dictionary) -> bool:
	var seen: Array = []
	for input: Variant in list:
		if typeof(input) != TYPE_STRING or inputs.has(input) or seen.has(input):
			return false
		seen.append(input)
		var words: PackedStringArray = (input as String).split(" ")
		if words.size() > 2 or (words.size() == 2 and not DIRECTIONS.has(words[0])) \
				or not ["H", "V", "K", "E"].has(words[-1] if words.size() > 0 else ""):
			return false
	return true


static func _move(entry: Variant, label: String, combat: Dictionary) -> Dictionary:
	if typeof(entry) != TYPE_DICTIONARY:
		return {"error": label + ": a move must be an object"}
	var data: Dictionary = entry
	var at: String = "%s: %s" % [label, data.get("name", "a move")]
	for field: String in data:
		if not REQUIRED.has(field) and not OPTIONAL.has(field):
			return {"error": "%s: unknown field \"%s\"" % [at, field]}
	for field: String in REQUIRED:
		if not data.has(field):
			return {"error": "%s: missing field \"%s\"" % [at, field]}
	for field: String in data:
		var wanted: int = REQUIRED.get(field, OPTIONAL.get(field, TYPE_NIL))
		if wanted != TYPE_NIL and typeof(data[field]) != wanted:
			return {"error": "%s: field \"%s\" must be %s" % [at, field, type_string(wanted)]}
	if String(data.name).strip_edges() == "":
		return {"error": label + ": a move needs a name"}
	var words: PackedStringArray = String(data.input).split(" ")
	var direction: String = words[0] if DIRECTIONS.has(words[0]) else ""
	var presses: PackedStringArray = words.slice(1) if direction != "" else words
	if presses.is_empty():
		return {"error": "%s: input \"%s\" names no button" % [at, data.input]}
	for press: String in presses:
		if not BUTTONS.has(press):
			return {"error": "%s: unknown input \"%s\"" % [at, data.input]}
	if not KINDS.has(data.kind):
		return {"error": "%s: unknown kind \"%s\"" % [at, data.kind]}
	if not HEIGHTS.has(data.height):
		return {"error": "%s: unknown height \"%s\"" % [at, data.height]}
	for field: String in ["start", "live", "reach_cm", "cover"]:
		if int(data[field]) < 1:
			return {"error": "%s: %s must be at least 1" % [at, field]}
	for field: String in ["rest", "damage", "travel_cm", "cost", "from_cm"]:
		if int(data.get(field, 0)) < 0:
			return {"error": "%s: %s must not be negative" % [at, field]}
	if int(data.get("cost", 0)) > int(combat.energy_segments):
		return {"error": at + ": it costs more than a full bar"}
	if data.kind == "projectile" \
			and (int(data.get("speed_cm_s", 0)) < 1 or int(data.get("cleared_cm", 0)) < 1):
		return {"error": at + ": a projectile needs a speed and a height that clears it"}
	if words[words.size() - 1] == "U" and int(data.get("scene_ticks", 0)) < 1:
		return {"error": at + ": an Ultimate needs the length of its scene"}
	if data.has("scene_leaves") and (String(data.scene_leaves) != "lying" or int(data.get("scene_ticks", 0)) < 1):
		return {"error": at + ": scene_leaves is \"lying\", for a move with a scene"}
	if data.kind == "horizontal" and int(data.cover) > 180:
		return {"error": at + ": a horizontal covers at most 180 degrees to each side"}
	if data.has("cancel") and String(data.cancel) != "perch":
		return {"error": at + ": cancel is \"perch\""}
	for flag: String in ["grows", "keeps_perch"]:
		if not int(data.get(flag, 0)) in [0, 1]:
			return {"error": "%s: %s must be 0 or 1" % [at, flag]}
	if (data.has("rhythm") and String(data.rhythm) == "") \
			or data.has("rhythm") != data.has("rhythm_ticks") or int(data.get("rhythm_ticks", 1)) < 1 \
			or data.has("rhythm") != data.has("rhythm_early") or int(data.get("rhythm_early", 0)) < 0:
		return {"error": at + ": rhythm names a move and needs rhythm_ticks of at least 1 and rhythm_early"}
	for name: Variant in data.get("follow", []):
		if typeof(name) != TYPE_STRING:
			return {"error": at + ": follow must hold move names"}
	var extra: int = int(data.live) - 1 + int(data.rest)
	var on_hit: Variant = data.on_hit
	var hit_word: String = "stagger"
	var hit_stun: int = 0
	if typeof(on_hit) == TYPE_INT:
		hit_stun = int(on_hit) + extra
	elif typeof(on_hit) == TYPE_STRING and WORDS.has(on_hit):
		hit_word = on_hit
		if hit_word == "push_back" or hit_word == "runs_past":
			hit_stun = PUSH_ADVANTAGE + extra
		elif hit_word == "heavy":
			hit_stun = HEAVY_ADVANTAGE + extra
	else:
		return {"error": "%s: on_hit must be ticks or one of %s" % [at, ", ".join(WORDS)]}
	if (hit_word == "stagger" or hit_word == "push_back" or hit_word == "runs_past") and hit_stun < 1:
		return {"error": at + ": the hit advantage leaves no stun"}
	for field: String in ["launch_speed", "gravity", "launch_drift_cm"]:
		if data.has(field) and (hit_word != "launch" or int(data[field]) < 1):
			return {"error": "%s: %s is at least 1, for a launcher" % [at, field]}
	var block_stun: int = int(data.on_block) + extra
	if block_stun < 1:
		return {"error": at + ": the block advantage leaves no stun"}
	var travel: int = int(data.travel_cm) * 100 if data.has("travel_cm") \
			else int(combat.get("travel_" + direction, combat.travel_plain))
	var cover: int = int(data.cover)
	if data.kind == "horizontal":
		cover = Fx.div_round(cover * Fx.TURN, 360)
	else:
		cover *= 50 if data.kind == "projectile" or data.kind == "beam" else 100
	var button: int = BUTTONS.find(presses[presses.size() - 1])
	var low_profile: bool = data.kind == "kick" and (direction == "run" or direction == "down")
	return {"error": "", "move": {
		"name": data.name, "input": data.input, "direction": direction,
		"button": button, "string": presses.size(),
		"launch_speed": int(data.get("launch_speed", combat.launch_speed)),
		"gravity": int(data.get("gravity", combat.gravity)),
		"launch_drift": int(data.launch_drift_cm) * 100 if data.has("launch_drift_cm") \
				else int(combat.launch_drift),
		"energy": int(button == ENERGY_BUTTON), "ultimate": int(button == ULTIMATE_BUTTON),
		"cost": int(data.get("cost", 0)) * int(combat.energy_segment),
		"speed": Fx.div_round(int(data.get("speed_cm_s", 0)) * 100, 60),
		"cleared": int(data.get("cleared_cm", 0)) * 100,
		"from": int(data.get("from_cm", 0)) * 100, "scene": int(data.get("scene_ticks", 0)),
		"lies": int(data.has("scene_leaves")),
		"kind": data.kind, "height": data.height, "start": data.start, "live": data.live,
		"rest": data.rest, "total": int(data.start) + extra, "reach": int(data.reach_cm) * 100,
		"cover": cover, "damage": data.damage, "travel": travel, "on_hit": hit_word,
		"hit_stun": hit_stun, "block_stun": block_stun, "follow": data.get("follow", []),
		"low_profile": int(low_profile), "grows": int(data.get("grows", 1)), "grown": 0,
		"keeps_perch": int(data.get("keeps_perch", 0)), "cancel": data.get("cancel", ""),
		"rhythm": data.get("rhythm", ""), "rhythm_ticks": int(data.get("rhythm_ticks", 0)),
		"rhythm_early": int(data.get("rhythm_early", 0)),
	}}


# A follow-up adds one button to its parent's input, and the parent is long
# enough that its window to be pressed closes before it ends.
static func _check_follows(moves: Dictionary, label: String, combat: Dictionary) -> String:
	for move: Dictionary in moves.values():
		var buttons: Array[int] = []
		# A timed second may share its button with a follow-up, or be listed as one.
		var timed: bool = move.rhythm != "" and not (move.follow as Array).has(move.rhythm)
		var after: Array = (move.follow as Array) + ([move.rhythm] if timed else [])
		for i: int in after.size():
			var name: String = after[i]
			if not moves.has(name):
				return "%s: %s follows into no move %s" % [label, move.name, name]
			var next: Dictionary = moves[name]
			if next.input != "%s %s" % [move.input, BUTTONS[next.button]]:
				return "%s: %s needs the input of %s and one button" % [label, name, move.name]
			if buttons.has(next.button) and i < (move.follow as Array).size():
				return "%s: %s has two follow-ups on one button" % [label, move.name]
			buttons.append(next.button)
		if not move.follow.is_empty() and int(move.rest) < int(combat.follow_window):
			return "%s: %s ends before its follow-up window does" % [label, move.name]
	for move: Dictionary in moves.values():
		if move.string > 1 and not moves.values().any(
				func(parent: Dictionary) -> bool:
					return (parent.follow as Array).has(move.name) or parent.rhythm == move.name):
			return "%s: nothing follows into %s" % [label, move.name]
	return ""


static func _refuse(error: String) -> Dictionary:
	return {"moves": {}, "by_input": {}, "easy_combo": [], "final_ticks": 0, "error": error}
