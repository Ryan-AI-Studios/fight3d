# Shihou's Lessons, and what the Energy Lessons of both fighters rest on.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Loader := preload("res://data/loader.gd")
const Match := preload("res://sim/match.gd")
const InputWord := preload("res://sim/input_word.gd")
const Rounds := preload("res://sim/rounds.gd")
const Perch := preload("res://sim/perch.gd")
const Moving := preload("res://modes/lessons/goals/moving.gd")
const Strikes := preload("res://modes/lessons/goals/strikes.gd")
const Books := preload("res://modes/lessons/books.gd")
const Stage := preload("res://modes/lessons/stage.gd")
const Tracker := preload("res://modes/lessons/tracker.gd")
const Words := preload("res://modes/lessons/words.gd")
const Rows := preload("res://modes/move_rows.gd")
const Relative := preload("res://modes/relative_words.gd")
const Presets := preload("res://input/presets.gd")
const Events := preload("res://tests/input_events.gd")
const Hub := preload("res://input/hub.gd")
const Suite := preload("res://tests/lessons_suite.gd")
const Front := preload("res://modes/front.gd")
const LessonMatch := preload("res://modes/lesson_match.gd")
const Progress := preload("res://modes/lessons/progress.gd")
const LessonPanel := preload("res://ui/lesson_panel.gd")

const MOVING: Array[String] = ["run", "dash"]
const STYLES: Array[String] = ["xbox", "playstation", "nintendo"]


func run(t: Check) -> void:
	var rules: Dictionary = _rules("shihou")
	_shape(t, rules)
	_texts(t)
	await _two_lines(t)
	for step: Dictionary in _steps("shihou"):
		var tracker := Tracker.new(step, rules)
		for i: int in int(step.times):
			t.equal(Suite._play(step, rules, tracker, Vector2i.ZERO), ["success"],
					"%s, time %d" % [step.id, i + 1])
	_mashed(t, rules)
	_distances(t, rules)
	_judged(t, rules)
	_energy(t, rules)
	await _screens(t)
	_live()


static func _rules(pupil: String, folder: String = "") -> Dictionary:
	var names: Array[String] = [pupil, Books.DUMMY]
	var rules: Dictionary = Loader.load_rules(names, folder).rules.duplicate(true)
	rules.combat.endless = 1
	return rules


static func _steps(pupil: String) -> Array:
	var result: Array = []
	for lesson: Dictionary in Books.lessons(pupil):
		result.append_array(lesson.steps)
	return result


func _shape(t: Check, rules: Dictionary) -> void:
	t.equal(Books.lessons("shihou").map(func(each: Dictionary) -> String: return each.title),
			["Movement", "Offense", "Tricks", "Defense", "Juggling", "Energy"], "his Lessons")
	var ids: Dictionary = {}
	for pupil: String in Books.PUPILS:
		for lesson: Dictionary in Books.lessons(pupil):
			t.equal(Books.pupil_of(lesson.id), pupil, lesson.id + " is theirs alone")
			for step: Dictionary in lesson.steps:
				ids["%s/%s" % [lesson.id, step.id]] = true
	t.equal(ids.size(), _steps("itsuki").size() + _steps("shihou").size(), "no saved name twice")
	for step: Dictionary in _steps("shihou"):
		t.ok(int(step.times) in [2, 3], step.id + " takes two or three successes")
		for move: String in step.goal.get("moves", [step.goal.get("move", "")]):
			t.ok(move in ["", "Throw"] or rules.fighters[0].moves.has(move), "a move of his: " + move)
	t.equal(_steps("shihou").filter(func(step: Dictionary) -> bool: return step.get("moving", false))
			.map(func(step: Dictionary) -> String: return step.id), MOVING, "only moving is exempt")


# Plain words, every button named under every preset, and every name of a move
# or stance one that the move list has too.
func _texts(t: Check) -> void:
	var banned := RegEx.create_from_string("(?i)\\b(ticks?|frames?|advantage)\\b")
	var names := RegEx.create_from_string("[A-Z][a-z]+(?:(?: and)? [A-Z][a-z]+)+")
	var known: Array = Rows.SPECIAL.values() + ["The Ultimate", "Final Stroke"]
	for pupil: String in Books.PUPILS:
		known.append_array(_rules(pupil).fighters[0].moves.keys())
	var hub := Hub.new("user://lessons_shihou")
	for step: Dictionary in _steps("shihou"):
		var texts: Array = [step.text, step.get("praise", "")]
		texts.append_array(step.get("hints", {}).values())
		for text: String in texts:
			t.ok(banned.search(text) == null, "plain words: " + text)
			for found: RegExMatch in names.search_all(text):
				var said: String = found.get_string()
				t.ok(known.any(func(name: String) -> bool: return said.ends_with(name)),
						"a name from the data: " + said)
		for preset: String in Presets.NAMES:
			hub.profiles[0].use_preset(preset)
			for layout: String in Presets.LAYOUTS:
				for style: String in STYLES:
					var filled: String = Words.fill(" ".join(PackedStringArray(texts)).replace("{move}",
							"a move"), hub, layout, style)
					t.ok(not filled.contains("{") and not filled.contains("[not set]"),
							"%s %s %s %s names all" % [step.id, preset, layout, style])


func _mashed(t: Check, rules: Dictionary) -> void:
	for step: Dictionary in _steps("shihou"):
		if step.get("moving", false):
			continue
		var theirs: Array[int] = Stage.frames(step.get("dummy", Books.Itsuki.STAND), rules)
		for seed_value: int in [1, 2, 3]:
			var random := RandomNumberGenerator.new()
			random.seed = seed_value
			var every: int = [4, 9, 20][seed_value - 1]
			var tracker := Tracker.new(step, rules)
			var state: Dictionary = {}
			var word: int = 0
			for i: int in Suite.MASHED:
				if i % 150 == 0:
					state = Stage.start(step, rules)
					tracker.restart()
				if i % every == 0:
					word = Suite._anything(random)
				var other: int = Relative.to_screen(theirs[(i % 150) % theirs.size()], state.fighters[1],
						state.fighters[0], state.view)
				var mine: int = Stage.taken(step, word)
				tracker.observe(Match.advance(state, rules, [mine, other]), state, mine)
			t.ok(not tracker.finished(), "%s is not passed by chance, pressing every %d" % [step.id, every])


# What the words of two steps promise about distance.
func _distances(t: Check, rules: Dictionary) -> void:
	var seen: Array = []
	for step: Dictionary in _steps("shihou"):
		if step.id == "long":
			seen.append(step.id)
			var short: Dictionary = step.duplicate()
			short.show = [["", 20], ["horizontal", 2], ["", 60]]
			t.equal(Suite._play(short, rules, Tracker.new(step, rules), Vector2i.ZERO), ["far"],
					"let go at once, the staff does not reach")
		if step.id == "perch":
			seen.append(step.id)
			var stood: Dictionary = step.duplicate()
			stood.show = [["", 110]]
			t.equal(Suite._play(stood, rules, Tracker.new(step, rules), Vector2i.ZERO), ["late"],
					"left standing, the wide cut hits")
		if step.id == "poke":
			seen.append(step.id)
			for input: String in ["horizontal", "vertical", "kick", "toward horizontal", "toward vertical",
					"toward kick", "away horizontal", "away vertical", "down horizontal", "down vertical"]:
				var theirs: Dictionary = step.duplicate()
				theirs.dummy = [["", 20], [input, 2], ["", 100]]
				theirs.show = [["", 110]]
				var state: Dictionary = Stage.start(theirs, rules)
				var reached: bool = false
				for word: int in Stage.frames(theirs.dummy):
					var other: int = Relative.to_screen(word, state.fighters[1], state.fighters[0], state.view)
					reached = reached or Match.advance(state, rules, [0, other]).any(
							func(event: Dictionary) -> bool: return event.kind == "hit")
				t.ok(not reached, "from there Itsuki cannot reach with " + input)

	seen.sort()
	t.equal(seen, ["long", "perch", "poke"], "all three were measured")


# What two judges must not let by.
func _judged(t: Check, rules: Dictionary) -> void:
	var steps: Array = _steps("shihou")
	var by_id := func(id: String) -> Dictionary:
		return steps.filter(func(step: Dictionary) -> bool: return step.id == id)[0]
	var perch: Dictionary = by_id.call("perch")
	var tracker := Tracker.new(perch, rules)
	var state: Dictionary = Stage.start(perch, rules)
	var cut: Dictionary = rules.fighters[1].moves[rules.fighters[1].by_input.H]
	tracker.threat = cut.name
	state.fighters[1].attack = cut.name
	state.fighters[1].attack_tick = int(cut.start) + int(cut.live)
	state.fighters[0].perch = 40
	Moving.avoid(tracker, [], state)
	t.ok(Perch.is_up(state.fighters[0], rules) and not tracker.moved_aside,
			"up only as the cut recovers is not out of its way")
	state.fighters[1].attack_tick = int(cut.start)
	Moving.avoid(tracker, [], state)
	t.ok(tracker.moved_aside, "up while it can reach is")
	var two: Dictionary = by_id.call("string")
	tracker = Tracker.new(two, rules)
	state = Stage.start(two, rules)
	var blocked: Array = [{"kind": "block", "who": 0, "move": "Scratch"}]
	t.equal(Strikes.combined(tracker, blocked, state, two.goal), "wrong", "a blocked wrong blow")
	t.equal(Strikes.combined(tracker, blocked, state, two.goal), "wrong", "and the next one too")
	tracker.combo.assign(["Lazy Swing"])
	state.fighters[1].combo_hits = 1
	t.equal(Strikes.combined(tracker, blocked, state, two.goal), "wrong", "one in a run")
	t.equal(Strikes.combined(tracker, blocked, state, two.goal), "", "which is judged once")


# The bar as each step fills it, and the offer that waits for the player.
func _energy(t: Check, rules: Dictionary) -> void:
	var full: int = int(rules.combat.energy_segment) * int(rules.combat.energy_segments)
	for step: Dictionary in _steps("shihou"):
		if not step.get("energy", false):
			continue
		var state: Dictionary = Stage.start(step, rules)
		t.equal(state.fighters[0].energy, 0 if step.id == "fill" else full, step.id + " starts with")
		if not step.get("offered", false):
			continue
		t.equal(state.phase, Rounds.FINISH, "the match is won and they stand")
		var again: bool = false
		for i: int in int(rules.combat.final_offer_ticks) * 2:
			Match.advance(state, rules, [0, 0])
			again = again or Stage.tend(step, state, rules, true)
		t.ok(not again and state.phase == Rounds.FINISH, "it waits while nothing is pressed")
		for i: int in int(rules.combat.final_offer_ticks) * 2:
			Match.advance(state, rules, [InputWord.GUARD, 0])
			again = again or Stage.tend(step, state, rules, false)
		t.ok(again, "left to run out, the step begins again")


# The way there and back, and what each fighter has done kept apart.
func _screens(t: Check) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var folder: String = Events.clean_folder("lessons_screens")
	DirAccess.make_dir_recursive_absolute(folder)
	# What was saved before he had any.
	Progress.finish(folder, "movement/run")
	var front := Front.new()
	front.save_folder = folder
	tree.root.add_child(front)
	front.choose("lessons")
	t.equal([front.menu.text_of("itsuki"), front.menu.text_of("shihou")],
			["Itsuki   1 of 32 done", "Shihou   0 of 27 done"], "the choice of the fighter")
	front.choose("shihou")
	t.equal(front.menu.text_of("shihou_movement"), "Movement   0 of 3 done", "his list")
	front.choose("shihou_tricks")
	var game := front.running as LessonMatch
	var who: Array = game.session.state.fighters.map(
			func(fighter: Dictionary) -> String: return game.session.rules.fighters[fighter.who].name)
	t.equal([who, game.lesson.title], [["Shihou", "Itsuki"], "Tricks"], "he practices on Itsuki")
	t.equal(game.advantage_line(), "", "no lines of moves run through the Lesson's words")
	t.ok(not game.hud.energy_bar_shown(0), "no Energy bar outside the Energy Lesson")
	game.go_to(game.lesson.steps.size() - 1)
	game._next()
	t.ok(game._menu_items().any(func(item: Array) -> bool: return item[0] == "onward"), "one follows")
	game._on_chosen("onward", 0)
	t.equal(game.lesson.id, "shihou_defense", "the next of his own")
	front.back()
	t.equal(front.menu.current(), "shihou_defense", "back to his list, on that Lesson")
	front.start("lesson", "shihou_energy")
	game = front.running as LessonMatch
	t.equal([game.hud.energy_bar_shown(0), game.hud.energy_bar_shown(1)], [true, false],
			"his own bar, in the Energy Lesson")
	front.back()
	front.choose("back")
	t.equal(front.menu.current(), "shihou", "then to the fighters, on him")
	await tree.process_frame
	tree.root.remove_child(front)
	front.queue_free()
	await tree.process_frame


# No task runs over two lines under the fighters, whatever the buttons are called.
func _two_lines(t: Check) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var panel := LessonPanel.new()
	tree.root.add_child(panel)
	panel.build()
	var hub := Hub.new("user://lessons_shihou")
	var texts: Dictionary = {}
	for pupil: String in Books.PUPILS:
		for preset: String in Presets.NAMES:
			hub.profiles[0].use_preset(preset)
			for layout: String in Presets.LAYOUTS:
				for style: String in STYLES:
					for step: Dictionary in _steps(pupil):
						var filled: String = Words.fill(step.text, hub, layout, style)
						texts[filled] = "%s %s" % [pupil, step.id]
	for text: String in texts:
		panel.task.text = text
		await tree.process_frame
		var lines: int = panel.task.get_line_count()
		t.ok(lines <= 2, "%s takes %d lines: %s" % [texts[text], lines, text])
	tree.root.remove_child(panel)
	panel.queue_free()


# On the numbers as they are now: the owner changes them, so this only reports.
func _live() -> void:
	for pupil: String in Books.PUPILS:
		var rules: Dictionary = _rules(pupil, "res://data")
		for step: Dictionary in _steps(pupil):
			var said: Array = Suite._play(step, rules, Tracker.new(step, rules), Vector2i.ZERO)
			if said != ["success"]:
				print("On today's numbers the demonstration of %s %s gives %s" % [pupil, step.id, said])
