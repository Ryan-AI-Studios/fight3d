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
## Well past the pause after which the arena would fill a bar by itself.
const READING: int = 200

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
	_practice(t, front)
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
	var full: int = int(game.session.rules.combat.energy_segment) \
			* int(game.session.rules.combat.energy_segments)
	# The task is read first: the arena must not hold the bar full by then.
	var offered: Variant = game.session
	var begins: int = game.session.state.fighters[0].energy
	var kept: bool = true
	for i: int in READING:
		game.step(game._words())
		kept = kept and int(game.session.state.fighters[0].energy) == begins
	t.equal(begins, 0 if step.id == "fill" else full, name + " begins with")
	t.ok(kept, name + " keeps it however long the task is read")
	if step.id in ["beam", "breath", "echo", "ultimate"]:
		_wasted(t, game, at, show, full)
	if step.get("offered", false):
		t.ok(game.session == offered, name + " offers once while it is read")
	var lowest: int = full
	var filled_early: bool = false
	while tries < int(step.times) + 2 and not Progress.read(folder).has(key):
		tries += 1
		for i: int in show.size() + WAIT:
			var state: Dictionary = game.session.state
			_word = Relative.to_screen(show[i], state.fighters[0], state.fighters[1], state.view) \
					if i < show.size() else 0
			var energy: int = state.fighters[0].energy
			# Kept: moving on starts a new fight, and this one holds the tick's scene.
			var fought: Variant = game.session
			game.step(game._words())
			scene = fought.state.scene_left
			if game.at != at or game.phase == LessonMatch.FINISHED:
				break
			var now: int = game.session.state.fighters[0].energy
			lowest = mini(lowest, now)
			filled_early = filled_early or lowest < full and now == full \
					and Stage.going(game.session.state)
			emptied = emptied or step.id == "fill" and int(game.session.state.fighters[0].energy) < energy
	_word = 0
	if step.id in ["beam", "breath", "echo", "ultimate"]:
		t.ok(lowest < full, "%s spends from the bar where it is seen: %d" % [name, lowest])
		t.ok(not filled_early, name + " fills it again only once all is still")
	if step.id == "fill":
		game.go_to(at)
		game.watch()
		var most: int = 0
		for i: int in show.size() - 1:
			game.step(game._words())
			most = maxi(most, game.session.state.fighters[0].energy)
		t.ok(most < full, "%s shown fills by hits alone: %d" % [name, most])
	t.equal(tries, int(step.times), name + " is done in as many tries as it asks")
	t.ok(not emptied, name + " keeps what the hits have filled")
	t.ok(scene == 0, "%s moves on only after its scene, not %d ticks into it" % [name, scene])


# A try thrown away: the dummy guards it. The bar goes down, and comes back.
func _wasted(t: Check, game: LessonMatch, at: int, show: Array[int], full: int) -> void:
	var name: String = "%s %s" % [game.lesson.id, game.step_data().id]
	game.recorder.frames = Stage.frames([["guard", 30]])
	game.recorder.play(true)
	var lowest: int = full
	for i: int in show.size() + WAIT:
		var state: Dictionary = game.session.state
		_word = Relative.to_screen(show[i], state.fighters[0], state.fighters[1], state.view) \
				if i < show.size() else 0
		game.step(game._words())
		lowest = mini(lowest, int(game.session.state.fighters[0].energy))
	_word = 0
	t.ok(lowest < full, "%s, wasted: the bar goes down to %d" % [name, lowest])
	t.equal([game.session.state.fighters[0].energy, game.tracker.done], [full, 0],
			name + ", wasted: full again, and nothing counted")
	game.go_to(at)


# Free Practice, left a Lesson for, fills a bar and health as it did.
func _practice(t: Check, front: Front) -> void:
	front.start("practice")
	var game: Variant = front.running
	game.input_source = func(_player: int) -> int: return 0
	var fighter: Dictionary = game.session.state.fighters[0]
	var health: int = fighter.health
	fighter.energy = 0
	fighter.health = 1
	for i: int in READING:
		game.step(game._words())
	var full: int = int(game.session.rules.combat.energy_segment) \
			* int(game.session.rules.combat.energy_segments)
	fighter = game.session.state.fighters[0]
	t.equal([fighter.energy, fighter.health], [full, health], "Free Practice still refills")
	front.back()
