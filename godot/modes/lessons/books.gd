# Whose Lessons there are, and what the screens that list them say.
extends RefCounted

const Itsuki := preload("res://modes/lessons/itsuki.gd")
const Shihou := preload("res://modes/lessons/shihou.gd")
const Progress := preload("res://modes/lessons/progress.gd")

## The one the player practices on.
const DUMMY: String = "itsuki"
const PUPILS: Array[String] = ["itsuki", "shihou"]


static func lessons(pupil: String) -> Array:
	return Shihou.LESSONS if pupil == "shihou" else Itsuki.LESSONS


static func title(pupil: String) -> String:
	return Shihou.FIGHTER if pupil == "shihou" else Itsuki.FIGHTER


## Whose Lesson this is, or "" for a name that is no Lesson's.
static func pupil_of(lesson_id: String) -> String:
	for pupil: String in PUPILS:
		if lessons(pupil).any(func(each: Dictionary) -> bool: return each.id == lesson_id):
			return pupil
	return ""


static func pupil_items(done: Dictionary) -> Array:
	var items: Array = []
	for pupil: String in PUPILS:
		var finished: int = 0
		var all: int = 0
		for lesson: Dictionary in lessons(pupil):
			finished += Progress.count(lesson, done)
			all += (lesson.steps as Array).size()
		items.append([pupil, "%s   %d of %d done" % [title(pupil), finished, all]])
	items.append(["back", "Back"])
	return items


static func lesson_items(pupil: String, done: Dictionary) -> Array:
	var items: Array = lessons(pupil).map(func(lesson: Dictionary) -> Array:
		return [lesson.id, "%s   %d of %d done" % [lesson.title, Progress.count(lesson, done),
				lesson.steps.size()]])
	items.append(["back", "Back"])
	return items
