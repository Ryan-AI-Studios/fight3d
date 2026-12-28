# Which steps are finished, saved beside the controls as "lesson/step" names.
extends RefCounted

const MAX_BYTES: int = 16384


static func path(folder: String) -> String:
	return folder.path_join("lessons.json")


## Nothing done, for a file that is missing or cannot be read.
static func read(folder: String) -> Dictionary:
	var done: Dictionary = {}
	var file: FileAccess = FileAccess.open(path(folder), FileAccess.READ) \
			if FileAccess.file_exists(path(folder)) else null
	if file == null or file.get_length() > MAX_BYTES:
		return done
	var parser := JSON.new()
	if parser.parse(file.get_buffer(file.get_length()).get_string_from_ascii()) != OK \
			or not parser.data is Dictionary or not (parser.data as Dictionary).get("done") is Array:
		return done
	for name: Variant in parser.data.done:
		if name is String:
			done[name] = true
	return done


static func finish(folder: String, name: String) -> bool:
	var done: Dictionary = read(folder)
	done[name] = true
	var file: FileAccess = FileAccess.open(path(folder), FileAccess.WRITE)
	return file != null and file.store_string(JSON.stringify({"done": done.keys()}))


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
