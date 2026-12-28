# Which steps are finished, saved beside the controls as "lesson/step" names.
extends RefCounted

const MAX_BYTES: int = 16384


static func path(folder: String) -> String:
	return folder.path_join("lessons.json")


## Nothing done, for a file that is missing or cannot be read.
static func read(folder: String) -> Dictionary:
	var at: String = path(folder)
	# A save cut off before the second file took the name still counts.
	if not FileAccess.file_exists(at):
		at += ".tmp"
	var file: FileAccess = FileAccess.open(at, FileAccess.READ) if FileAccess.file_exists(at) \
			else null
	var done: Variant = null if file == null else _names(file)
	return {} if done == null else done


## Adds one. A file that cannot be opened now is left alone, to be read another
## time; one that is broken is set aside as lessons.json.old. opener is for tests.
static func finish(folder: String, name: String, opener: Callable = Callable()) -> bool:
	var at: String = path(folder)
	var temporary: String = at + ".tmp"
	# After a save cut off, the second file is the only copy: it takes the name
	# before anything is written over it.
	if not FileAccess.file_exists(at) and FileAccess.file_exists(temporary) \
			and DirAccess.rename_absolute(temporary, at) != OK:
		return false
	var done: Dictionary = read(folder)
	if FileAccess.file_exists(at):
		var file: FileAccess = opener.call(at) if opener.is_valid() \
				else FileAccess.open(at, FileAccess.READ)
		if file == null:
			return false
		var found: Variant = _names(file)
		file.close()
		if found == null:
			if DirAccess.rename_absolute(at, at + ".old") != OK:
				return false
		else:
			done = found
	done[name] = true
	# Written beside it and renamed, so that closing the game cannot cut it short.
	var out: FileAccess = FileAccess.open(temporary, FileAccess.WRITE)
	if out == null or not out.store_string(JSON.stringify({"done": done.keys()})):
		return false
	out.close()
	return DirAccess.rename_absolute(temporary, at) == OK


# The names in an open file, or null if it is not one of ours.
static func _names(file: FileAccess) -> Variant:
	if file.get_length() > MAX_BYTES:
		return null
	var parser := JSON.new()
	if parser.parse(file.get_buffer(file.get_length()).get_string_from_ascii()) != OK \
			or not parser.data is Dictionary or not (parser.data as Dictionary).get("done") is Array:
		return null
	var done: Dictionary = {}
	for name: Variant in parser.data.done:
		if name is String:
			done[name] = true
	return done


## The first unfinished step of a lesson, or 0 once all are done.
static func next_step(lesson: Dictionary, done: Dictionary) -> int:
	for i: int in (lesson.steps as Array).size():
		if not done.has("%s/%s" % [lesson.id, lesson.steps[i].id]):
			return i
	return 0


static func count(lesson: Dictionary, done: Dictionary) -> int:
	var result: int = 0
	for step: Dictionary in lesson.steps:
		result += int(done.has("%s/%s" % [lesson.id, step.id]))
	return result
