# "Load numbers again" in Free Practice: a changed number is taken at once by the
# simulation, the drawing and the bars, a refused one changes nothing, and a
# changed reach says that the arms want saving through the table.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Loader := preload("res://data/loader.gd")
const PracticeMatch := preload("res://modes/practice_match.gd")
const MatchMode := preload("res://modes/match_mode.gd")
const LessonMatch := preload("res://modes/lesson_match.gd")
const TurnPlan := preload("res://view/model/turn_plan.gd")
const COPY: String = "user://reload_data"


func run(t: Check) -> void:
	var home: String = Loader.home
	for file: String in ["arena", "movement", "combat", "fighters/itsuki", "moves/itsuki"]:
		DirAccess.make_dir_recursive_absolute(COPY.path_join(file).get_base_dir())
		DirAccess.copy_absolute(home.path_join(file + ".json"), COPY.path_join(file + ".json"))
	Loader.home = COPY
	# Reloading reads the game's own turns: the run's are put back afterwards.
	var turns: Dictionary = TurnPlan.TURNS
	var tree := Engine.get_main_loop() as SceneTree
	var game := PracticeMatch.new()
	tree.root.add_child(game)
	game.set_physics_process(false)
	_reload(t, game)
	tree.root.remove_child(game)
	game.queue_free()
	Loader.home = home
	TurnPlan.TURNS = turns
	_elsewhere(t)
	await tree.process_frame


# Matches and lessons play on the numbers they started with.
func _elsewhere(t: RefCounted) -> void:
	for mode: Node in [MatchMode.new(), LessonMatch.new()]:
		var ids: Array = (mode.call("_menu_items") as Array).map(func(item: Array) -> String: return item[0])
		t.ok(not ids.has("reload"), "a match or a lesson has no row for it")
		mode.free()


# Chooses the row in the open menu; returns what the menu then says, "" if closed.
func _choose(game: PracticeMatch) -> String:
	game.open_controls()
	game._on_chosen("reload", 0)
	if game.menu == null:
		return ""
	var said: String = ""
	for label: Node in game.menu.find_children("*", "Label", true, false):
		said += (label as Label).text + "\n"
	game.close_menu()
	return said


func _edit(file: String, from: String, to: String) -> void:
	var path: String = COPY.path_join(file)
	var text: String = FileAccess.get_file_as_string(path)
	var cut: int = text.find("\"name\": \"Straight Cut\"") if file.begins_with("moves") else 0
	var at: int = text.find(from, cut)
	FileAccess.open(path, FileAccess.WRITE).store_string(
			text.substr(0, at) + to + text.substr(at + from.length()))


func _number(game: PracticeMatch, field: String) -> int:
	return int(game.session.rules.fighters[0].moves["Straight Cut"][field])


func _reload(t: Check, game: PracticeMatch) -> void:
	var damage: int = _number(game, "damage")
	var reach: int = _number(game, "reach")
	var said: String = _choose(game)
	_edit("moves/itsuki.json", "\"damage\": %d," % damage, "\"damage\": %d," % (damage + 5))
	var health: int = game.session.rules.fighters[0].health
	_edit("fighters/itsuki.json", "\"health\": %d" % health, "\"health\": %d" % (health + 200))
	t.equal(_choose(game), said, "a changed damage says nothing more")
	t.equal(_number(game, "damage"), damage + 5, "and is taken")
	t.equal(int(game.view.rules().fighters[0].moves["Straight Cut"].damage), damage + 5, "by the drawing too")
	t.equal(game.session.state.fighters[0].health, health + 200, "a changed health fills the bar")
	t.equal(int(game.hud.get("_max_health")[0]), health + 200, "and the bar is that long")
	t.equal(int(game.session.rules.combat.endless), 1, "and it is still practice")
	_edit("moves/itsuki.json", "\"live\": ", "\"live\": x")
	t.ok("Not loaded" in _choose(game), "a file that cannot be read says why")
	t.equal(_number(game, "damage"), damage + 5, "and the old numbers stay")
	_edit("moves/itsuki.json", "\"live\": x", "\"live\": ")
	_edit("moves/itsuki.json", "\"reach_cm\": %d," % (reach / 100), "\"reach_cm\": %d," % (reach / 100 + 60))
	t.ok("Straight Cut" in _choose(game), "a changed reach names the cut whose arms want saving")
