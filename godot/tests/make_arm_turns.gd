# Writes view/model/arm_turns.gd: the staff fighter's arms on every tick of the
# strikes named, arrived where they are going when the blow lands. Run it again
# after a change to a strike's pose or to how his arms are solved, then freeze
# (node tools/balance.mjs freeze). Needs the private art:
# godot --headless --path godot --script res://tests/make_arm_turns.gd
# Only some strikes, keeping the others' rows: -- --moves=A,B
extends SceneTree

const Strike := preload("res://tests/strike_kit.gd")
const Units := preload("res://view/units.gd")
const MatchView := preload("res://view/match_view.gd")
const ArmPlan := preload("res://view/monkey/arm_plan.gd")
const ArmTurns := preload("res://view/model/arm_turns.gd")

const INTO: String = "res://view/model/arm_turns.gd"
## The strikes whose arms are planned.
const PLANNED: Array[String] = ["Stone Poke"]
## Poses it takes the arms to arrive from anywhere.
const ARRIVING: int = 5


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var names: PackedStringArray = PackedStringArray(PLANNED)
	for word: String in OS.get_cmdline_user_args():
		if word.begins_with("--moves="):
			names = word.trim_prefix("--moves=").split(",", false)
	var strike := Strike.new(["shihou", "itsuki"])
	var view := MatchView.new()
	root.add_child(view)
	view.build(strike.k.rules)
	var model: Node3D = view.model(0)
	if model == null:
		print("SKIPPED: the private art is not here, so no arms were planned")
		quit()
		return
	var table: Dictionary = ArmTurns.TURNS.duplicate()
	model.retarget.arm_plan.finding = true
	for name: String in names:
		var move: Dictionary = strike.moves[name]
		var rows: Array = _rows(strike, view, name)
		if rows.is_empty():
			printerr("the arms were not written: %s never reaches its blow" % name)
			quit(1)
			return
		var height: float = model.retarget._height
		table[name] = [ArmPlan.key(name, move, height), rows, [move.start, move.live, move.total]]
		print(name)
	_write(table)
	quit()


# The state on either side of each attack tick the move shows, in order.
func _ticks(strike: RefCounted, name: String) -> Array:
	var found: Array = []
	var last: int = 0
	strike.begin(name, 16000)
	for i: int in int(strike.moves[name].total) + 120:
		var older: Dictionary = strike.k.state.duplicate(true)
		strike.k.hold(0, 0)
		var fighter: Dictionary = strike.k.fighter(0)
		if fighter.attack != name:
			break
		if int(fighter.attack_tick) > last and int(strike.k.state.freeze) == 0:
			last = int(fighter.attack_tick)
			found.append([older, strike.k.state.duplicate(true), last])
	return found


func _rows(strike: RefCounted, view: Node, name: String) -> Array:
	var ticks: Array = _ticks(strike, name)
	# The blow arrives on the tick before the first live one.
	var blow: int = -1
	for i: int in ticks.size():
		if ticks[i][2] < int(strike.moves[name].start):
			blow = i
	if blow < 1:
		return []
	var model: Node3D = view.model(0)
	# As it is played from the guard.
	var played: Array = []
	model.reset()
	view.draw_between(ticks[0][0], ticks[0][0], 1.0)
	for i: int in blow + 1:
		played.append(_draw(view, ticks[i], false))
	var arrived: Array = played[blow]
	for again: int in ARRIVING:
		arrived = _draw(view, ticks[blow], true)
	# Back from the blow, each tick from the one after it.
	var back: Array = []
	back.resize(blow + 1)
	back[blow] = arrived
	for i: int in range(blow - 1, -1, -1):
		back[i] = _draw(view, ticks[i], true)
	# And on from it.
	model.reset()
	view.draw_between(ticks[0][0], ticks[0][0], 1.0)
	for i: int in blow + 1:
		_draw(view, ticks[i], false)
	for again: int in ARRIVING:
		_draw(view, ticks[blow], true)
	var rows: Array = []
	for i: int in ticks.size():
		var row: Array
		if i <= blow:
			# The wind-up comes over from the guard's way to the blow's.
			row = ArmPlan.between(played[i], back[i], smoothstep(0.0, float(blow), float(i)))
		else:
			row = _draw(view, ticks[i], false)
		rows.append(float(ticks[i][2]))
		rows.append_array(row)
	return rows


# Draws a tick and returns what the arms did, as a row without its time. near
# poses it as the tick next to the last one drawn, whichever side it is.
func _draw(view: Node, tick: Array, near: bool) -> Array:
	var retarget: RefCounted = view.model(0).retarget
	if near:
		retarget.set("_time", float(tick[1].fighters[0].action_tick) - 1.0)
	view.draw_between(tick[0], tick[1], 1.0)
	var row: Array = []
	for hand: Array in retarget.arm_plan.shown:
		var turn: Quaternion = hand[0]
		var way: Vector3 = (hand[1] as Vector3).normalized()
		row.append_array([turn.x, turn.y, turn.z, turn.w, way.x, way.y, way.z, hand[2]])
	row.append(retarget.get("_dropped"))
	return row


func _write(table: Dictionary) -> void:
	var text: String = "# Written by tests/make_arm_turns.gd: see view/monkey/arm_plan.gd.\nconst TURNS: Dictionary = {\n"
	for name: String in table:
		var rows: Array = table[name][1]
		var lines: Array[String] = []
		for from: int in range(0, rows.size(), ArmPlan.WIDE):
			var said: PackedStringArray = ["%d" % int(rows[from])]
			for value: float in rows.slice(from + 1, from + ArmPlan.WIDE):
				said.append("%.3f" % value)
			lines.append(",".join(said))
		var timing: Array = table[name][2]
		text += "\t\"%s\": [\"%s\", [\n\t\t%s], [%d, %d, %d]],\n" % [name, table[name][0],
				",\n\t\t".join(lines), timing[0], timing[1], timing[2]]
	var file: FileAccess = FileAccess.open(INTO, FileAccess.WRITE)
	file.store_string(text + "}\n")
	file.close()
	print("wrote %d strikes" % table.size())
