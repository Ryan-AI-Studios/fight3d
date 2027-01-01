# A match as started from the first screen: the versus scene with a way back and,
# for one player, one device and no waiting for a second. Rounds are the
# simulation's.
extends "res://modes/versus.gd"

const Router := preload("res://input/router.gd")
const PauseMenu := preload("res://ui/practice_menu.gd")
const SoundScreen := preload("res://ui/sound_screen.gd")
const PictureScreen := preload("res://ui/picture_screen.gd")
const MoveList := preload("res://ui/move_list.gd")
const Sampler := preload("res://input/sampler.gd")
const Codes := preload("res://input/codes.gd")
const Labels := preload("res://input/labels.gd")
const FinalPrompt := preload("res://ui/final_prompt.gd")
const Rounds := preload("res://sim/rounds.gd")

## Frames drawn slowed as the Final Stroke is offered, one tick to two of them.
const SLOWED: int = 30

## Back to the first screen was chosen.
signal left

var solo: bool = false
## The pause menu or a screen of settings, while one is open.
var menu: PauseMenu
## Whether leaving would lose a match, so that it is asked for twice.
var asks_before_leaving: bool = true
var _asking: bool = false
## The player who last pressed something in the fight: a pause is theirs.
var _pauser: int = 0
var prompt: FinalPrompt
var _slow_left: int = 0
var _slow_skipped: bool = false


func _ready() -> void:
	super()
	if session == null:
		return
	hub_node.hub.offers_first_screen = true
	prompt = FinalPrompt.new()
	add_child(prompt)
	view.final.human = [true, not solo]
	rumble.humans = view.final.human


# The first half second of an offer passes at half speed. Only the pace of the
# ticks changes; on a frame without one nothing is read, so no press is lost.
func _physics_process(delta: float) -> void:
	_slow_skipped = false
	if _slow_left > 0 and not _is_waiting():
		_slow_left -= 1
		_slow_skipped = _slow_left % 2 == 1
		if _slow_skipped:
			return
	var was: String = "" if session == null else session.state.phase
	super(delta)
	# The slow half second is the offer's: neither its scene nor what follows.
	if session == null or session.state.phase != Rounds.FINISH or int(session.state.scene_left) > 0:
		_slow_left = 0
		_slow_skipped = false
	elif was != Rounds.FINISH:
		_slow_left = SLOWED


func _blend() -> float:
	if _slow_left <= 0:
		return super()
	return (super() + (1.0 if _slow_skipped else 0.0)) * 0.5


## For one player: the device that made this press is player 1 at once.
func join_first(press: InputEvent) -> void:
	if solo and press != null and hub_node != null:
		hub_node.hub.router.try_join(press, hub_node.hub.profiles)


func _on_joined(slot: int, device: int) -> void:
	super(slot, device)
	if solo:
		hub_node.hub.joining = false


func close_controls() -> void:
	if controls == null:
		return
	var leaving: bool = controls.model.leaving
	super()
	if solo:
		var router: Router = hub_node.hub.router
		router.devices[1] = Router.NONE
		router.lost[1] = false
		hub_node.hub.joining = router.devices[0] == Router.NONE
	if not leaving:
		return
	# With a controller lost, "Paused" would hide the question and Start leads back
	# here, so the choice made in the controls is taken as it is.
	if asks_before_leaving and not hub_node.hub.router.lost.has(true):
		# A Sound screen may still be open under the controls.
		close_menu()
		open_controls()
		_ask_to_leave()
	else:
		# After the press that chose it has been dealt with.
		left.emit.call_deferred()


## With a controller lost, Escape and Start lead to the controls as the cover says.
func open_controls() -> void:
	if session != null and hub_node.hub.router.lost.has(true):
		show_controls()
		return
	if menu != null or controls != null or session == null:
		return
	menu = PauseMenu.new()
	_add_menu()
	_asking = false
	menu.show_items(_menu_items(), _menu_note())


func _add_menu() -> void:
	add_child(menu)
	# A long menu, Free Practice's, has smaller rows so that all of them fit.
	menu.build(28 if _menu_items().size() > 12 else 34)
	menu.chosen.connect(_on_chosen)
	menu.dismissed.connect(_on_dismissed)


## What the menu says under its rows.
func _menu_note() -> String:
	return "B, Start or Escape goes back to the fight."


# B, Start or Escape in the menu.
func _on_dismissed() -> void:
	close_menu()


func _menu_items() -> Array:
	return [["resume", "Resume"], ["moves", "Moves"], ["controls", "Controls"],
		["sound", "Sound"], ["picture", "Picture"], ["first", "Main menu"]]


func _ask_to_leave() -> void:
	_asking = true
	menu.show_items([["resume", "No, play on"], ["first", "Yes, leave the match"]], _menu_note())
	menu.list.point_at("resume")


func _on_chosen(id: String, by: int) -> void:
	if by != 0:
		return
	if id == "first" and asks_before_leaving and not _asking:
		_ask_to_leave()
		return
	close_menu()
	match id:
		"controls":
			show_controls()
		"moves":
			open_moves()
		"sound", "picture":
			open_settings(id)
		"first":
			left.emit.call_deferred()


func open_settings(id: String) -> void:
	var screen: PauseMenu = SoundScreen.new() if id == "sound" else PictureScreen.new()
	menu = screen
	add_child(screen)
	screen.call("open", hub_node.hub.folder if id == "sound" else self)
	screen.dismissed.connect(close_menu)


func _unhandled_input(event: InputEvent) -> void:
	if view != null and menu == null and controls == null \
			and (event is InputEventKey or event is InputEventJoypadButton):
		_note_who(event)
	super(event)


# Who pressed last. On a shared keyboard by the keys; one of neither says nothing.
func _note_who(event: InputEvent) -> void:
	var router: Router = hub_node.hub.router
	var device: int = Sampler.device_of(event)
	var shared: bool = device == Sampler.KEYBOARD and router.devices.count(device) == 2
	for slot: int in 2:
		if router.devices[slot] != device:
			continue
		if shared and not (event.is_pressed() and Router._uses(
				hub_node.hub.profiles[slot].layouts[router.layout_for(slot)],
				Codes.key(Codes.physical(event as InputEventKey)))):
			continue
		_pauser = slot
		return


## The moves of the fighter of whoever paused.
func open_moves() -> void:
	var screen := MoveList.new()
	menu = screen
	add_child(screen)
	screen.known = session.rules.fighters
	screen.open(session.rules.fighters[session.state.fighters[_pauser].who].name.to_lower(),
			_buttons_shown)
	screen.dismissed.connect(_close_moves)


# Back to the pause menu, on its row.
func _close_moves() -> void:
	close_menu()
	open_controls()
	if menu != null:
		menu.list.point_at("moves")


# The pauser's layout and the maker's names of their controller.
func _buttons_shown(last: int) -> Array:
	var router: Router = hub_node.hub.router
	var device: int = router.devices[_pauser]
	var layout: String = router.layout_for(_pauser)
	if layout == "":
		device = last
		layout = "pad" if last >= 0 else "kb_solo"
	return [hub_node.hub.profiles[_pauser].layouts[layout],
			Labels.style_for(Input.get_joy_name(device) if device >= 0 else "")]


func close_menu() -> void:
	if menu == null:
		return
	remove_child(menu)
	menu.queue_free()
	menu = null
	# As after the controls: what is still held from the menu does not attack.
	hub_node.hub.sample()
	var held: Array[int] = hub_node.hub.sample()
	for i: int in 2:
		_swallowed[i] = held[i] & _attack_buttons()


func _is_waiting() -> bool:
	if menu != null or super():
		return true
	return solo and not input_source.is_valid() \
			and hub_node.hub.router.devices[0] == Router.NONE


## Goes on from a given state. The tick keeps counting, so that nothing on
## screen mistakes the new start for ticks it has already shown.
func restart(fresh: Dictionary) -> void:
	_slow_left = 0
	_slow_skipped = false
	fresh.tick = int(session.state.tick) + 2
	session = Session.new(session.rules, fresh)
	_older = session.state.duplicate(true)
	advantage = Advantage.new()
	view.observe(session.state)
	effects.clear()
	sounds.clear()
	rumble.clear()
	stage.clear()
	hud.clear()
	hud.update(session.state)


func _process(delta: float) -> void:
	super(delta)
	if prompt != null:
		prompt.show_for(session.state, session.rules, hub_node.hub, view.final.human)
		# The input takes the help line's place.
		hud.set_lines("" if prompt.visible else help_line(), notice_line(), advantage_line())
	if menu == null:
		return
	# A lost controller's "Paused" is not to be hidden behind a menu.
	var lost: bool = hub_node.hub.router.lost.has(true)
	menu.visible = not lost and controls == null
	menu.set_process_unhandled_input(menu.visible)


func help_line() -> String:
	var keys: String = hub_node.hub.jump_keys()
	return _keys() + "     Jump: " + (keys.get_slice(",", 0) if solo else keys)


func notice_line() -> String:
	var router: Router = hub_node.hub.router
	var waiting_for: bool = router.devices[0] == Router.NONE if solo \
			else router.devices.has(Router.NONE)
	if pause.waiting() or not waiting_for:
		return ""
	var lines: PackedStringArray = hub_node.hub.messages.duplicate()
	lines.append("Press any button on your controller or keyboard to begin." if solo \
			else "Press any button on each player's controller or keyboard to join.")
	return "\n".join(lines)


func advantage_line() -> String:
	return advantage.text if view.debug.visible else ""
