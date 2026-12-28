# Free Practice: no clock and no knockouts, a dummy that can record and repeat,
# and the fight explained on screen.
extends "res://modes/match_mode.gd"

const Fx := preload("res://sim/fx.gd")
const Reactions := preload("res://sim/reactions.gd")
const Relative := preload("res://modes/relative_words.gd")
const Recorder := preload("res://modes/practice/recorder.gd")
const Dummy := preload("res://modes/practice/dummy.gd")
const InputLog := preload("res://modes/practice/input_log.gd")
const PracticeMenu := preload("res://ui/practice_menu.gd")
const Overlay := preload("res://ui/practice_overlay.gd")

## Ticks a fighter must be able to act before health is whole again.
const REFILL_AFTER: int = 45
const RESET_KEY: int = KEY_1
const RECORD_KEY: int = KEY_2
const PLAY_KEY: int = KEY_3
const HELP_KEYS: String = "Start or Esc: practice menu     View or 1: reset     " \
		+ "R3 or 2: record     L3 or 3: play"
const SHOWN: Dictionary = {"inputs": "Last inputs", "combo": "Last combo",
	"recovery": "Who recovers first", "shapes": "Hit shapes"}

var recorder := Recorder.new()
var dummy := Dummy.new()
var input_log := InputLog.new()
var menu: PracticeMenu
var overlay: Overlay
var show: Dictionary = {"inputs": true, "combo": true, "recovery": true}
## The hits and damage of the last combo on the dummy.
var last_combo: Array[int] = [0, 0]
var _loop_chosen: bool = true
## What the player holds this tick, in screen directions.
var _held: int = 0
var _calm: Array[int] = [0, 0]


func _init() -> void:
	solo = true
	rounds = false


func _ready() -> void:
	super()
	if session == null:
		return
	overlay = Overlay.new()
	add_child(overlay)
	overlay.build()
	hud.show_clock(false)
	hud.set_title(0, "%s  (you)" % session.rules.fighters[0].name)
	hud.set_title(1, "%s  (dummy)" % session.rules.fighters[1].name)


func _words() -> Array:
	var words: Array = super()
	_held = words[0]
	var state: Dictionary = session.state
	var me: Dictionary = state.fighters[1]
	var other: Dictionary = state.fighters[0]
	if recorder.state == Recorder.RECORDING:
		# The player's own controller moves the dummy, and their fighter waits.
		var side: int = Relative.side_reading(_held, me, other, state.view)
		recorder.add(Relative.mirrored(_held, side))
		return [0, _held]
	if recorder.state == Recorder.PLAYING:
		words[1] = Relative.to_screen(recorder.next(), me, other, state.view)
	else:
		words[1] = dummy.word(state, session.rules)
	return words


func step(words: Array) -> void:
	var state: Dictionary = session.state
	# While recording, the player's presses are the ones going to the dummy.
	var who: int = 1 if recorder.state == Recorder.RECORDING else 0
	var side: int = Relative.side_reading(words[who], state.fighters[who], state.fighters[1 - who],
			state.view)
	input_log.add(Relative.mirrored(words[who], side))
	super(words)
	_keep_going()


# Changes made between ticks, which only practice does: the clock stands still,
# and health comes back a moment after a combo is over.
func _keep_going() -> void:
	var state: Dictionary = session.state
	state.clock = int(session.rules.movement.round_ticks)
	var whole: int = session.rules.movement.max_health
	var victim: Dictionary = state.fighters[1]
	if int(victim.combo_hits) > 0:
		last_combo = [victim.combo_hits, victim.combo_damage]
	for i: int in 2:
		var fighter: Dictionary = state.fighters[i]
		_calm[i] = 0 if Reactions.is_reaction(fighter.action) else _calm[i] + 1
		if _calm[i] >= REFILL_AFTER and int(fighter.health) < whole:
			fighter.health = whole
			hud.update(state)


## Both back to the middle, or against the wall the held direction points to.
func reset_positions(held: int = 0) -> void:
	var fresh: Dictionary = Match.new_state(session.rules)
	var half: int = int(session.rules.arena.start_distance) >> 1
	var inside: int = int(session.rules.arena.radius) - int(session.rules.movement.body_radius)
	var x: int = 0
	var z: int = 0
	if held & (InputWord.LEFT | InputWord.RIGHT) != 0:
		x = inside - half if held & InputWord.RIGHT != 0 else half - inside
	elif held & (InputWord.UP | InputWord.DOWN) != 0:
		# Up is away from the camera, which is toward -z at the start.
		z = Fx.isqrt(inside * inside - half * half) * (-1 if held & InputWord.UP != 0 else 1)
	for i: int in 2:
		fresh.fighters[i].x = x + (half if i == 1 else -half)
		fresh.fighters[i].z = z
	restart(fresh)
	state_reset()


## Forgets what hung on the last positions. A playback starts over.
func state_reset() -> void:
	if recorder.state == Recorder.RECORDING:
		recorder.stop()
	recorder.at = 0
	dummy.reset(session.rules)
	input_log.clear()
	last_combo = [0, 0]
	_calm = [0, 0]


func toggle_record() -> void:
	if recorder.state == Recorder.RECORDING:
		recorder.stop()
	else:
		recorder.record()


func toggle_play() -> void:
	if recorder.state == Recorder.PLAYING:
		recorder.stop()
	else:
		recorder.play(_loop_chosen)


func _unhandled_input(event: InputEvent) -> void:
	if view == null or controls != null or menu != null:
		return
	var key := event as InputEventKey
	var button := event as InputEventJoypadButton
	var code: int = key.physical_keycode if key != null and key.pressed and not key.echo else -1
	var pad: int = button.button_index if button != null and button.pressed else -1
	if code == RESET_KEY or pad == JOY_BUTTON_BACK:
		reset_positions(_held)
	elif code == RECORD_KEY or pad == JOY_BUTTON_RIGHT_STICK:
		toggle_record()
	elif code == PLAY_KEY or pad == JOY_BUTTON_LEFT_STICK:
		toggle_play()
	else:
		super(event)


## Start and Escape open the practice menu, which leads on to the controls.
func open_controls() -> void:
	if menu != null or controls != null or session == null:
		return
	menu = PracticeMenu.new()
	add_child(menu)
	menu.build()
	menu.chosen.connect(_on_chosen)
	menu.dismissed.connect(close_menu)
	menu.show_items(_menu_items())


func _menu_items() -> Array:
	var items: Array = [["dummy", "Dummy:  < %s >" % Dummy.TITLES[Dummy.KINDS.find(dummy.kind)]],
		["record", "Stop recording" if recorder.state == Recorder.RECORDING else "Record the dummy"],
		["once", "Play the recording once"], ["loop", "Play the recording on a loop"],
		["stop", "Stop the recording"], ["reset", "Reset positions"]]
	for id: String in SHOWN:
		var on: bool = view.debug.visible if id == "shapes" else show[id]
		items.append([id, "%s:  %s" % [SHOWN[id], "shown" if on else "hidden"]])
	items.append_array([["controls", "Controls"], ["first", "First screen"], ["resume", "Resume"]])
	return items


func _on_chosen(id: String, by: int) -> void:
	if id == "dummy":
		var at: int = posmod(Dummy.KINDS.find(dummy.kind) + (by if by != 0 else 1), Dummy.KINDS.size())
		dummy.use(Dummy.KINDS[at], session.rules)
		recorder.stop()
	elif id == "shapes":
		view.debug.visible = not view.debug.visible
	elif SHOWN.has(id):
		show[id] = not show[id]
	elif by != 0:
		return
	else:
		close_menu()
		match id:
			"record":
				toggle_record()
			"once", "loop":
				_loop_chosen = id == "loop"
				recorder.play(_loop_chosen)
			"stop":
				recorder.stop()
			"reset":
				reset_positions()
			"controls":
				super.open_controls()
			"first":
				left.emit.call_deferred()
		return
	menu.show_items(_menu_items())


func close_menu() -> void:
	if menu == null:
		return
	remove_child(menu)
	menu.queue_free()
	menu = null
	# As after the controls: what is still held from the menu does not attack.
	hub_node.hub.sample()
	_swallowed[0] = hub_node.hub.sample()[0] & _attack_buttons()


func _is_waiting() -> bool:
	return menu != null or super()


func help_line() -> String:
	return HELP_KEYS


func advantage_line() -> String:
	return ""


func _process(delta: float) -> void:
	super(delta)
	if overlay == null:
		return
	overlay.inputs.text = input_log.text() if show.inputs else ""
	overlay.combo.text = "Last combo: %d %s, %d damage" % [last_combo[0],
			"hit" if last_combo[0] == 1 else "hits", last_combo[1]] \
			if show.combo and last_combo[0] > 0 else ""
	overlay.recovery.text = advantage.text if show.recovery else ""
	overlay.status.text = status_text()


func status_text() -> String:
	match recorder.state:
		Recorder.RECORDING:
			return "Recording the dummy  %.1f of 10 s\nYou are moving the dummy" \
					% (recorder.frames.size() / 60.0)
		Recorder.PLAYING:
			return "Playing the recording" + (" on a loop" if recorder.looping else "")
	return ""
