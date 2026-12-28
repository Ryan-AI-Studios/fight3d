# How far a finished model strays from its stand-in, move by move and state by
# state. Needs the private art:
# godot --headless --path godot --script res://tests/measure_model.gd
# Not part of verify.
extends SceneTree

const Strike := preload("res://tests/strike_kit.gd")
const MatchView := preload("res://view/match_view.gd")
const Lying := preload("res://view/model/lying.gd")
const Wrist := preload("res://view/model/wrist.gd")
const InputWord := preload("res://sim/input_word.gd")
const Kit := preload("res://tests/sim_kit.gd")

## States that need no move, and how many ticks of each are posed.
const STATES: Array = [["guard", 12], ["duck", 12], ["blockstun", 12], ["takeoff", 4],
		["air", 40], ["land", 6], ["stagger", 24], ["launched", 30], ["fall", 24], ["lie", 12],
		["roll", 30], ["rise", 30]]
## Exchanges between the two, played with real inputs: name, how far apart, the
## health left, and each tick's words as {tick: [first, second]}.
const PLAYS: Array = [
	["throw", 12500, 0, {0: [InputWord.THROW, 0]}],
	["throw away", 12500, 0, {0: [InputWord.THROW | InputWord.LEFT, 0]}],
	["throw broken", 12500, 0, {0: [InputWord.THROW, 0], 17: [0, InputWord.THROW]}],
	["deflect", 15000, 0, {0: [InputWord.VERTICAL, 0], 12: [0, InputWord.GUARD | InputWord.LEFT]}],
	["missed deflect", 40000, 0, {0: [0, InputWord.GUARD | InputWord.LEFT]}],
	["knocked out", 15000, 1, {0: [InputWord.VERTICAL, 0]}],
]
const PLAY_TICKS: int = 90
const COLUMNS: int = 8
## Ticks in a row a wrist may be past 70 degrees and only be passing.
const PASSING: int = 4

var _view: MatchView
## The hand and forearm on the tick before, in the same move or state.
var _last: Array = [[], []]
var _last_name: Array[String] = ["", ""]
## Per row: ticks with the wrist past 70 degrees, past 80, and the longest run past
## 70 now and at worst.
var _bent: Dictionary = {}
## Per fighter: the row it was last in, and how long its wrist has been past 70.
var _run_row: Array[String] = ["", ""]
var _streak: Array[int] = [0, 0]
var _strike := Strike.new()
var _rows: Dictionary = {}
var _low: Dictionary = {}
## Per row: ticks with the second hand free, and all ticks.
var _free: Dictionary = {}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	_view = MatchView.new()
	root.add_child(_view)
	_view.build(_strike.k.rules)
	if _view.model(0) == null:
		print("SKIPPED: the private art is not here, so nothing was measured or checked")
		quit()
		return
	for name: String in _strike.moves:
		var move: Dictionary = _strike.moves[name]
		_strike.begin(name, 16000)
		for tick: int in int(move.total):
			var older: Dictionary = _strike.k.state.duplicate(true)
			_strike.k.hold(0, 0)
			_view.draw_between(older, _strike.k.state, 1.0)
			var on: int = int(_strike.k.fighter(0).attack_tick)
			_measure(name, on >= int(move.start) and on < int(move.start) + int(move.live))
	for state: Array in STATES:
		_strike.k.reset()
		for tick: int in int(state[1]):
			var newer: Dictionary = _strike.k.state.duplicate(true)
			newer.fighters[0].action = state[0]
			newer.tick += tick
			newer.fighters[0].action_tick = tick + 1
			_view.draw_between(newer, newer, 1.0)
			_measure(state[0], false)
	var grips: Dictionary = {}
	for play: Array in PLAYS:
		_play(play, grips)
	_sweep()
	print("holding hand to the held one's chest or neck, cm at most: ", grips)
	print("centimeters. short: the point from where it should reach, on live ticks and at worst."
			+ " floor: bone below it. joint: knee folded backward, degrees")
	print(("%-18s %7s %7s %7s %7s %7s %7s" % ["", "short", "worst", "hand2", "sole", "floor", "joint"]) + "   free   wrist   turn")
	for name: String in _rows:
		var w: Array = _rows[name]
		print("%-18s %7.1f %7.1f %7.1f %7.1f %7.1f %7.1f %6d%% %7.0f %7.0f" % [name, w[0], w[1], w[2], w[3], w[4], w[5],
				int(_free[name][0]) * 100 / int(_free[name][1]), w[6], w[7]])
	print("bones under the floor: ", _low)
	var over: Array = _rows.keys()
	over.sort_custom(func(a: String, b: String) -> bool: return _rows[a][6] > _rows[b][6])
	for name: String in over.slice(0, 5):
		print("worst wrist: %s %.0f, fastest turn %.0f" % [name, _rows[name][6], _rows[name][7]])
	# A wrist may pass 70 degrees for a few ticks in passing, never 80.
	var breaches: int = 0
	for name: String in _bent:
		var past: Array = _bent[name]
		if int(past[1]) > 0 or int(past[2]) > PASSING:
			breaches += 1
			print("OVER %s: %d ticks past 70 (%d in a row), %d past 80, of %d" % [name, past[0], past[2],
					past[1], _free[name][1]])
	print("wrist: %d moves or states over the limit" % breaches)
	quit(1 if breaches > 0 else 0)


# The worst wrist of each standing move at other distances, between ticks too.
# It is reported, and does not fail the run.
func _sweep() -> void:
	print("wrist past 80 off the measured distance, degrees (distance in 1/10000 m):")
	for apart: int in [12000, 14000, 18000, 21000]:
		for name: String in _strike.moves:
			var move: Dictionary = _strike.moves[name]
			if move.kind == "kick" or move.string > 1 or move.direction in ["air", "run"]:
				continue
			_strike.begin(name, apart)
			var most: float = 0.0
			for tick: int in int(move.total):
				var older: Dictionary = _strike.k.state.duplicate(true)
				_strike.k.hold(0, 0)
				for blend: float in [0.5, 1.0]:
					_view.draw_between(older, _strike.k.state, blend)
					most = maxf(most, Wrist.bend(_view.model(0).retarget.rig))
			if most > 80.0:
				print("  %d %s %.0f" % [apart, name, most])


func _play(play: Array, grips: Dictionary) -> void:
	var kit: Kit = _strike.k
	kit.reset()
	# A wrist held past 70 in one play does not run on into the next.
	_run_row = ["", ""]
	_streak = [0, 0]
	_strike.apart(int(play[1]))
	if int(play[2]) > 0:
		kit.state.fighters[1].health = play[2]
	for tick: int in PLAY_TICKS:
		var older: Dictionary = kit.state.duplicate(true)
		var words: Array = play[3].get(tick, [0, 0])
		# Guard stays held, as a player holds it.
		kit.hold(words[0], words[1])
		_view.draw_between(older, kit.state, 1.0)
		for who: int in 2:
			var action: String = kit.fighter(who).action
			_measure("%s: %s" % [play[0], action], false, who)
			# Past the ticks in which the two are still closing up.
			if action == "holding" and int(kit.fighter(who).action_tick) > 4 or action == "toss":
				var key: String = "%s: %s" % [play[0], action]
				grips[key] = maxf(grips.get(key, 0.0), _grip(who) * 100.0)


# How far the holder's free hand is from the nearest of the other's chest and neck.
func _grip(who: int) -> float:
	var holder: Node3D = _view.model(who)
	var held: Node3D = _view.model(1 - who)
	var hand: Vector3 = holder.global_transform * (holder.retarget.rig.at("WeaponL") as Vector3)
	var near: float = INF
	for bone: String in ["Chest", "UpperChest", "Neck"]:
		near = minf(near, hand.distance_to(held.global_transform * (held.retarget.rig.at(bone) as Vector3)))
	return near


func _measure(name: String, live: bool, who: int = 0) -> void:
	var model: Node3D = _view.model(who)
	var rig: RefCounted = model.retarget.rig
	var joints: Dictionary = _view.body(who).call("joints")
	var found: Array = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
	found[6] = Wrist.bend(rig)
	# How far the hand or the forearm turned in one tick.
	var now: Array = [rig.turned("RightHand").get_rotation_quaternion(),
			(rig.at("RightHand") - rig.at("RightLowerArm")).normalized()]
	# By the exchange, not the state, so a snap between two states shows.
	var line: String = name.get_slice(":", 0)
	if line == _last_name[who]:
		found[7] = rad_to_deg(maxf((now[0] as Quaternion).angle_to(_last[who][0]),
				(now[1] as Vector3).angle_to(_last[who][1])))
	_last[who] = now
	_last_name[who] = line
	var past: Array = _bent.get_or_add(name, [0, 0, 0])
	past[0] += 1 if found[6] > 70.0 else 0
	past[1] += 1 if found[6] > 80.0 else 0
	if _run_row[who] != name:
		_run_row[who] = name
		_streak[who] = 0
	_streak[who] = _streak[who] + 1 if found[6] > 70.0 else 0
	past[2] = maxi(past[2], _streak[who])
	found[1] = float(model.retarget.missing) * 100.0
	found[0] = found[1] if live else 0.0
	# While it holds, how far the second hand is off the end of the hilt.
	if not model.retarget.off_hand.free:
		found[2] = float(model.retarget.off_hand.gap) * 100.0
	Lying.ease_in(joints, model.retarget.lying)
	model.retarget.lunge.into(joints)
	var share: Array = _free.get_or_add(name, [0, 0])
	share[0] += 1 if model.retarget.off_hand.free else 0
	share[1] += 1
	for i: int in 2:
		var side: String = "Left" if i == 0 else "Right"
		var foot: Basis = (joints.feet[i] as Basis).orthonormalized()
		var sole: Vector3 = rig.at(side + "Foot") - foot.y * float(rig.rest(side + "Foot").y)
		var stand: Vector3 = (joints.ankles[i] as Vector3) - foot.y * 0.031
		found[3] = maxf(found[3], sole.distance_to(stand) * 100.0)
		# A knee folds with its shin going back from the thigh, as the hips face.
		var thigh: Vector3 = rig.at(side + "LowerLeg") - rig.at(side + "UpperLeg")
		var shin: Vector3 = rig.at(side + "Foot") - rig.at(side + "LowerLeg")
		var across: Vector3 = rig.turned(side + "UpperLeg").z
		var bend: float = thigh.signed_angle_to(shin, across)
		found[5] = maxf(found[5], rad_to_deg(bend))
	for bone: int in rig.skeleton.get_bone_count():
		var named: String = rig.skeleton.get_bone_name(bone)
		# Cloth and hair hang by their own rules, not by the pose.
		if named.containsn("Hakama") or named.containsn("Coat") or named.containsn("Cord") \
				or named.containsn("Lock") or named.containsn("Ponytail"):
			continue
		var at: Vector3 = rig.at(named)
		if -(at.y + model.position.y) > 0.02:
			_low[named] = maxf(_low.get(named, 0.0), -(at.y + model.position.y) * 100.0)
		found[4] = maxf(found[4], -(at.y + model.position.y) * 100.0)
	var row: Array = _rows.get_or_add(name, [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0])
	for i: int in COLUMNS:
		row[i] = maxf(row[i], found[i])
