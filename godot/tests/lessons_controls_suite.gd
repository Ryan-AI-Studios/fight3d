# Every Lesson's demonstration pressed on a player's own controls, keys and pad,
# under each preset: it must earn its step, and nothing else.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Books := preload("res://modes/lessons/books.gd")
const Stage := preload("res://modes/lessons/stage.gd")
const Tracker := preload("res://modes/lessons/tracker.gd")
const Relative := preload("res://modes/relative_words.gd")
const Presets := preload("res://input/presets.gd")
const Sampler := preload("res://input/sampler.gd")
const Performer := preload("res://tests/move_list_kit.gd")
const Events := preload("res://tests/input_events.gd")
const Shihou := preload("res://tests/lessons_shihou_suite.gd")


# The demonstration as keys and buttons under a preset, through the input hub.
func run(t: Check) -> void:
	var folder: String = Events.clean_folder("lessons_shihou")
	for pupil: String in Books.PUPILS:
		var rules: Dictionary = Shihou._rules(pupil)
		for preset: String in Presets.NAMES:
			for device: int in [Sampler.KEYBOARD, 0]:
				for step: Dictionary in Shihou._steps(pupil):
					var said: Array = _pressed(step, rules, pupil, preset, device, folder)
					t.ok(said == ["success"], "%s %s %s %s: %s" % [pupil, step.id, preset,
							"keys" if device == Sampler.KEYBOARD else "pad", said])


static func _pressed(step: Dictionary, rules: Dictionary, pupil: String, preset: String,
		device: int, folder: String) -> Array:
	var did := Performer.new(pupil, preset, device, folder)
	did.k.rules = rules
	did.k.state = Stage.start(step, rules)
	var tracker := Tracker.new(step, rules)
	var theirs: Array[int] = Stage.frames(step.get("dummy", Books.Itsuki.STAND), rules)
	var said: Array = []
	var at: int = 0
	for pair: Array in step.show:
		for i: int in Stage.frames([pair], rules).size():
			var state: Dictionary = did.k.state
			did.other = Relative.to_screen(theirs[at % theirs.size()], state.fighters[1],
					state.fighters[0], state.view)
			did.k.events.clear()
			did.hold(Array(String(pair[0]).split(" ", false)))
			var result: String = tracker.observe(did.k.events, did.k.state,
					Stage.taken(step, did.word))
			if result != "":
				said.append(result)
			at += 1
	return said
