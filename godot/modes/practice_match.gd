# Free Practice: no clock and no knockouts, a dummy that can record and repeat,
# and the fight explained on screen.
extends "res://modes/match_mode.gd"

const Fx := preload("res://sim/fx.gd")
const Relative := preload("res://modes/relative_words.gd")
const Recorder := preload("res://modes/practice/recorder.gd")
const Actions := preload("res://sim/actions.gd")
const Dummy := preload("res://modes/practice/dummy.gd")
const InputLog := preload("res://modes/practice/input_log.gd")
const Overlay := preload("res://ui/practice_overlay.gd")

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
var overlay: Overlay
var show: Dictionary = {"inputs": true, "combo": true, "recovery": true}
## The presses a fighter may lack a move for: its input, and what is said.
const MISSING: Dictionary = {
	InputWord.KICK: ["away K", "Away and Kick does nothing yet"],
	InputWord.ENERGY: ["away E", "Away and Energy does nothing yet"],
}

## The hits and damage of the last combo on the dummy.
var last_combo: Array[int] = [0, 0]
var _loop_chosen: bool = true
## What the player holds this tick, in screen directions.
var _held: int = 0
## Whether this tick's word went into the recording, the last of a full one too.
var _recorded: bool = false
## Seconds left of the line that says a move is not in the game, and the line.
var _missing: float = 0.0
var _missing_line: String = ""
var _pressing: int = 0


func _init() -> void:
	solo = true
	asks_before_leaving = false


# No rounds, clock or knockouts, and health that comes back: the simulation's
# own setting, so that a practice replays like any match.
func _match_rules(rules: Dictionary) -> Dictionary:
	var practice: Dictionary = rules.duplicate(true)
	practice.combat.endless = 1
	return practice


func _start_state(rules: Dictionary) -> Dictionary:
	return Match.new_state(rules)


func _ready() -> void:
	super()
	if session == null:
		return
	overlay = Overlay.new()
	add_child(overlay)
	overlay.build()
	hud.show_clock(false)
	hud.show_rounds(false)
	hud.set_speakers(["You", "The dummy"])
	hud.set_title(0, "%s  (you)" % session.rules.fighters[0].name)
	hud.set_title(1, "%s  (dummy)" % session.rules.fighters[1].name)


func _words() -> Array:
	var words: Array = super()
	_held = words[0]
	var state: Dictionary = session.state
	var me: Dictionary = state.fighters[1]
	var other: Dictionary = state.fighters[0]
	_recorded = recorder.state == Recorder.RECORDING
	if _recorded:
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
	var who: int = 1 if _recorded else 0
	var side: int = Relative.side_reading(words[who], state.fighters[who], state.fighters[1 - who],
			state.view)
	var pressed: int = Relative.mirrored(words[who], side)
	input_log.add(pressed)
	_notice_missing(who, pressed)
	super(words)
	_recorded = false
	var victim: Dictionary = session.state.fighters[1]
	if int(victim.combo_hits) > 0:
		last_combo = [victim.combo_hits, victim.combo_damage]


# A press whose move the fighter does not have yet would otherwise seem lost.
func _notice_missing(who: int, pressed: int) -> void:
	var fighter: Dictionary = session.state.fighters[who]
	var lacks: Array = session.rules.fighters[fighter.who].get("not_yet", [])
	# Only the player's own press with nothing recording or playing, the last tick
	# of a recording included; in the air the same kick is the Air Kick.
	var said: bool = recorder.state == Recorder.IDLE and not _recorded \
			and not [Actions.TAKEOFF, Actions.AIR].has(fighter.action)
	for button: int in MISSING:
		var fresh: bool = pressed & button != 0 and _pressing & button == 0
		if said and fresh and pressed & Relative.AWAY != 0 \
				and pressed & (InputWord.UP | InputWord.DOWN) == 0 and lacks.has(MISSING[button][0]) \
				and not (button == InputWord.KICK and _kick_follows(fighter)):
			_missing = 2.5
			_missing_line = MISSING[button][1]
	_pressing = pressed


# Whether a kick pressed now is the next of the string, whatever is held.
func _kick_follows(fighter: Dictionary) -> bool:
	if fighter.attack == "":
		return false
	var moves: Dictionary = session.rules.fighters[fighter.who].moves
	return moves[fighter.attack].follow.any(func(name: String) -> bool:
		return int(moves[name].button) == InputWord.BUTTONS.find(InputWord.KICK))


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


func _menu_items() -> Array:
	var items: Array = [["dummy", "Dummy:  < %s >" % Dummy.TITLES[Dummy.KINDS.find(dummy.kind)]],
		["record", "Stop recording" if recorder.state == Recorder.RECORDING else "Record the dummy"],
		["once", "Play the recording once"], ["loop", "Play the recording on a loop"],
		["stop", "Stop the recording"], ["reset", "Reset positions"]]
	for id: String in SHOWN:
		var on: bool = view.debug.visible if id == "shapes" else show[id]
		items.append([id, "%s:  %s" % [SHOWN[id], "shown" if on else "hidden"]])
	items.append_array([["controls", "Controls"], ["sound", "Sound"], ["first", "Main menu"],
		["resume", "Resume"]])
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
				show_controls()
			"sound":
				open_sound()
			"first":
				left.emit.call_deferred()
		return
	menu.show_items(_menu_items())


func _menu_note() -> String:
	return PauseMenu.NOTE


func help_line() -> String:
	return HELP_KEYS


## Where a match shows who recovers first, the player's Energy moves are named.
func advantage_line() -> String:
	var mine: Dictionary = session.rules.fighters[session.state.fighters[0].who]
	var named: PackedStringArray = []
	for move: Dictionary in mine.moves.values():
		if int(move.energy) != 0 or int(move.ultimate) != 0:
			named.append("%s: %s" % [move.name,
					String(move.input).replace("E", "Energy").replace("U", "Ultimate")])
	return "     ".join(named)


func _process(delta: float) -> void:
	super(delta)
	if overlay == null:
		return
	overlay.inputs.text = input_log.text() if show.inputs else ""
	overlay.combo.text = "Last combo: %d %s, %d damage" % [last_combo[0],
			"hit" if last_combo[0] == 1 else "hits", last_combo[1]] \
			if show.combo and last_combo[0] > 0 else ""
	overlay.recovery.text = advantage.text if show.recovery else ""
	_missing = maxf(_missing - delta, 0.0)
	overlay.status.text = status_text()


func status_text() -> String:
	match recorder.state:
		Recorder.RECORDING:
			return "Recording the dummy  %.1f of 10 s\nYou are moving the dummy" \
					% (recorder.frames.size() / 60.0)
		Recorder.PLAYING:
			return "Playing the recording" + (" on a loop" if recorder.looping else "")
	return _missing_line if _missing > 0.0 else ""
