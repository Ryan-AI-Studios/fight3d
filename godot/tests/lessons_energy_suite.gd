# Both fighters' Energy Lessons played through the Lesson itself, each step's
# demonstration pressed as the player's own: the bar, the scenes and the steps
# that follow one another.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Stage := preload("res://modes/lessons/stage.gd")
const Relative := preload("res://modes/relative_words.gd")
const Progress := preload("res://modes/lessons/progress.gd")
const Front := preload("res://modes/front.gd")
const LessonMatch := preload("res://modes/lesson_match.gd")
const Events := preload("res://tests/input_events.gd")

## Long enough after a demonstration for a scene to play out and a bar to refill.
const WAIT: int = 700

var _word: int = 0


func run(t: Check) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var folder: String = Events.clean_folder("lessons_energy")
	DirAccess.make_dir_recursive_absolute(folder)
	var front := Front.new()
	front.save_folder = folder
	tree.root.add_child(front)
	for id: String in ["energy", "shihou_energy"]:
		front.start("lesson", id)
		var game := front.running as LessonMatch
		game.hub_node.hub.folder = folder
		game.input_source = func(player: int) -> int: return _word if player == 0 else 0
		for at: int in game.lesson.steps.size():
			_step(t, game, at, folder)
		t.equal(game.hud.banner_text(), "You win the match", id + " closes as a match does")
		# The offer set up anew shows nothing of the last stroke.
		game.go_to(game.lesson.steps.size() - 1)
		game.view.final.after.became = "struck"
		game.set_up()
		t.equal(game.view.final.after.became, "", id + " forgets the stroke before")
		front.back()
	await tree.process_frame
	tree.root.remove_child(front)
	front.queue_free()
	await tree.process_frame


func _step(t: Check, game: LessonMatch, at: int, folder: String) -> void:
	game.go_to(at)
	var step: Dictionary = game.step_data()
	var name: String = "%s %s" % [game.lesson.id, step.id]
	var key: String = "%s/%s" % [game.lesson.id, step.id]
	var show: Array[int] = Stage.frames(step.show, game.session.rules)
	var tries: int = 0
	var emptied: bool = false
	var scene: int = 0
	while tries < int(step.times) + 2 and not Progress.read(folder).has(key):
		tries += 1
		for i: int in show.size() + WAIT:
			var state: Dictionary = game.session.state
			_word = Relative.to_screen(show[i], state.fighters[0], state.fighters[1], state.view) \
					if i < show.size() else 0
			var energy: int = state.fighters[0].energy
			scene = state.scene_left
			game.step(game._words())
			if game.at != at or game.phase == LessonMatch.FINISHED:
				break
			emptied = emptied or step.id == "fill" and int(game.session.state.fighters[0].energy) < energy
	_word = 0
	t.equal(tries, int(step.times), name + " is done in as many tries as it asks")
	t.ok(not emptied, name + " keeps what the hits have filled")
	t.ok(scene == 0, "%s moves on only after its scene, not %d ticks into it" % [name, scene])
