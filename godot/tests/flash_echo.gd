# Counts flashing around each strong strike of Shihou's with his copy's repeat of
# it 20 ticks behind, as flash_blows.gd does for a blow on its own: near, at the
# move's edge and as a Counter Hit, the long versions with the button held, by
# either player. His copy stands a metre ahead of him, as his hop leaves it, and
# at the edge also near enough for it to reach. Not a suite. It needs a window:
#   --resolution 768x432 ... -- normal  (or reduced)
extends "res://tests/flash_blows.gd"

const StoneEcho := preload("res://sim/stone_echo.gd")

## Meters: how far ahead of him the copy stands, and how near to the opponent the
## close one does.
const AHEAD: float = 1.0
const CLOSE: float = 1.2

## The strike the copy has taken up, or empty for none, and how it stands.
var _copied: String = ""
var _is_long: int = 0
var _by: int = 0
var _close: bool = false


func _run(args: PackedStringArray) -> void:
	_mode = args[0] if not args.is_empty() else ""
	if not _mode in ["normal", "reduced"]:
		printerr("Usage: ... -- normal or reduced")
		quit(1)
		return
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	for seat: int in 2:
		await _strikes(seat)
	quit()


func _strikes(seat: int) -> void:
	await _open("shihou" if seat == 0 else "itsuki", "itsuki" if seat == 0 else "shihou")
	var rules: Dictionary = _scene.session.rules
	var moves: Dictionary = rules.fighters[seat].moves
	var wanted: PackedStringArray = OS.get_environment("MOVES").split(",", false)
	for name: String in moves:
		var move: Dictionary = moves[name]
		if not wanted.is_empty() and not name in wanted:
			continue
		if not move.kind in StoneEcho.STRIKES or int(move.cost) != 0 \
				or move.direction in ["air", "perch"]:
			continue
		for long: int in (2 if move.has("long") else 1):
			if not _strong(move.long if long == 1 else move, rules):
				continue
			var own: Array = [[InputWord.BUTTONS[int(move.button)], HELD]] if long == 1 else [[0, 0]]
			var edge: float = _held_edge(name, seat, own)
			if edge < 0.0:
				print("MISSED %s never lands" % name)
				continue
			var label: String = name + (" long" if long == 1 else "")
			_copied = name
			_is_long = long
			_by = seat
			for case: Array in [["near", NEAR, false, false], ["edge", edge, false, false],
					["edge, copy close", edge, false, true], ["counter", NEAR, true, false]]:
				if case[2] and seat != 0:
					continue
				_close = case[3]
				await _count("shihou", name, label, case[0], seat, case[1], case[2], own, [])
			_copied = ""
	_scene.queue_free()
	await process_frame


# The farthest his own strike still lands from with these presses, or -1.
func _held_edge(name: String, by: int, own: Array) -> float:
	var rules: Dictionary = _scene.session.rules
	var gap: float = FAR
	while gap >= 0.8:
		var state: Dictionary = _placed(gap)
		Attacks.begin(state.fighters[by], state.fighters[1 - by], name, true)
		for i: int in 110:
			var words: Array = [0, 0]
			words[by] = _word(own, i, by == 1)
			if _lands(Match.advance(state, rules, words), by):
				return gap
		gap -= 0.1
	return -1.0


func _placed(gap: float) -> Dictionary:
	var state: Dictionary = super(gap)
	if _copied == "" or OS.has_environment("NO_COPY"):
		return state
	var fighter: Dictionary = state.fighters[_by]
	var toward: int = 1 if _by == 0 else -1
	var ahead: float = gap - CLOSE if _close else AHEAD
	fighter.echo = 1
	fighter.echo_x = int(fighter.x) + toward * roundi(ahead * 10000.0)
	fighter.echo_z = fighter.z
	fighter.echo_facing = fighter.facing
	fighter.echo_move = _copied
	fighter.echo_long = _is_long
	fighter.echo_wait = int(_scene.session.rules.fighters[_by].stone_echo.delay_ticks)
	return state
