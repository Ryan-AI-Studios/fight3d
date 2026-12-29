# Counts flashing around each strong strike of Shihou's with his copy's repeat of
# it 20 ticks behind, as flash_blows.gd does for a blow on its own: near, at the
# move's edge and as a Counter Hit, the long versions with the button held, by
# either player. His copy stands a metre ahead of him, as his hop leaves it, and
# at the edge also near enough for it to reach. Not a suite. It needs a window:
#   --resolution 768x432 ... -- normal  (or reduced)
# With MIRROR in the environment he fights himself.
# With ONLY in the environment, "label|where|p1" and so on parted by ";", only
# those cases of the moves counted.
extends "res://tests/flash_blows.gd"

const StoneEcho := preload("res://sim/stone_echo.gd")

## Meters: how far ahead of him the copy stands, and how near to the opponent the
## close one does.
const AHEAD: float = 1.0
const CLOSE: float = 1.2
## Added to the copy's wait until he strikes: the scene stands some ticks first,
## and it would strike before him.
const HELD_BACK: int = 100
## The copy's age in ticks as it stands ready: long risen out of the cast's pose.
const GROWN: int = 30

## The strike the copy has taken up, or empty for none, and how it stands.
var _copied: String = ""
var _is_long: int = 0
var _by: int = 0
var _close: bool = false
## Ticks since his strike began that were not frozen, and whether the copy's has.
var _moved: int = -1
var _began: bool = false
## Cases whose copy struck on time, and those where the harness was wrong.
var _timed: int = 0
var _wrong_cases: int = 0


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
	print("COPY on time in %d cases, wrong in %d" % [_timed, _wrong_cases])
	quit(1 if _wrong_cases > 0 else 0)


func _strikes(seat: int) -> void:
	var other: String = "shihou" if OS.has_environment("MIRROR") else "itsuki"
	await _open("shihou" if seat == 0 else other, other if seat == 0 else "shihou")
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
				# Short of this, the "close" copy would stand no nearer than the other.
				if case[3] and edge <= AHEAD + CLOSE:
					continue
				_close = case[3]
				var which: String = "%s|%s|p%d" % [label, case[0], seat + 1]
				if OS.has_environment("ONLY") and not which in OS.get_environment("ONLY").split(";"):
					continue
				await _count("shihou", name, label, case[0], seat, case[1], case[2], own, [])
			_copied = ""
	_scene.queue_free()
	await process_frame


# The farthest his own strike still lands from with these presses, or -1.
func _held_edge(name: String, by: int, own: Array) -> float:
	var rules: Dictionary = _scene.session.rules
	# Counted down in tenths, so that 0.8 m itself is tried.
	for tenths: int in range(roundi(FAR * 10.0), 7, -1):
		var gap: float = tenths / 10.0
		var state: Dictionary = _placed(gap)
		Attacks.begin(state.fighters[by], state.fighters[1 - by], name, true)
		for i: int in 110:
			var words: Array = [0, 0]
			words[by] = _word(own, i, by == 1)
			if _lands(Match.advance(state, rules, words), by):
				return gap
	return -1.0


func _placed(gap: float) -> Dictionary:
	var state: Dictionary = super(gap)
	_moved = -1
	if _copied == "" or OS.has_environment("NO_COPY"):
		return state
	var fighter: Dictionary = state.fighters[_by]
	var toward: int = 1 if _by == 0 else -1
	var ahead: float = gap - CLOSE if _close else AHEAD
	fighter.echo = GROWN
	fighter.echo_x = int(fighter.x) + toward * roundi(ahead * 10000.0)
	fighter.echo_z = fighter.z
	fighter.echo_facing = fighter.facing
	fighter.echo_move = _copied
	fighter.echo_long = _is_long
	fighter.echo_wait = _delay() + HELD_BACK
	return state


# His strike has just begun: the copy now waits as it would.
func _ready_copy(fighter: Dictionary) -> void:
	fighter.echo = GROWN
	fighter.echo_wait = _delay()
	_moved = 0
	_began = false


func _delay() -> int:
	return int(_scene.session.rules.fighters[_by].stone_echo.delay_ticks)


# Checks the harness itself: the copy's strike begins as long after his as the
# rule says, in ticks that are not frozen.
func _tick(words: Array = [0, 0]) -> void:
	if _moved < 0 and _copied != "" and not OS.has_environment("NO_COPY") \
			and _scene.session.state.fighters[_by].attack != "":
		_ready_copy(_scene.session.state.fighters[_by])
	var frozen: bool = _moved >= 0 and int(_scene.session.state.freeze) > 0
	await super(words)
	# Cloth and tail move by a tick, not by how long the picture took, or the same
	# case would not count the same twice.
	for i: int in 2:
		var model: Node3D = _scene.view.model(i)
		if model != null:
			model.set_process(false)
			model.call("settle", 1.0 / 60.0)
	if _moved < 0:
		return
	var fighter: Dictionary = _scene.session.state.fighters[_by]
	_moved += int(not frozen)
	if not _began and int(fighter.echo_tick) > 0:
		_began = true
		if _moved == _delay():
			_timed += 1
		else:
			_wrong("its strike began %d ticks after his" % _moved)


func _count(attacker: String, move_name: String, name: String, where: String, by: int,
		gap: float, countered: bool, own: Array, other: Array) -> void:
	_began = false
	await super(attacker, move_name, name, where, by, gap, countered, own, other)
	if _copied != "" and not _began and not OS.has_environment("NO_COPY"):
		_wrong("its strike never began")


func _wrong(what: String) -> void:
	_wrong_cases += 1
	printerr("WRONG|%s|p%d|%s" % [_copied, _by + 1, what])
