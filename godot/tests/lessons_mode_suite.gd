# A Lesson as it is played: the hint, the demonstration and the signal after it,
# skipping, progress and the screens around it.
extends RefCounted

const Check := preload("res://tests/check.gd")
const FightCamera := preload("res://view/fight_camera.gd")
const LessonPanel := preload("res://ui/lesson_panel.gd")
const Front := preload("res://modes/front.gd")
const ComputerMatch := preload("res://modes/computer_match.gd")
const LessonMatch := preload("res://modes/lesson_match.gd")
const Progress := preload("res://modes/lessons/progress.gd")
const InputWord := preload("res://sim/input_word.gd")

const FOLDER: String = "user://lessons_mode_suite"

var _word: int = 0


func run(t: Check) -> void:
	DirAccess.make_dir_recursive_absolute(FOLDER)
	DirAccess.remove_absolute(Progress.path(FOLDER))
	var tree := Engine.get_main_loop() as SceneTree
	var front := Front.new()
	front.save_folder = FOLDER
	tree.root.add_child(front)
	front.choose("lessons")
	front.choose("itsuki")
	t.equal(front.menu.text_of("offense"), "Offense   0 of 7 done", "the list of Lessons")
	front.choose("back")
	t.equal(front.menu.current(), "itsuki", "back to the choice of the fighter")
	front.choose("back")
	t.equal(front.menu.current(), "lessons", "and back")
	front.choose("lessons")
	front.choose("itsuki")
	front.choose("offense")
	var game := front.running as LessonMatch
	game.hub_node.hub.folder = FOLDER
	game.input_source = func(player: int) -> int: return _word if player == 0 else 0
	game.go_to(0)
	_framing(t, game)
	_no_energy(t, game)
	_hint_and_watch(t, game)
	_finishing(t, game)
	_rebinding(t, game)
	_waiting_on_the_ground(t, game)
	_still_at_the_end(t, game)
	_leaving_says_where(t, game)
	front.back()
	t.equal(front.menu.current(), "defense", "the list points at the Lesson last played")
	front.choose("offense")
	t.equal((front.running as LessonMatch).lesson_id, "offense", "a Lesson opens again")
	front.back()
	front._start_asked_for(["--mode=lesson", "--lesson=juggling", "--level=hard"])
	t.equal((front.running as LessonMatch).lesson_id, "juggling", "asked for by name, beside a level")
	front.back()
	front._start_asked_for(["--mode=computer", "--lesson=movement"])
	t.equal((front.running as ComputerMatch).level, "normal", "a Lesson's name is no level")
	tree.root.remove_child(front)
	front.queue_free()
	DirAccess.remove_absolute(Progress.path(FOLDER))


func _steps(game: LessonMatch, count: int, word: int = 0) -> void:
	_word = word
	for i: int in count:
		game.step(game._words())
	_word = 0


# The camera keeps the floor above the words, and a raised head in the picture.
func _framing(t: Check, game: LessonMatch) -> void:
	t.equal(game.view.camera().get("covered"), LessonPanel.COVERS, "a Lesson frames above its words")
	t.ok(game.prompt.from_top > 0.0, "the Final Stroke's prompt is not under them either")
	var camera := FightCamera.new()
	game.add_child(camera)
	var size := Vector2(1920, 1080)
	var box_top: float = size.y * 0.7
	# Standing, one up on a staff, and one launched: the height framed by, and
	# how much higher than it the highest head's fighter may be.
	for case: Array in [[0.0, 0.0, 0.0], [0.6, 0.6, 0.6], [0.0, 1.25, 0.0], [0.0, 2.5, 0.0]]:
		var first := Vector3(-0.9, case[0], 0.0)
		var second := Vector3(0.9, case[1], 0.0)
		camera.above = case[2]
		camera.covered = 0.0
		camera.place(first, second, 0.0, size)
		var plain: Transform3D = camera.transform
		camera.covered = LessonPanel.COVERS
		camera.place(first, second, 0.0, size)
		var framed: Transform3D = camera.transform
		t.ok(not framed.is_equal_approx(plain), "%s: covered, the picture moves" % [case])
		camera.covered = 0.0
		camera.place(first, second, 0.0, size)
		t.equal(camera.transform, plain, "%s: uncovered again, as before" % [case])
		# Two standing 1.8 m apart, as the camera without any of this stands.
		if case == [0.0, 0.0, 0.0]:
			t.ok(plain.origin.is_equal_approx(Vector3(0.0, 2.25, 6.5)) and (-plain.basis.z)
					.is_equal_approx(Vector3(0.0, -1.3, -6.5).normalized()), "uncovered: %s" % plain)
		camera.covered = LessonPanel.COVERS
		camera.place(first, second, 0.0, size)
		var floor_at: float = _down(camera, Vector3.ZERO, size)
		var head: float = _down(camera,
				Vector3.UP * (maxf(case[0], case[1]) + float(case[2]) + FightCamera.CROWN), size)
		t.ok(floor_at < box_top, "%s: the floor at %d stands above the words" % [case, floor_at])
		t.ok(head > 0.0, "%s: the head at %d is in the picture" % [case, head])
	camera.queue_free()


# How far down the picture a point is, in pixels.
func _down(camera: Camera3D, point: Vector3, size: Vector2) -> float:
	var local: Vector3 = camera.transform.affine_inverse() * point
	return (1.0 - local.y / (-local.z * tan(deg_to_rad(camera.fov) * 0.5))) * 0.5 * size.y


# Energy and Ultimate wait for their own Lesson, and so does their bar.
func _no_energy(t: Check, game: LessonMatch) -> void:
	var energy: int = game.session.state.fighters[0].energy
	_steps(game, 20, InputWord.ENERGY)
	_steps(game, 20, InputWord.ULTIMATE)
	var now: Dictionary = game.session.state.fighters[0]
	t.equal([now.attack, now.energy, now.denied], ["", energy, 0], "they do nothing")
	t.ok(game.hud._energy.all(func(bar: Control) -> bool: return not bar.visible), "no bar")


# A miss: a straight cut where a wide one is asked for.
func _miss(game: LessonMatch) -> void:
	_steps(game, 2, InputWord.VERTICAL)
	_steps(game, 100)


func _hint_and_watch(t: Check, game: LessonMatch) -> void:
	for i: int in 2:
		_miss(game)
	t.equal(game.message, "", "two misses say nothing")
	_miss(game)
	t.equal(game.message, "That was Straight Cut. Check the buttons above.", "three say why")
	game._process(0.0)
	t.equal(game.panel.say.text, game.message, "on screen")
	for i: int in 2:
		_miss(game)
	t.equal(game.phase, LessonMatch.PLAY, "five do not show it yet")
	_steps(game, 2, InputWord.VERTICAL)
	for i: int in 100:
		if game.phase != LessonMatch.PLAY:
			break
		_steps(game, 1)
	t.equal(game.phase, LessonMatch.WATCH, "six show it")
	_steps(game, 30)
	var swung: bool = game.session.state.fighters[0].attack != ""
	t.ok(game.phase == LessonMatch.WATCH and swung, "their own fighter does the move")
	_steps(game, 1, InputWord.VERTICAL)
	t.equal([game.phase, game.message], [LessonMatch.READY, "Your turn!"], "an attack button skips")
	_steps(game, 1, InputWord.VERTICAL)
	t.equal(game.session.state.fighters[0].attack, "", "and that press attacks nothing")
	_steps(game, LessonMatch.READY_TICKS)
	t.equal([game.phase, game.tracker.done], [LessonMatch.PLAY, 0], "then it is the player's turn")
	game.watch()
	_steps(game, game._show.size())
	t.equal(game.phase, LessonMatch.READY, "watched to the end, the signal comes too")
	t.equal(game.tracker.done, 0, "what was shown does not count")
	_steps(game, LessonMatch.READY_TICKS)


# Changing the controls changes what the Lesson shows.
func _rebinding(t: Check, game: LessonMatch) -> void:
	game.go_to(0)
	game._process(0.0)
	var before: String = game.panel.task.text
	for layout: String in game.hub_node.hub.profiles[0].layouts:
		game.hub_node.hub.profiles[0].assign(layout, "guard", ["key:80"] if layout != "pad" \
				else ["btn:7"], false, false)
	game._process(0.0)
	t.ok(game.panel.task.text != before, "the new button is shown: " + game.panel.task.text)


func _waiting_on_the_ground(t: Check, game: LessonMatch) -> void:
	var tried: int = 0
	for at: int in game.lesson.steps.size():
		var step: Dictionary = game.lesson.steps[at]
		if not step.get("lying", false):
			continue
		tried += 1
		game.go_to(at)
		_steps(game, 400)
		t.equal(game.session.state.fighters[0].action, "lie", step.id + " waits for the player")
		var press: int = {"roll": InputWord.UP, "rise": InputWord.GUARD,
				"spring": InputWord.JUMP}[step.id]
		_steps(game, 2, press)
		_steps(game, 30, press if step.id == "rise" else 0)
		t.equal(game.tracker.done, 1, step.id + " can then be done")
	t.equal(tried, 3, "all three knocked-down steps were tried")
	_pressed_early(t, game)


# Jump pressed on the "Your turn!" signal and kept down counts as play begins.
func _pressed_early(t: Check, game: LessonMatch) -> void:
	for at: int in game.lesson.steps.size():
		if game.lesson.steps[at].id != "spring":
			continue
		game.go_to(at)
		game.watch()
		_steps(game, game._show.size() + LessonMatch.READY_TICKS - 5)
		t.equal(game.phase, LessonMatch.READY, "the signal is still up")
		_steps(game, 40, InputWord.JUMP)
		t.equal(game.tracker.done, 1, "a Jump pressed a little early is counted")


func _leaving_says_where(t: Check, game: LessonMatch) -> void:
	game.go_to(0)
	game.open_controls()
	t.equal(game.menu.list.text_of("first"), "Back to Lessons", "the menu says where it leads")
	game._on_chosen("controls", 0)
	t.equal(game.controls.view.buttons["menu"].text, "Back to Lessons", "and so do the controls")
	game.close_controls()
	game.close_menu()


# The last success ends the step where it stands, though the two have drifted and
# a moment of nothing would otherwise put them back.
func _still_at_the_end(t: Check, game: LessonMatch) -> void:
	game.go_to(0)
	_steps(game, 1)
	var fighters: Array = game.session.state.fighters
	fighters[0].x = -30000
	fighters[1].x = 30000
	game.tracker.done = int(game.step_data().times) - 1
	game._rest = LessonMatch.REST - 1
	game._observed([{"kind": "block", "who": 1, "move": game.step_data().goal.move}], [0, 0])
	t.equal([game.phase, game.session.state.fighters[0].x], [LessonMatch.DONE, -30000],
			"nobody jumps at Step done")


func _finishing(t: Check, game: LessonMatch) -> void:
	for i: int in 3:
		_steps(game, 2, InputWord.HORIZONTAL)
		_steps(game, 100)
	t.ok(Progress.read(FOLDER).has("offense/cut"), "a finished step is remembered")
	_steps(game, LessonMatch.DONE_TICKS)
	t.equal(game.at, 1, "and the next one comes")
	game.open_controls()
	t.equal(game.menu.list.current(), "resume", "the lesson menu starts at Resume")
	game._on_chosen("skip", 0)
	t.equal(game.at, 2, "a step can be skipped")
	game.open_controls()
	game._on_chosen("previous", 0)
	t.equal(game.at, 1, "and gone back to")
	game.go_to(game.lesson.steps.size() - 1)
	game.open_controls()
	game._on_chosen("skip", 0)
	t.equal(game.phase, LessonMatch.FINISHED, "after the last step it is finished")
	game.menu.dismissed.emit()
	t.ok(game.menu != null, "the finished screen stays")
	t.equal(game.menu.list.current(), "onward", "offering the next Lesson")
	game._on_chosen("onward", 0)
	t.equal([game.lesson_id, game.at, game.phase], ["defense", 0, LessonMatch.PLAY], "which begins")
