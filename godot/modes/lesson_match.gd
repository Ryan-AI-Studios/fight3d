# One Lesson: Free Practice's dummy playing what a step sets up, and the step
# judged by what the player does. The rules of the fight are Free Practice's.
extends "res://modes/practice_match.gd"

const Books := preload("res://modes/lessons/books.gd")
const Stage := preload("res://modes/lessons/stage.gd")
const Tracker := preload("res://modes/lessons/tracker.gd")
const Words := preload("res://modes/lessons/words.gd")
const Progress := preload("res://modes/lessons/progress.gd")
const LessonPanel := preload("res://ui/lesson_panel.gd")

enum {PLAY, DONE, WATCH, READY, FINISHED}

## Leaving a Lesson leads to the list of them, and says so.
const LEAVE: String = "Back to Lessons"
## Misses in a row before the hint, and again before the step is shown.
const MISSES: int = 3
## Ticks a finished step stays up, and the signal before control comes back.
const DONE_TICKS: int = 90
const READY_TICKS: int = 75
## Quiet ticks before the two are put back, and how far from the step's gap.
const REST: int = 40
const ADRIFT: int = 3000
const SKIP: int = InputWord.HORIZONTAL | InputWord.VERTICAL | InputWord.KICK | InputWord.THROW

## Which Lesson, set before the scene starts, and the Lessons it is one of.
var lesson_id: String = "movement"
var lesson: Dictionary
var book: Array = []
var at: int = 0
var phase: int = PLAY
var tracker: Tracker
var panel: LessonPanel
var message: String = ""
var _misses: int = 0
var _left_ticks: int = 0
var _show: Array[int] = []
var _shown: int = 0
var _rest: int = 0
var _last_real: int = 0


func _ready() -> void:
	var pupil: String = Books.pupil_of(lesson_id)
	fighters.assign([pupil, Books.DUMMY])
	book = Books.lessons(pupil)
	super()
	if session == null:
		return
	lesson = book.filter(func(each: Dictionary) -> bool: return each.id == lesson_id)[0]
	panel = LessonPanel.new()
	add_child(panel)
	panel.build()
	hud.set_speakers(["You", "The dummy"])
	hud.hide_energy()
	# The floor under both stands above the words.
	view.camera().set("covered", LessonPanel.COVERS)
	prompt.from_top = 150.0
	show = {"inputs": false, "combo": false, "recovery": false}
	go_to(Progress.next_step(lesson, Progress.read(hub_node.hub.folder)))


func step_data() -> Dictionary:
	return lesson.steps[at]


func go_to(index: int) -> void:
	at = clampi(index, 0, lesson.steps.size() - 1)
	tracker = Tracker.new(step_data(), session.rules)
	_misses = 0
	message = ""
	phase = PLAY
	set_up()


## The two back where the step begins, and the dummy at the start of its loop.
func set_up() -> void:
	restart(Stage.start(step_data(), session.rules))
	view.final.after.clear() # No round opens here to forget a stroke.
	hud.set_energy_shown(0, step_data().get("energy", false))
	if step_data().get("offered", false): # So that the closing says the match is won.
		hud.update(session.state, [{"kind": "final_offer", "who": 0}])
	recorder.frames = Stage.frames(step_data().get("dummy", Books.Itsuki.STAND), session.rules)
	recorder.play(true)
	tracker.restart()
	_rest = 0


## The player's own fighter does the step, from its start.
func watch() -> void:
	set_up()
	phase = WATCH
	_show = Stage.frames(step_data().show, session.rules)
	_shown = 0
	_misses = 0
	message = "Watch your fighter.  Press an attack button to skip."


func _ready_again() -> void:
	set_up()
	phase = READY
	_left_ticks = READY_TICKS
	message = "Your turn!"
	sounds.player.play("round_opens", 8, get_viewport().get_visible_rect().size * 0.5)


func _words() -> Array:
	var words: Array = super()
	var real: int = words[0]
	var pressed: int = real & ~_last_real
	_last_real = real
	if phase == WATCH:
		if pressed & SKIP != 0:
			# The press that skips attacks nothing.
			_swallowed[0] = real & _attack_buttons()
			_ready_again()
			return [0, 0]
		var state: Dictionary = session.state
		words[0] = Relative.to_screen(_show[_shown], state.fighters[0], state.fighters[1], state.view) \
				if _shown < _show.size() else 0
	elif phase != PLAY:
		words[0] = 0
		if phase != DONE:
			words[1] = 0
	return words.map(func(word: int) -> int: return Stage.taken(step_data(), word))


func _observed(events: Array, words: Array) -> void:
	Stage.hold_bar(step_data(), session.state)
	match phase:
		PLAY:
			_judge(events, words[0])
			# Not on the tick the step ends: nobody jumps at "Step done!".
			if phase == PLAY:
				if Stage.tend(step_data(), session.state, session.rules, _last_real == 0):
					set_up()
				_put_back()
		WATCH:
			_shown += 1
			if _shown >= _show.size():
				_ready_again()
		READY:
			_left_ticks -= 1
			if _left_ticks <= 0:
				phase = PLAY
				message = ""
				set_up()
				tracker.clean()
		DONE:
			# A scene that earned the step plays out first.
			_left_ticks -= int(int(session.state.scene_left) == 0)
			if _left_ticks <= 0:
				_next()


func _judge(events: Array, word: int) -> void:
	var result: String = tracker.observe(events, session.state, word)
	if result == "success":
		_misses = 0
		var praise: String = step_data().get("praise", "")
		message = ("Step done!" if tracker.finished() else "Good!") + ("  " + praise).rstrip(" ")
		if tracker.finished():
			Progress.finish(hub_node.hub.folder, "%s/%s" % [lesson.id, step_data().id])
			phase = DONE
			_left_ticks = DONE_TICKS
	elif result != "":
		_misses += 1
		if _misses == MISSES:
			message = Words.hint(step_data(), result).replace("{move}", tracker.came)
		elif _misses >= MISSES * 2:
			watch()


# After a while with nothing going on, two who have drifted, or one who was to
# lie there and is up, are put back.
func _put_back() -> void:
	_rest = 0 if _last_real != 0 or Stage.going(session.state) else _rest + 1
	if _rest < REST:
		return
	if Stage.drifted(step_data(), session.state, session.rules, ADRIFT):
		var filled: int = session.state.fighters[0].energy
		set_up()
		session.state.fighters[0].energy = filled
	Stage.refill(step_data(), session.state, session.rules) # One that hits fill is kept.
	_rest = 0


func _next() -> void:
	if at + 1 < lesson.steps.size():
		go_to(at + 1)
		return
	phase = FINISHED
	message = ""
	open_controls()


func _menu_note() -> String:
	return "" if phase == FINISHED else "B, Start or Escape goes back to the fight."


func show_controls() -> void:
	super()
	if controls != null:
		controls.view.titles["menu"] = LEAVE
		controls.view.refresh()


func _menu_items() -> Array:
	if phase == FINISHED:
		var items: Array = [["again", "Practice it again"], ["first", LEAVE]]
		if _following() != "":
			items.push_front(["onward", "Next Lesson"])
		return items
	return [["resume", "Resume"], ["moves", "Moves"], ["watch", "Show me"],
		["restart", "Start this step again"], ["skip", "Skip this step"], ["previous", "Go back a step"],
		["controls", "Controls"], ["sound", "Sound"], ["picture", "Picture"],
		["first", LEAVE]]


func _following() -> String:
	var next: int = book.find(lesson) + 1
	return book[next].id if next < book.size() else ""


func _on_chosen(id: String, by: int) -> void:
	if by != 0:
		return
	close_menu()
	match id:
		"watch":
			watch()
		"restart":
			go_to(at)
		"skip":
			_next()
		"previous":
			go_to(at - 1)
		"again":
			go_to(0)
		"onward":
			lesson_id = _following()
			lesson = book[book.find(lesson) + 1]
			go_to(0)
		"controls":
			show_controls()
		"moves":
			open_moves()
		"sound", "picture":
			open_settings(id)
		"first":
			left.emit.call_deferred()


# The finished screen is left by one of its choices, not by closing it.
func _on_dismissed() -> void:
	if phase != FINISHED:
		close_menu()


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	var button := event as InputEventJoypadButton
	# Practice's own keys for resetting and recording do nothing in a Lesson.
	if (key != null and key.physical_keycode in [RESET_KEY, RECORD_KEY, PLAY_KEY]) \
			or (button != null and button.button_index in [JOY_BUTTON_BACK,
			JOY_BUTTON_RIGHT_STICK, JOY_BUTTON_LEFT_STICK]):
		return
	super(event)


func help_line() -> String:
	return "Start or Esc: lesson menu     " + Picture.flash_key(effects.effects.reduced_flash)


func status_text() -> String:
	return ""


## Where special moves are named elsewhere, a Lesson's own words stand.
func advantage_line() -> String:
	return ""


func _process(delta: float) -> void:
	super(delta)
	if panel == null:
		return
	var held: Array = Words.held_by(hub_node.hub)
	# Out of the way of a menu, the controls, "Paused" and a scene. "Finished" stays.
	panel.visible = controls == null and (menu == null or phase == FINISHED) \
			and (int(session.state.scene_left) == 0 or phase == FINISHED) \
			and not hub_node.hub.router.lost.has(true) \
			and hub_node.hub.router.devices[0] != Router.NONE
	panel.heading.text = "%s   %d of %d" % [lesson.title, at + 1, lesson.steps.size()]
	panel.task.text = Words.fill(step_data().text, hub_node.hub, held[0], held[1])
	panel.count.text = "Done %d of %d" % [tracker.done, int(step_data().times)]
	panel.say.text = Words.fill(message, hub_node.hub, held[0], held[1])
	if phase == FINISHED:
		panel.task.text = "%s finished!" % lesson.title
		panel.count.text = ""
