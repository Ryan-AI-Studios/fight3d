# A match as started from the first screen: the versus scene with rounds that end
# and begin again, a way back, and, for one player, one device and no waiting for
# a second. The rules of the fight are untouched.
extends "res://modes/versus.gd"

const Router := preload("res://input/router.gd")
const Match := preload("res://sim/match.gd")

## Back to the first screen was chosen.
signal left

## Ticks a finished round stays on screen before the next.
const ROUND_END: int = 180

var solo: bool = false
var rounds: bool = true
var banner: Label
var _over: int = 0


func _ready() -> void:
	super()
	if session == null:
		return
	hub_node.hub.offers_first_screen = true
	var layer := CanvasLayer.new()
	add_child(layer)
	banner = Label.new()
	banner.set_anchors_preset(Control.PRESET_TOP_WIDE)
	banner.offset_top = 300
	banner.offset_bottom = 420
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.add_theme_font_size_override("font_size", 80)
	banner.add_theme_color_override("font_outline_color", Color.BLACK)
	banner.add_theme_constant_override("outline_size", 14)
	layer.add_child(banner)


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


func _words() -> Array:
	var words: Array = super()
	return words if _over == 0 else [0, 0]


func step(words: Array) -> void:
	super(words)
	if not rounds:
		return
	if int(session.state.tick) == 1:
		sounds.cue("round_opens")
	if _over > 0:
		_over -= 1
		if _over == 0:
			new_round()
		return
	var first: Dictionary = session.state.fighters[0]
	var second: Dictionary = session.state.fighters[1]
	if first.health > 0 and second.health > 0 and int(session.state.clock) > 0:
		return
	_over = ROUND_END
	var lead: int = int(first.health) - int(second.health)
	banner.text = "Draw" if lead == 0 else winner_text(0 if lead > 0 else 1)
	sounds.cue("round_won")


func winner_text(player: int) -> String:
	return "Player %d wins the round" % (player + 1)


func new_round() -> void:
	_over = 0
	banner.text = ""
	restart(Match.new_state(session.rules))
	sounds.cue("round_opens")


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
