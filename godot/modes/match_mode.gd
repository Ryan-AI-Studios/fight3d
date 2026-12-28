# A match as started from the first screen: the versus scene with a way back and,
# for one player, one device and no waiting for a second. Rounds are the
# simulation's.
extends "res://modes/versus.gd"

const Router := preload("res://input/router.gd")

## Back to the first screen was chosen.
signal left

var solo: bool = false


func _ready() -> void:
	super()
	if session == null:
		return
	hub_node.hub.offers_first_screen = true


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
	if leaving:
		# After the press that chose it has been dealt with.
		left.emit.call_deferred()


func _is_waiting() -> bool:
	if super():
		return true
	return solo and not input_source.is_valid() \
			and hub_node.hub.router.devices[0] == Router.NONE


## Goes on from a given state. The tick keeps counting, so that nothing on
## screen mistakes the new start for ticks it has already shown.
func restart(fresh: Dictionary) -> void:
	fresh.tick = int(session.state.tick) + 2
	session = Session.new(session.rules, fresh)
	_older = session.state.duplicate(true)
	advantage = Advantage.new()
	view.observe(session.state)
	effects.clear()
	sounds.clear()
	hud.clear()
	hud.update(session.state)


func _process(delta: float) -> void:
	super(delta)
	if view != null:
		hud.set_lines(help_line(), notice_line(), advantage_line())


func help_line() -> String:
	var keys: String = hub_node.hub.jump_keys()
	return HELP + "     Jump: " + (keys.get_slice(",", 0) if solo else keys)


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
