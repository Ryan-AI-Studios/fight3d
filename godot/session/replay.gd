# Replay files: version, data hash, start state and one input pair per tick.
extends RefCounted

const Match := preload("res://sim/match.gd")
const JsonInts := preload("res://data/json_ints.gd")
const StateHash := preload("res://session/state_hash.gd")
const StartShape := preload("res://session/start_shape.gd")

const VERSION: int = 1
const FIELDS: Array[String] = ["version", "data_hash", "start", "inputs"]


## Returns "" or why the file could not be written.
static func save(path: String, rules: Dictionary, start: Dictionary, inputs: Array) -> String:
	# 32 bits, so it survives JSON, which is exact only up to 53.
	var data_hash: int = StateHash.of(rules)
	if data_hash == StateHash.UNHASHABLE:
		return path + ": the game data cannot be hashed"
	# Built before the file is opened, so a failure cannot leave an empty file.
	var text: String = JSON.stringify({"version": VERSION, "data_hash": data_hash,
			"start": start, "inputs": inputs})
	if text.is_empty():
		return path + ": the match cannot be written as text"
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return "%s: cannot write (%s)" % [path, error_string(FileAccess.get_open_error())]
	var stored: bool = file.store_string(text)
	file.flush()
	if not stored or file.get_error() != OK:
		return "%s: write failed (%s)" % [path, error_string(file.get_error())]
	return ""


## Returns {"start", "inputs", "error"}. A replay made with another version or
## other data is refused, since it would not play the same match.
static func load_file(path: String, rules: Dictionary) -> Dictionary:
	if not FileAccess.file_exists(path):
		return _refuse(path + ": file not found")
	var parsed: Dictionary = JsonInts.parse(FileAccess.get_file_as_string(path), path)
	if parsed.error != "":
		return _refuse(parsed.error)
	var data: Variant = parsed.value
	if typeof(data) != TYPE_DICTIONARY or not (data as Dictionary).has_all(FIELDS):
		return _refuse(path + ": not a replay file")
	if typeof(data.version) != TYPE_INT or data.version != VERSION:
		return _refuse("%s: replay version %s, this game reads %d" % [path, str(data.version), VERSION])
	var data_hash: int = StateHash.of(rules)
	if data_hash == StateHash.UNHASHABLE:
		return _refuse(path + ": the game data cannot be hashed")
	if typeof(data.data_hash) != TYPE_INT or data.data_hash != data_hash:
		return _refuse(path + ": recorded with different game data")
	if not StartShape.matches(data.start, Match.new_state(rules)) or not _are_word_pairs(data.inputs):
		return _refuse(path + ": damaged start state or inputs")
	return {"start": data.start, "inputs": data.inputs, "error": ""}


## Plays the inputs from the start state and returns the final state.
static func play(rules: Dictionary, start: Dictionary, inputs: Array) -> Dictionary:
	var state: Dictionary = start.duplicate(true)
	for words: Array in inputs:
		Match.advance(state, rules, words)
	return state


static func _are_word_pairs(inputs: Variant) -> bool:
	if typeof(inputs) != TYPE_ARRAY:
		return false
	for words: Variant in inputs:
		if typeof(words) != TYPE_ARRAY or (words as Array).size() != 2 \
				or typeof(words[0]) != TYPE_INT or typeof(words[1]) != TYPE_INT:
			return false
	return true


static func _refuse(error: String) -> Dictionary:
	return {"start": {}, "inputs": [], "error": error}
