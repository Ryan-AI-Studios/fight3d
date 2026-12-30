# The Lessons without a screen: every step can be done by its own demonstration,
# none by pressing at random, and every text reads as the player's own buttons.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Loader := preload("res://data/loader.gd")
const Match := preload("res://sim/match.gd")
const InputWord := preload("res://sim/input_word.gd")
const Steps := preload("res://modes/lessons/itsuki.gd")
const Stage := preload("res://modes/lessons/stage.gd")
const Tracker := preload("res://modes/lessons/tracker.gd")
const Words := preload("res://modes/lessons/words.gd")
const Progress := preload("res://modes/lessons/progress.gd")
const Relative := preload("res://modes/relative_words.gd")
const Hub := preload("res://input/hub.gd")
const Presets := preload("res://input/presets.gd")
const Labels := preload("res://input/labels.gd")

const FOLDER: String = "user://lessons_suite"
## Where chance presses may pass, because moving about is the point.
const MOVING: Array[String] = ["step", "run", "dash", "circle", "jump"]
## Thirty seconds.
const MASHED: int = 1800


func run(t: Check) -> void:
	var rules: Dictionary = Loader.load_rules().rules.duplicate(true)
	rules.combat.endless = 1
	_shape(t)
	_shown(t, rules)
	_edges(t, rules)
	_mashed(t, rules)
	_clashing_throws(t, rules)
	_held_too_long(t, rules)
	_duck_after_circling(t, rules)
	_buttons(t)
	_texts(t)
	_progress(t)


static func _steps() -> Array:
	var result: Array = []
	for lesson: Dictionary in Steps.LESSONS:
		result.append_array(lesson.steps)
	return result


# A step by its id. A test of a step that is gone must fail, not pass empty.
static func _step(t: Check, id: String) -> Dictionary:
	var found: Array = _steps().filter(func(step: Dictionary) -> bool: return step.id == id)
	t.equal(found.size(), 1, "there is a step " + id)
	return found[0] if found.size() == 1 else _steps()[0]


func _shape(t: Check) -> void:
	t.equal(Steps.LESSONS.map(func(each: Dictionary) -> String: return each.title),
			["Movement", "Offense", "Defense", "Juggling", "Energy"], "the five Lessons")
	var ids: Dictionary = {}
	for lesson: Dictionary in Steps.LESSONS:
		t.ok(lesson.steps.size() >= 5 and lesson.steps.size() <= 8, lesson.id + " has 5 to 8 steps")
		for step: Dictionary in lesson.steps:
			ids["%s/%s" % [lesson.id, step.id]] = true
			t.ok(int(step.times) in [2, 3], step.id + " takes two or three successes")
	t.equal(ids.size(), _steps().size(), "no id twice")
	t.equal(_steps().filter(func(step: Dictionary) -> bool: return step.get("moving", false))
			.map(func(step: Dictionary) -> String: return step.id), MOVING, "only moving is exempt")


# Plays the step's demonstration once, the dummy doing its part, at a place in
# the arena. Returns what the tracker said.
static func _play(step: Dictionary, rules: Dictionary, tracker: Tracker, at: Vector2i) -> Array:
	var state: Dictionary = Stage.start(step, rules)
	for fighter: Dictionary in state.fighters:
		fighter.x = int(fighter.x) + at.x
		fighter.z = int(fighter.z) + at.y
	tracker.restart()
	var theirs: Array[int] = Stage.frames(step.get("dummy", Steps.STAND), rules)
	var mine: Array[int] = Stage.frames(step.show, rules)
	var said: Array = []
	for i: int in mine.size():
		var me: Dictionary = state.fighters[0]
		var other: Dictionary = state.fighters[1]
		var words: Array = [Relative.to_screen(mine[i], me, other, state.view),
				Relative.to_screen(theirs[i % theirs.size()], other, me, state.view)]
		var result: String = tracker.observe(Match.advance(state, rules, words), state, words[0])
		if result != "":
			said.append(result)
	return said


func _shown(t: Check, rules: Dictionary) -> void:
	for step: Dictionary in _steps():
		var tracker := Tracker.new(step, rules)
		for i: int in int(step.times):
			t.equal(_play(step, rules, tracker, Vector2i.ZERO), ["success"], "%s, time %d" % [step.id, i + 1])
		t.ok(tracker.finished(), step.id + " is finished")


# The stronger combo and the others in the air, also against the edge.
func _edges(t: Check, rules: Dictionary) -> void:
	var inside: int = int(rules.arena.radius) - int(rules.movement.body_radius)
	for step: Dictionary in Steps.LESSONS[3].steps:
		var limit: int = inside - (int(step.gap) >> 1) - 1
		for at: Vector2i in [Vector2i(limit, 0), Vector2i(-limit, 0), Vector2i(0, limit * 3 / 4),
				Vector2i(0, -limit * 3 / 4)]:
			t.equal(_play(step, rules, Tracker.new(step, rules), at), ["success"],
					"%s at %s" % [step.id, at])


# Anything at all, a few inputs at a time, changed every so often.
static func _anything(random: RandomNumberGenerator) -> int:
	var word: int = 0
	for i: int in random.randi_range(1, 3):
		word |= 1 << random.randi_range(0, 11)
	return InputWord.clean(word)


func _mashed(t: Check, rules: Dictionary) -> void:
	for step: Dictionary in _steps():
		if step.get("moving", false):
			continue
		var theirs: Array[int] = Stage.frames(step.get("dummy", Steps.STAND))
		for seed_value: int in [1, 2, 3]:
			var random := RandomNumberGenerator.new()
			random.seed = seed_value
			var every: int = [4, 9, 20][seed_value - 1]
			var tracker := Tracker.new(step, rules)
			var state: Dictionary = {}
			var word: int = 0
			for i: int in MASHED:
				if i % 150 == 0:
					state = Stage.start(step, rules)
					tracker.restart()
				if i % every == 0:
					word = _anything(random)
				var other: int = Relative.to_screen(theirs[(i % 150) % theirs.size()], state.fighters[1],
						state.fighters[0], state.view)
				var mine: int = Stage.taken(step, word)
				tracker.observe(Match.advance(state, rules, [mine, other]), state, mine)
			t.ok(not tracker.finished(), "%s is not passed by chance, pressing every %d" % [step.id, every])


# Two throws that meet break each other. That is not escaping one.
func _clashing_throws(t: Check, rules: Dictionary) -> void:
	var same: Dictionary = _step(t, "escape").duplicate()
	same.show = same.dummy
	t.ok(not _play(same, rules, Tracker.new(same, rules), Vector2i.ZERO).has("success"),
			"throwing together with the dummy is no escape")


# A direction held until it is a run gets the running attack, and is told why.
func _held_too_long(t: Check, rules: Dictionary) -> void:
	for case: Array in [["thrust", "toward", "vertical", "running_both", "Storm Lunge"],
			["low", "down", "horizontal", "running_both", "Passing Cut"],
			["cut", "toward", "horizontal", "running", "Passing Cut"]]:
		var held: Dictionary = _step(t, case[0]).duplicate()
		held.gap = 40000
		held.show = [["", 10], [case[1], 40], [case[1] + " " + case[2], 2], ["", 60]]
		var tracker := Tracker.new(held, rules)
		var said: Array = _play(held, rules, tracker, Vector2i.ZERO)
		t.equal([said, tracker.came], [[case[3]], case[4]], case[0] + " is told once, by name")


# Holding down before the guard goes down with it still ducks.
func _duck_after_circling(t: Check, rules: Dictionary) -> void:
	var slow: Dictionary = _step(t, "duck").duplicate()
	slow.show = [["down", 40], ["down guard", 300]]
	t.ok(_play(slow, rules, Tracker.new(slow, rules), Vector2i.ZERO).has("success"),
			"down, then guard, ducks")


func _buttons(t: Check) -> void:
	var hub := Hub.new(FOLDER)
	var texts: Array = _steps().map(func(step: Dictionary) -> String: return step.text)
	# Only what is said about a miss may name a move.
	var said: Array = Words.HINTS.values()
	for step: Dictionary in _steps():
		said.append_array(step.get("hints", {}).values())
	texts.append_array(said.map(func(text: String) -> String: return text.replace("{move}", "a move")))
	for preset: String in Presets.NAMES:
		hub.profiles[0].use_preset(preset)
		for layout: String in Presets.LAYOUTS:
			for style: String in ["xbox", "playstation", "nintendo"]:
				var filled: String = "".join(PackedStringArray(texts.map(
						func(text: String) -> String: return Words.fill(text, hub, layout, style))))
				var where: String = "%s %s %s" % [preset, layout, style]
				t.ok(not filled.contains("{") and not filled.contains("[not set]"), where + " names all")
			for action: String in ["horizontal", "guard", "throw", "jump", "up"]:
				var first: Array = hub.profiles[0].layouts[layout][action][0]
				t.ok(Words.button(action, hub, layout, "xbox").begins_with(
						"[%s]" % Labels.binding(first, "xbox")), "%s %s %s" % [preset, layout, action])
	hub.profiles[0].use_preset("standard")
	t.ok(not Words.button("up", hub, "pad", "xbox").contains(" or "), "a direction has one name")
	t.equal(Words.fill("{horizontal}", hub, "pad", "playstation"), "[Square]", "the pad's own names")
	hub.profiles[0].assign("pad", "horizontal", ["btn:0", "btn:1"], true, false)
	t.equal(Words.fill("{horizontal}", hub, "pad", "xbox"), "[A + B]", "a changed, two-button binding")


func _texts(t: Check) -> void:
	var banned := RegEx.create_from_string("(?i)\\b(ticks?|frames?|advantage)\\b")
	var texts: Array = Words.HINTS.values()
	for step: Dictionary in _steps():
		texts.append(step.text)
		texts.append_array(step.get("hints", {}).values())
	for text: String in texts:
		t.ok(banned.search(text) == null, "plain words: " + text)
	for step: Dictionary in _steps():
		if step.has("praise"):
			t.ok(step.goal.moves.all(func(move: String) -> bool: return String(step.praise).contains(move)),
					step.id + " names the moves that were done")


func _progress(t: Check) -> void:
	DirAccess.make_dir_recursive_absolute(FOLDER)
	DirAccess.remove_absolute(Progress.path(FOLDER))
	var lesson: Dictionary = Steps.LESSONS[0]
	t.equal(Progress.read(FOLDER), {}, "nothing done at first")
	t.ok(Progress.finish(FOLDER, "movement/step"), "it saves")
	Progress.finish(FOLDER, "movement/run")
	var done: Dictionary = Progress.read(FOLDER)
	t.equal([Progress.count(lesson, done), Progress.next_step(lesson, done)], [2, 2], "and reads back")
	for text: String in ["junk", "[]", "{\"done\": 5}", "{\"done\": [1e300, null]}"]:
		FileAccess.open(Progress.path(FOLDER), FileAccess.WRITE).store_string(text)
		t.equal(Progress.read(FOLDER), {}, "unusable: " + text)
	DirAccess.remove_absolute(Progress.path(FOLDER))
