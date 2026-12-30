# The move list: every move of the game in some group, the words for it, the
# screen and the ways to it. That the inputs shown do what they say is
# move_input_suite.gd's.
extends RefCounted

const Rows := preload("res://modes/move_rows.gd")
const Words := preload("res://ui/move_words.gd")
const MoveList := preload("res://ui/move_list.gd")
const MoveLoader := preload("res://data/move_loader.gd")
const StanceLoader := preload("res://data/stance_loader.gd")
const Loader := preload("res://data/loader.gd")
const Front := preload("res://modes/front.gd")
const Presets := preload("res://input/presets.gd")
const Events := preload("res://tests/input_events.gd")
const Check := preload("res://tests/check.gd")

const FIGHTERS: Array[String] = ["itsuki", "shihou"]


func run(t: Check) -> void:
	_every_move(t)
	_shape(t)
	_words(t)
	await _screen(t)
	await _menus(t)


static func _root() -> Window:
	return (Engine.get_main_loop() as SceneTree).root


static func _fighter(name: String) -> Dictionary:
	var both: Array[String] = [name, name]
	return Loader.load_rules(both).rules.fighters[0]


static func _names(groups: Array) -> Array:
	var names: Array = []
	for group: Dictionary in groups:
		for row: Dictionary in group.rows:
			names.append(row.name)
	return names


# The game's own files, not the frozen copy the other suites read: a new strike
# must not be forgotten.
func _every_move(t: Check) -> void:
	var combat: Dictionary = Loader.load_rules().rules.combat
	for name: String in FIGHTERS:
		var fighter: Dictionary = MoveLoader.load_file("res://data/moves/%s.json" % name, combat)
		t.equal(fighter.error, "", "%s loads" % name)
		var shown: Array = _names(Rows.groups(fighter))
		for move: String in fighter.moves:
			t.equal(shown.count(move), 1, "%s: %s is listed once" % [name, move])
		for block: String in StanceLoader.BLOCKS:
			if fighter.has(block):
				t.ok(shown.has(Rows.SPECIAL[block]), "%s: %s is listed" % [name, block])
	for block: String in StanceLoader.BLOCKS:
		t.ok(Rows.SPECIAL.has(block), "%s has a name" % block)
	for direction: String in MoveLoader.DIRECTIONS:
		t.ok(Rows.BY_DIRECTION.has(direction), "%s moves have a group" % direction)
	for word: String in MoveLoader.WORDS:
		t.ok(Rows.HITS.has(word) or word == "runs_past", "%s has its word, or none" % word)
	var odd: Dictionary = _fighter("itsuki").duplicate(true)
	var made: Dictionary = (odd.moves["First Wind"] as Dictionary).duplicate()
	made.merge({"name": "Sideways Thing", "direction": "sideways", "follow": []}, true)
	odd.moves[made.name] = made
	t.ok(not _names(Rows.groups(odd)).has(made.name), "a new direction would be caught above")


func _shape(t: Check) -> void:
	for name: String in FIGHTERS:
		var groups: Array = Rows.groups(_fighter(name))
		var order: Array = Rows.GROUPS.map(func(group: Array) -> String: return group[0])
		var seen: Array = groups.map(func(group: Dictionary) -> String: return group.id)
		t.equal(seen, order.filter(func(id: String) -> bool: return seen.has(id)), "%s in order" % name)
		t.equal(seen.has("stances"), name == "shihou", "%s: a group it lacks is left out" % name)
	var standing: Array = Rows.groups(_fighter("itsuki"))[0].rows
	t.equal(standing.slice(0, 3).map(func(row: Dictionary) -> Array: return [row.name, row.indent]),
			[["First Wind", 0], ["Second Wind", 1], ["Falling Leaf", 2]], "follow-ups under the first")
	var sides: Array = Rows.groups(_fighter("shihou"))[1].rows
	var poke: int = sides.map(func(row: Dictionary) -> String: return row.name).find("Stone Poke")
	t.equal([sides[poke + 1].name, sides[poke + 1].indent, sides[poke + 1].timed],
			["Stone Rhythm", 1, true], "the timed second under its first")
	# Strikes to come: a follow-up elsewhere, and one from the staff's stance.
	var odd: Dictionary = _fighter("shihou").duplicate(true)
	var far: Dictionary = (odd.moves["Lazy Swing"] as Dictionary).duplicate()
	far.merge({"name": "Far Thing", "string": 2, "direction": "down", "follow": [], "rhythm": ""}, true)
	var high: Dictionary = (odd.moves["Circling Kick"] as Dictionary).duplicate()
	high.merge({"name": "High Thing", "string": 2, "follow": [], "rhythm": ""}, true)
	odd.moves[far.name] = far
	odd.moves[high.name] = high
	(odd.moves["Lazy Swing"].follow as Array).append(far.name)
	(odd.moves["Circling Kick"].follow as Array).append(high.name)
	var indents: Dictionary = {}
	for group: Dictionary in Rows.groups(odd):
		for row: Dictionary in group.rows:
			indents[row.name] = row.indent
	t.equal([indents["Far Thing"], indents["Circling Kick"], indents["High Thing"]], [0, 1, 2],
			"no indent under another group, and a step more under Perch")


func _words(t: Check) -> void:
	var pad: Dictionary = Presets.build("standard", 0).pad
	var keys: Dictionary = Presets.build("standard", 0).kb_solo
	var rows: Dictionary = {}
	for group: Dictionary in Rows.groups(_fighter("itsuki")) + Rows.groups(_fighter("shihou")):
		for row: Dictionary in group.rows:
			rows[row.name] = row
	for case: Array in [["Falling Leaf", "X, X, Y", "Square, Square, Triangle"],
			["Long Thrust", "Toward + Y", "Toward + Triangle"], ["Air Cut", "A, then X", "Cross, then Square"],
			["Slide", "Running + B", "Running + Circle"],
			["Stone Rhythm", "Toward + Y, then Y as it lands", "Toward + Triangle, then Triangle as it lands"],
			["False Step", "Down, Toward + B", "Down, Toward + Circle"],
			["Circling Kick", "On the staff: X", "On the staff: Square"],
			["Long Staff", "Hold X or Y", "Hold Square or Triangle"], ["Get up", "Lying: RT", "Lying: R2"],
			["Roll, one way", "Lying: Up", "Lying: Up"], ["Kick-up", "Lying: A", "Lying: Cross"],
			["Rising handspring", "Lying: A", "Lying: Cross"],
			["Final Stroke", "When offered, up close: Down, Toward + RB",
				"When offered, up close: Down, Toward + R1"]]:
		t.equal(Words.input(rows[case[0]], pad, "xbox"), case[1], case[0])
		t.equal(Words.input(rows[case[0]], pad, "playstation"), case[2], case[0] + " on a PlayStation pad")
	for case: Array in [["Guard", "Hold RT"], ["Low guard", "Hold Down + RT"],
			["Deflect", "Toward + RT, just before a blow lands"], ["Sidestep", "Tap Up or Down"],
			["Walk around", "Hold Up or Down"]]:
		t.equal(Words.input(rows[case[0]], pad, "xbox"), case[1], case[0])
		for labels: Array in [[pad, "playstation"], [pad, "nintendo"], [keys, "xbox"]]:
			var said: String = Words.input(rows[case[0]], labels[0], labels[1])
			t.ok(said.length() <= 45, "short enough: %s" % said)
	t.equal(Words.input(rows["Falling Leaf"], keys, "xbox"), "U, U, I", "and keys")
	t.equal([rows["Rising Moon"].height, rows["Rising Moon"].hit], ["mid", "launches"], "what it does")
	t.equal([rows["First Wind"].hit, rows["Gate Kick"].hit, rows["Passing Cut"].hit],
			["", "pushes away", ""], "an ordinary hit and a run past say nothing")


func _screen(t: Check) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var given: Array = [Presets.build("standard", 0).pad, "xbox"]
	var screen := MoveList.new()
	_root().add_child(screen)
	screen.open("shihou", func(_device: int) -> Array: return given)
	t.equal(screen.title.text, "<   Moves: Shihou   >", "it opens on the fighter asked for")
	for event: InputEvent in [Events.key(KEY_RIGHT, true), Events.button(JOY_BUTTON_LEFT_SHOULDER, true),
			Events.button(JOY_BUTTON_RIGHT_SHOULDER, true), Events.key(KEY_A, true)]:
		var was: String = screen.title.text
		screen._unhandled_input(event)
		t.ok(screen.title.text != was, "left, right and the shoulders change the fighter")
	# The way out is named as the rows are.
	var pad: Dictionary = given[0]
	for case: Array in [[pad, "xbox", "B"], [pad, "playstation", "Circle"], [pad, "nintendo", "B"],
			[Presets.build("standard", 0).kb_solo, "xbox", "Escape"], [pad, "xbox", "B"]]:
		given.assign([case[0], case[1]])
		screen._process(0.0)
		t.ok(screen.help.text.ends_with(" %s goes back." % case[2]), screen.help.text)
	# Every row of both, with the longest names of buttons there are.
	var shared: Array = [Presets.build("standard", 1).kb_shared, "xbox"]
	var both: Dictionary = Presets.build("standard", 1).pad.duplicate(true)
	for action: String in ["horizontal", "vertical", "energy"]:
		both[action] = [["btn:13", "btn:14"]]
	for labels: Array in [given, shared, [both, "playstation"]]:
		given.assign(labels)
		for turn: int in 2:
			screen._unhandled_input(Events.key(KEY_RIGHT, true))
			screen._process(0.0)
			await tree.process_frame
			var wide: float = 0.0
			var small: int = 100
			for line: Node in screen.table.get_children():
				wide = maxf(wide, (line as Control).get_combined_minimum_size().x)
				for label: Node in line.find_children("*", "Label", true, false) + [line]:
					if label is Label:
						small = mini(small, (label as Label).get_theme_font_size("font_size"))
			t.ok(wide <= MoveList.WIDTH, "nothing runs off the side: %d" % wide)
			t.ok(small >= 26, "nothing is smaller than 26: %d" % small)
			t.ok(screen.table.get_child_count() > 20, "%s has its rows" % screen.title.text)
	screen.scroller.scroll_vertical = 0
	screen._unhandled_input(Events.key(KEY_DOWN, true))
	t.equal(screen.scroller.scroll_vertical, MoveList.STEP, "down scrolls")
	screen._process(MoveList.WAIT + MoveList.REPEAT * 2.5)
	t.ok(screen.scroller.scroll_vertical >= MoveList.STEP * 3, "and goes on while held")
	screen._unhandled_input(Events.key(KEY_DOWN, false))
	var at: int = screen.scroller.scroll_vertical
	screen._process(1.0)
	t.equal(screen.scroller.scroll_vertical, at, "until let go")
	screen._unhandled_input(Events.axis(JOY_AXIS_LEFT_Y, -1.0))
	t.ok(screen.scroller.scroll_vertical < at, "a stick scrolls back")
	screen._unhandled_input(Events.axis(JOY_AXIS_LEFT_Y, 0.0))
	at = screen.scroller.scroll_vertical
	screen._process(1.0)
	t.equal(screen.scroller.scroll_vertical, at, "until it is let go")
	var left: Array = []
	screen.dismissed.connect(func() -> void: left.append(true))
	screen._unhandled_input(Events.key(KEY_ESCAPE, true))
	t.equal(left.size(), 1, "Escape leaves")
	_root().remove_child(screen)
	screen.queue_free()


func _menus(t: Check) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var front := Front.new()
	front.save_folder = Events.clean_folder("move_list")
	_root().add_child(front)
	front.menu.point_at("moves")
	front.choose("moves")
	t.ok(front.moves != null, "the first screen has the moves")
	front._unhandled_input(Events.key(KEY_DOWN, true))
	t.equal(front.menu.current(), "moves", "and the menu behind hears nothing")
	front.moves._unhandled_input(Events.key(KEY_ESCAPE, true))
	t.ok(front.moves == null and front.menu.current() == "moves", "Back returns to the row")
	front.fighters.chosen.assign(["itsuki", "shihou"])
	for mode: String in ["two", "computer", "practice", "lesson"]:
		front.start(mode)
		var game: Node = front.running
		var router: Object = game.hub_node.hub.router
		router.devices[0] = 3
		router.devices[1] = 5
		# The second player pauses, where there is one.
		if mode == "two":
			game._unhandled_input(Events.button(JOY_BUTTON_START, true, 5))
		else:
			game.open_controls()
		t.ok(game.menu._reader != null and game._menu_items().any(
				func(item: Array) -> bool: return item[0] == "moves"), "%s: the row" % mode)
		if mode == "practice":
			var ids: Array = game._menu_items().map(func(item: Array) -> String: return item[0])
			t.equal(ids.slice(ids.find("moves"), ids.find("moves") + 3), ["moves", "controls", "sound"],
					"Moves stands with Controls and Sound")
		game._on_chosen("moves", 0)
		t.ok(game.menu is MoveList, "%s: it opens" % mode)
		t.equal((game.menu as MoveList).title.text,
				"<   Moves: %s   >" % ("Shihou" if mode == "two" else "Itsuki"), "%s: whose" % mode)
		t.ok(game._is_waiting(), "%s: the match waits" % mode)
		game.menu._unhandled_input(Events.key(KEY_ESCAPE, true))
		t.ok(game.menu != null and not game.menu is MoveList and game.menu.list.current() == "moves"
				and game._is_waiting(), "%s: Back is the pause menu, still waiting" % mode)
		if mode == "practice":
			# The longest menu, with the longest note under it, stays on a 1080p screen.
			game.close_menu()
			game.open_controls()
			game.menu.show_items(game._menu_items(), "One\nTwo\nThree")
			await tree.process_frame
			var tall: float = (game.menu.list._column as Control).get_combined_minimum_size().y
			t.ok(tall <= 1080.0, "Free Practice's menu fits (%d)" % int(tall))
		front.back()
		await tree.process_frame
	_root().remove_child(front)
	front.queue_free()
	await tree.process_frame
