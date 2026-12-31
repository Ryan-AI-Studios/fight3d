# A blow drawn by bodies that first see it part of the way through, or after the
# match has jumped back, is near what the ones that saw all of it draw: a few cm
# off while it lasts at most, and as before this work once it is over.
# With the private art only.
#
# Always the game's own loop and three blows that are carried far. Every strike
# before a pull request that touches reach or a carried blow:
#   godot --headless --path godot -s res://tests/run.gd -- --reach-full
extends RefCounted

const Kit := preload("res://tests/reach_kit.gd")
const Reach := preload("res://tests/reach_suite.gd")
const Checks := preload("res://tests/reach_checks.gd")
const InputWord := preload("res://sim/input_word.gd")
const Art := preload("res://view/model/art.gd")
const MatchView := preload("res://view/match_view.gd")

const NAMES: Array[String] = ["itsuki", "shihou"]
## How many ticks before the hit, or after it, the new bodies first see the blow.
const FIRST_SEEN: Array[int] = [-4, 0, 3]
## The match jumps back this many ticks, this far after the hit, and plays on.
const BACK: int = 8
const AFTER: int = 3
const ALWAYS: Array = [["itsuki", "Back Heel"], ["itsuki", "First Wind"], ["itsuki", "Air Kick"]]
## Once a blow is over and in the one after it. Not nothing: today's own code is
## this far off there too.
const SAME: float = 0.031
## Where in the tick the game's own loop draws, several times to a tick.
const DRAWN: Array[float] = [0.2, 0.5, 0.8]


func run(t: RefCounted) -> void:
	if Art.manifest("itsuki").is_empty() or Art.manifest("shihou").is_empty():
		t.skip("art", "nothing to draw")
		return
	var models: bool = MatchView.models
	MatchView.models = true
	await _looped(t)
	var full: bool = OS.get_cmdline_user_args().has("--reach-full")
	for case: Array in Reach.CASES:
		if not full and not ALWAYS.has([case[0], case[1]]):
			continue
		var seat: int = NAMES.find(case[0])
		var worst: Array = [0.0, 0.0, 0.0, 0.0]
		for walking: bool in [false, true]:
			await _blow(t, case, seat, walking, worst)
		print("Fresh %s %s: %.1f cm standing, %.1f leaving; jumped back %.1f, %.1f" % [case[0], case[1],
				worst[0] * 100.0, worst[1] * 100.0, worst[2] * 100.0, worst[3] * 100.0])
	MatchView.models = models


# Stepped and drawn as the game does, against one walking off: what a blow
# carries is remembered on every drawing of it and not into the next, and the
# hips keep to the strike's own worst.
func _looped(t: RefCounted) -> void:
	var name: String = "Flying Knee"
	var kit := Kit.new()
	await kit.open(NAMES)
	var apart: float = (0.8 + kit.edge(0, name, [])) * 0.5
	var scene: Node = kit.scene
	kit.reset(apart)
	var remembered: Array = []
	var most: float = 0.0
	for turn: int in 2:
		if turn == 1:
			var state: Dictionary = kit.placed(apart)
			state.tick = int(scene.session.state.tick)
			scene.session.state = state
			scene._older = state.duplicate(true)
			for i: int in 30:
				kit.tick()
		kit.begin(scene.session.state, 0, name, [])
		var was: Vector3 = Vector3.INF
		var kept: Array = []
		var drawings: int = 0
		for i: int in Kit.TICKS:
			var doing: bool = scene.session.state.fighters[0].attack == name
			scene.step([0, InputWord.RIGHT if doing else 0])
			for blend: float in DRAWN:
				scene.view.draw_between(scene._older, scene.session.state, blend)
				for k: int in 2:
					scene.view.model(k).call("settle", 1.0 / 180.0)
				if scene.session.state.fighters[0].attack != name:
					continue
				drawings += 1
				var held: Dictionary = scene.view.body(0).get("_held")
				var now: Array = [held.get("blow"), held.get("lands_at")]
				if not kept.has(now):
					kept.append(now)
			if scene.session.state.fighters[0].attack != name:
				if drawings > 0:
					break
				continue
			var hips: Vector3 = _hips(kit, 0)
			if was != Vector3.INF:
				most = maxf(most, hips.distance_to(was))
			was = hips
		t.ok(drawings > 0 and kept.size() == 1 and kept[0][1] != null,
				"blow %d in the game's loop: remembered %d ways over %d drawings" % [turn + 1, kept.size(), drawings])
		remembered.append_array(kept)
	t.ok(remembered.size() == 2 and remembered[0][0] != remembered[1][0],
			"the next blow has its own memory")
	var allowed: float = float(Checks.PACE["%s %s" % [name, NAMES[1]]])
	t.ok(most <= allowed, "in the game's loop, one walking off: the hips move %.3f m in a tick" % most)
	await kit.close()


func _blow(t: RefCounted, case: Array, seat: int, walking: bool, worst: Array) -> void:
	var name: String = case[1]
	var said: String = "%s's %s on one %s" % [case[0], name, "leaving" if walking else "standing"]
	var played := Kit.new()
	await played.open(NAMES)
	var start: int = int(played.scene.session.rules.fighters[seat].moves[name].start)
	var apart: float = (0.8 + played.edge(seat, name, case[3])) * 0.5
	var away: int = 0 if not walking else (InputWord.RIGHT if seat == 0 else InputWord.LEFT)
	played.reset(apart)
	played.begin(played.scene.session.state, seat, name, case[3])
	var looks: Array = FIRST_SEEN.duplicate()
	var others: Array[Kit] = []
	# State, the one before it, input and hips of each tick of the blow.
	var seen: Array = []
	var ended: int = 0
	# What the view calls the blow: it must not change while the blow lasts.
	var names: Array = []
	for i: int in Kit.TICKS:
		var input: Array = played.words(case[3], i, seat)
		var doing: bool = played.scene.session.state.fighters[seat].attack == name
		if doing:
			input[1 - seat] = away
		var events: Array = played.tick(input)
		for other: Kit in others:
			other.tick(input)
		var fighter: Dictionary = played.scene.session.state.fighters[seat]
		if fighter.attack != name:
			ended += 1 if not seen.is_empty() else 0
			for other: Kit in others:
				var left: float = _apart(played, other, seat)
				t.ok(left <= SAME, "%s: %.1f cm off once it is over" % [said, left * 100.0])
			if ended >= 3:
				break
			continue
		var called: Array = played.scene.view._clock.seen_of(played.scene.session.state, seat).blow
		if not names.has(called):
			names.append(called)
		seen.append([played.scene.session.state.duplicate(true), played.scene._older.duplicate(true),
				input, _hips(played, seat)])
		for other: Kit in others:
			_within(t, said, _apart(played, other, seat), name, walking, worst, 0)
		if not looks.is_empty() and int(fighter.attack_tick) - start >= int(looks[0]):
			looks.pop_front()
			var other := await _new(played)
			others.append(other)
			_within(t, said, _apart(played, other, seat), name, walking, worst, 0)
	t.ok(others.size() == FIRST_SEEN.size(), said + ": looked at every time")
	t.ok(names.size() == 1 and not (names[0] as Array).is_empty(),
			"%s: the view called it %s" % [said, names])
	# Back into the blow first: after the next one it is forgotten.
	_jumped(t, said, played, seen, names[0], name, seat, start, walking, worst)
	_after(t, said, played, others, case, seat, apart, away)
	for other: Kit in others:
		await other.close()
	await played.close()


# The blow after it, begun alike in all.
func _after(t: RefCounted, said: String, played: Kit, others: Array[Kit], case: Array, seat: int,
		apart: float, away: int) -> void:
	var all: Array[Kit] = [played]
	all.append_array(others)
	# The one that jumped back is a few ticks behind: all go on from one count.
	var tick: int = 0
	for kit: Kit in all:
		tick = maxi(tick, int(kit.scene.session.state.tick))
	for kit: Kit in all:
		var state: Dictionary = kit.placed(apart)
		state.tick = tick
		kit.scene.session.state = state
		kit.scene._older = state.duplicate(true)
		for i: int in 30:
			kit.tick()
		kit.begin(kit.scene.session.state, seat, case[1], case[3])
	var most: float = 0.0
	for i: int in Kit.TICKS:
		var input: Array = played.words(case[3], i, seat)
		if played.scene.session.state.fighters[seat].attack == case[1]:
			input[1 - seat] = away
		for kit: Kit in all:
			kit.tick(input)
		for other: Kit in others:
			most = maxf(most, _apart(played, other, seat))
	t.ok(most <= SAME, "%s: %.1f cm off in the blow after it" % [said, most * 100.0])


# Back and forward again in the bodies that saw it: the same bound, and no step
# faster than the blow's own, but for the picture that jumps.
func _jumped(t: RefCounted, said: String, played: Kit, seen: Array, called: Array, name: String,
		seat: int, start: int, walking: bool, worst: Array) -> void:
	var from: int = -1
	for i: int in seen.size():
		if from < 0 and int(seen[i][0].fighters[seat].attack_tick) >= start + AFTER:
			from = i
	if from < BACK:
		t.ok(false, said + ": too short to jump back in")
		return
	# The strike's own worst: what reach_suite.gd holds it to, or this run's.
	var usual: float = float(Checks.PACE.get("%s %s" % [name, NAMES[1 - seat]], 0.0))
	for i: int in range(1, seen.size()):
		usual = maxf(usual, (seen[i][3] as Vector3).distance_to(seen[i - 1][3]))
	played.scene.session.state = (seen[from - BACK][0] as Dictionary).duplicate(true)
	played.scene._older = (seen[from - BACK][1] as Dictionary).duplicate(true)
	var was: Vector3 = Vector3.INF
	var fastest: float = 0.0
	for i: int in range(from - BACK + 1, seen.size()):
		played.tick(seen[i][2])
		if i == from - BACK + 1:
			# Another blow to the view: what the one before the jump left is not its own.
			var again: Array = played.scene.view._clock.seen_of(played.scene.session.state, seat).blow
			t.ok(not again.is_empty() and again != called, "%s, jumped back: still called %s" % [said, again])
		var hips: Vector3 = _hips(played, seat)
		_within(t, said + ", jumped back", hips.distance_to(seen[i][3]), name, walking, worst, 2)
		if was != Vector3.INF:
			fastest = maxf(fastest, hips.distance_to(was))
		was = hips
	t.ok(fastest <= usual + SAME, "%s, jumped back: the hips move %.3f m in a tick, its worst %.3f"
			% [said, fastest, usual])


func _within(t: RefCounted, said: String, off: float, name: String, walking: bool, worst: Array,
		at: int) -> void:
	var k: int = at + (1 if walking else 0)
	worst[k] = maxf(worst[k], off)
	var most: float = float(Checks.OFF[name][1 if walking else 0])
	t.ok(off <= most, "%s: the hips are %.1f cm off" % [said, off * 100.0])


static func _new(played: Kit) -> Kit:
	var other := Kit.new()
	await other.open(NAMES)
	other.scene.session.state = played.scene.session.state.duplicate(true)
	# A new session given a later state stops after a few ticks without this.
	other.scene.session.confirmed_tick = int(other.scene.session.state.tick)
	other.scene._older = played.scene._older.duplicate(true)
	other.scene.view.observe(other.scene.session.state)
	other.scene.view.draw_between(other.scene._older, other.scene.session.state, 1.0)
	for i: int in 2:
		other.scene.view.model(i).call("settle", 1.0 / 60.0)
	return other


static func _hips(kit: Kit, seat: int) -> Vector3:
	return kit.bone(kit.scene.view.model(seat), "Hips")


static func _apart(a: Kit, b: Kit, seat: int) -> float:
	return _hips(a, seat).distance_to(_hips(b, seat))
