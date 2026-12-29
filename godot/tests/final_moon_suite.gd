# Up You Go: whose scene is played, and what is left of the beaten one.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Game := preload("res://tests/final_game.gd")
const MatchView := preload("res://view/match_view.gd")
const InputWord := preload("res://sim/input_word.gd")
const Rounds := preload("res://sim/rounds.gd")
const Moon := preload("res://view/final/moon_scene.gd")
const FinalSounds := preload("res://view/sound/final_sounds.gd")
const Shaders := preload("res://view/final/moon_shaders.gd")
const InkSky := preload("res://view/energy/mountain_sky.gd")
const Line := preload("res://view/final/final_scene.gd")
const MonkeyPose := preload("res://view/monkey/monkey_pose.gd")
const Units := preload("res://view/units.gd")

## Meters a hand may move in one tick.
const HAND_STEP: float = 0.085
## And an end of the staff, and radians the head may turn.
const END_STEP: float = 0.2
const HEAD_STEP: float = 0.2


func run(t: Check) -> void:
	var models: bool = MatchView.models
	MatchView.models = false
	var g := Game.new()
	await _pairs(t, g)
	await _skipped_and_rewound(t, g)
	await _heard(t, g)
	await _pictures(t, g)
	for finer: Array in Shaders.FINER:
		t.ok(InkSky.CLOUDS.contains(finer[0]),
				"the mountain's cloud still has the width %s to draw finer" % finer[0])
	g.end()
	MatchView.models = models


func _there(g: Game, player: int) -> bool:
	return (g.game.view.body(player) as Node3D).visible


func _moon(g: Game) -> Node3D:
	return g.game.view.final._shows["Shihou"]


func _start(g: Game, pair: Array, winner: int) -> void:
	g.front.fighters.chosen.assign(pair)
	g.begin()
	g.offer(winner)
	g.stroke(winner)


func _pairs(t: Check, g: Game) -> void:
	for pair: Array in [["itsuki", "itsuki"], ["itsuki", "shihou"], ["shihou", "itsuki"],
			["shihou", "shihou"]]:
		for winner: int in 2:
			var label: String = "%s wins, player %d" % [pair[winner], winner + 1]
			var moon: bool = pair[winner] == "shihou"
			_start(g, pair, winner)
			t.ok(int(g.state().scene_left) > 0, label + ": the scene plays")
			g.frames(Moon.MOON + 5)
			t.equal(_moon(g)._moon.visible, moon, label + ": the moon is this one's alone")
			g.frames(320)
			t.equal(_there(g, 1 - winner), not moon, label + ": the beaten one afterwards")
			t.ok(_there(g, winner), label + ": the winner stays")
			var spots: PackedVector4Array = g.game.view.arena.back._spots
			var dark: float = 0.0
			for part: int in 4:
				dark += spots[(1 - winner) * 4 + part].w
			t.equal(dark > 0.0, not moon, label + ": a spot on the floor only under one still there")
			t.equal(_moon(g).small_moon().visible, moon, label + ": the moon stays in the sky")
			t.ok(_moon(g).night() == 0.0, label + ": by day")
			await g.leave()
			g.begin()
			g.frames(2)
			t.ok(_there(g, 0) and _there(g, 1), label + ": both are back in the next match")
			await g.leave()


func _skipped_and_rewound(t: Check, g: Game) -> void:
	_start(g, ["shihou", "itsuki"], 0)
	g.frames(Moon.CLOUDS + 20)
	var during: Dictionary = g.state().duplicate(true)
	t.ok(_there(g, 1) and _moon(g).night() > 0.9, "on the way up by night")
	g.words[0] = InputWord.JUMP
	g.frames(2)
	g.words[0] = 0
	t.equal(int(g.state().scene_left), 0, "skipped")
	t.ok(not _there(g, 1), "skipped, the beaten one is gone all the same")
	t.ok(_moon(g).night() > 0.8, "and the night does not lift at once: %.2f" % _moon(g).night())
	g.frames(60)
	t.ok(_moon(g).night() == 0.0 and _moon(g).small_moon().visible, "it lifts and the moon stays")
	g.game.view.draw_between(during, during, 1.0)
	t.ok(_there(g, 1), "rewound into the scene, he is there again")
	var early: Dictionary = during.duplicate(true)
	early.tick = 1
	early.scene_left = 0
	early.scene_by = [0, 0]
	early.phase = Rounds.FIGHT
	g.game.view.draw_between(early, early, 1.0)
	t.ok(_there(g, 1) and not _moon(g).small_moon().visible, "and before it, there is no moon")
	await g.leave()


func _heard(t: Check, g: Game) -> void:
	_start(g, ["shihou", "itsuki"], 0)
	var sounds := FinalSounds.new()
	var names: Array = []
	for i: int in 340:
		g.frames()
		sounds.stops(g.state(), g.game.session.rules)
		for cue: Array in sounds.cues:
			names.append(cue[0])
	t.equal(names, Moon.SOUNDS.map(func(entry: Array) -> String: return entry[1]),
			"its own sounds in turn, and no thud afterwards")
	await g.leave()


# What is placed in each picture, checked by the sums, whichever of the two won.
func _pictures(t: Check, g: Game) -> void:
	for winner: int in 2:
		var label: String = "player %d" % (winner + 1)
		# Each may win; the second time the beaten one is a staff fighter too.
		var pair: Array = ["shihou", "itsuki"] if winner == 0 else ["shihou", "shihou"]
		_start(g, pair, winner)
		var state: Dictionary = g.state().duplicate(true)
		var rules: Dictionary = g.game.session.rules
		var spots: Dictionary = Moon.places(state, rules)
		var heights: Array[float] = [1.75, 1.75]
		var across: int = 0
		for tick: int in range(Moon.MOON, Moon.GROUND):
			var staff: Array = Moon.staff(tick, state, rules, heights)
			var middle: Vector2 = Moon.seen(Moon.moon(tick, spots), spots)
			var radius: float = Moon.MOON_RADIUS * Moon.MOON_FAR / (Moon.MOON_FAR + Moon.MOON_BEHIND)
			for i: int in 41:
				var point: Vector3 = (staff[0] as Vector3).lerp(staff[1], i / 40.0)
				# The tip itself is under the sitter, just inside the rim.
				if Moon.seen(point, spots).distance_to(middle) < radius - Moon.SUNK - 0.05:
					across += 1
		t.equal(across, 0, label + ": the staff never crosses the moon's face")
		var up: Dictionary = Moon.bodies(Moon.CLOUDS + 5, state, rules, heights, Vector3.ZERO,
				Vector3.ZERO)
		t.equal(up.stowed, [winner == 1, winner == 0],
				label + ": the beaten one's sword is away by night")
		t.equal(bool(up.pose[1 - winner].get("rides", false)), winner == 1,
				label + ": a beaten staff fighter has no staff up there")
		var knock: Dictionary = Moon.bodies(Moon.KNOCK, state, rules, heights, Vector3.ZERO,
				Vector3.ZERO)
		var hand: Vector3 = (knock.at[winner] as Vector3) \
				+ Basis(Vector3.UP, knock.yaw[winner]) * (knock.pose[winner].hand as Vector3)
		var off: Vector3 = hand - Moon.column(spots)
		t.ok(absf(Vector2(off.x, off.z).length() - Moon.COLUMN_RADIUS) < 0.02,
				label + ": the knuckles touch the stone, %.3f from its middle"
				% Vector2(off.x, off.z).length())
		for tick: int in [Moon.KNOCK - 5, Moon.KNOCK + 7]:
			var back: Dictionary = Moon.bodies(tick, state, rules, heights, Vector3.ZERO,
					Vector3.ZERO)
			var away: Vector3 = (back.at[winner] as Vector3) - Moon.column(spots) \
					+ Basis(Vector3.UP, back.yaw[winner]) * (back.pose[winner].hand as Vector3)
			t.ok(Vector2(away.x, away.z).length() > Moon.COLUMN_RADIUS + 0.2,
					label + ": and are well off it before and between the raps, at %d" % tick)
		t.ok((Moon.column(spots) - (spots.winner as Vector3)).dot(Moon.right(spots)) < -0.5,
				label + ": the column stands to the left of him")
		_no_jumps(t, state, rules, label)
		_holds(t, state, rules, label)
		g.frames(360)
		var body: Node3D = g.game.view.body(winner)
		var ahead: Vector3 = -(g.game.view._camera as Camera3D).global_basis.z
		t.ok(absf(body.global_basis.z.normalized().dot(ahead)) < 0.6,
				label + ": afterwards the staff on his shoulders is not seen end on")
		await g.leave()


# Between two ticks of one picture no hand is moved further than the eye follows.
func _no_jumps(t: Check, state: Dictionary, rules: Dictionary, label: String) -> void:
	var heights: Array[float] = []
	for i: int in 2:
		heights.append(float(rules.fighters[state.fighters[i].who].height) / Units.METER)
	var jumps: Array[String] = []
	var before: Dictionary = {}
	var winner: int = Line.striker(state)
	var seen: Array[int] = [0, 0]
	for tick: int in Moon.END + 1:
		var now: Dictionary = Moon.bodies(tick, state, rules, heights, Vector3.ZERO, Vector3.ZERO)
		# At a cut they may be anywhere, and so may the beaten one's as he is taken
		# away unseen. Once gone he is not looked at.
		if not before.is_empty() and not tick in [Moon.CLOUDS, Moon.MOON, Moon.GROUND]:
			for i: int in 2:
				if i != winner and (tick == Moon.AWAY or now.gone[i]):
					continue
				for hand: String in ["hand", "off_hand"]:
					if now.pose[i].has(hand) and before.pose[i].has(hand):
						var moved: float = (now.pose[i][hand] as Vector3).distance_to(before.pose[i][hand])
						seen[i] += 1
						if moved > HAND_STEP:
							jumps.append("%d %d %s %.2f" % [tick, i, hand, moved])
			_head_and_staff(jumps, tick, winner, before, now)
		before = now
	t.ok(seen[0] > 300 and seen[1] > 300, label + ": both bodies' hands are compared %s" % [seen])
	t.equal(jumps, [] as Array[String], label + ": nothing jumps (tick, body, what, how far)")


# While the stone thins to the staff, his hand stays on it.
func _holds(t: Check, state: Dictionary, rules: Dictionary, label: String) -> void:
	var winner: int = Line.striker(state)
	var heights: Array[float] = []
	for i: int in 2:
		heights.append(float(rules.fighters[state.fighters[i].who].height) / Units.METER)
	var spots: Dictionary = Moon.places(state, rules)
	var off: float = 0.0
	for tick: int in range(Moon.SHRINK, Moon.SHRUNK):
		var now: Dictionary = Moon.bodies(tick, state, rules, heights, Vector3.ZERO, Vector3.ZERO)
		var hand: Vector3 = (now.at[winner] as Vector3) \
				+ Basis(Vector3.UP, float(now.yaw[winner])) * (now.pose[winner].hand as Vector3)
		var stone: Array = Moon.staff(tick, state, rules, heights)
		var middle: Vector3 = stone[0]
		var from: float = Vector2(hand.x - middle.x, hand.z - middle.z).length()
		off = maxf(off, absf(from - float(stone[2])))
	t.ok(off < 0.03, label + ": the hand stays on the thinning stone, off %.3f m" % off)


static func _head_and_staff(jumps: Array[String], tick: int, winner: int, before: Dictionary,
		now: Dictionary) -> void:
	for i: int in 2:
		if i != winner and (tick == Moon.AWAY or now.gone[i]):
			continue
		for turn: String in ["glance", "nod", "recline"]:
			var turned: float = absf(float(now.pose[i].get(turn, 0.0)) - float(before.pose[i].get(turn, 0.0)))
			if turned > HEAD_STEP:
				jumps.append("%d %d %s %.2f" % [tick, i, turn, turned])
	# The staff while it is in his hands both ticks.
	if bool(now.pose[winner].rides) or bool(before.pose[winner].rides):
		return
	var was: Array[Vector3] = _ends(before.pose[winner])
	var ends: Array[Vector3] = _ends(now.pose[winner])
	for end: int in 2:
		var moved: float = ends[end].distance_to(was[end])
		if moved > END_STEP:
			jumps.append("%d %d staff end %d %.2f" % [tick, winner, end, moved])


static func _ends(pose: Dictionary) -> Array[Vector3]:
	var along: Vector3 = (pose.blade as Vector3).normalized()
	var tip: Vector3 = (pose.hand as Vector3) + along * float(pose.length)
	return [tip, tip - along * MonkeyPose.STAFF]

