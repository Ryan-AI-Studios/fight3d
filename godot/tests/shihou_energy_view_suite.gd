# Where the staff fighter's Energy is drawn, held against the rules: the pebble
# on its shot, the pillar on the beam's line, the scene's end inside the wall,
# the jade's brightness and Practice's list of his moves. Stand-ins only.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Match := preload("res://sim/match.gd")
const InputWord := preload("res://sim/input_word.gd")
const Loader := preload("res://data/loader.gd")
const Versus := preload("res://modes/versus.gd")
const MatchView := preload("res://view/match_view.gd")
const MoveNames := preload("res://modes/practice/move_names.gd")
const PracticeMatch := preload("res://modes/practice_match.gd")
const MountainScene := preload("res://view/energy/mountain_scene.gd")
const StaffThrown := preload("res://view/energy/staff_thrown.gd")
const Jade := preload("res://view/monkey/jade_glow.gd")
const Units := preload("res://view/units.gd")

## Steps after which a wait has failed.
const LONGEST: int = 200

var _scene: Versus


func run(t: Check) -> void:
	_places(t)
	_jade(t)
	_framing(t)
	var tree := Engine.get_main_loop() as SceneTree
	var models: bool = MatchView.models
	MatchView.models = false
	_scene = (load("res://modes/versus.tscn") as PackedScene).instantiate()
	_scene.fighters.assign(["shihou", "itsuki"])
	tree.root.add_child(_scene)
	_scene.set_physics_process(false)
	_scene.set_process(false)
	await tree.process_frame
	_pebble(t)
	_pillar(t, false)
	_pillar(t, true)
	tree.root.remove_child(_scene)
	_scene.free()
	var game := PracticeMatch.new()
	game.fighters.assign(["shihou", "itsuki"])
	tree.root.add_child(game)
	game.set_physics_process(false)
	var line: String = game.advantage_line()
	for part: String in ["Spat Pebble: Energy", "Jade Pillar: toward Energy",
			"Five Finger Mountain: Ultimate", "Stone Rhythm: toward Vertical Vertical",
			"Root and Branch: down-toward Vertical", "False Step: down-toward Kick",
			"Long Staff: hold", "Perch: away Kick", "Circling Kick: Horizontal",
			"Felled Tree: Vertical", "Dive Kick: Kick"]:
		t.ok(line.contains(part), "practice names %s: %s" % [part, line])
	var other: String = MoveNames.line(Loader.load_rules().rules.fighters[0])
	t.ok(not other.contains("\n") and other.begins_with("Loose Wind: Energy"),
			"Itsuki's line stays the one line of Energy moves: " + other)
	tree.root.remove_child(game)
	game.queue_free()
	MatchView.models = models
	await tree.process_frame


# While he is up there, the top of him stays under the health bars, which end
# about a ninth of the way down the picture, and the floor under the other stays
# in it, for either player and at the wall.
func _framing(t: Check) -> void:
	for who: int in 2:
		var names: Array[String] = ["itsuki", "itsuki"]
		names[who] = "shihou"
		var rules: Dictionary = Loader.load_rules(names).rules
		var height: float = float(rules.fighters[who].height) / Units.METER
		for places: Array in [[-9000, 9000], [-60000, 60000], [68000, 86000]]:
			var state: Dictionary = Match.new_state(rules)
			state.fighters[who].x = places[0]
			state.fighters[1 - who].x = places[1]
			state.scene_left = 300
			state.scene_by[who] = 1
			var least: float = 1.0
			var most: float = 0.0
			var heights: Array[float] = [height, height]
			var ticks: Array = range(MountainScene.HOP, MountainScene.DOWN)
			t.ok(ticks.size() > 100, "%d ticks up there are looked at" % ticks.size())
			for tick: int in ticks:
				var shot: Dictionary = MountainScene.camera(tick, state, rules, height, Vector3.ZERO)
				var head: Vector3 = MountainScene.bodies(tick, state, rules, heights,
						Vector3.ZERO, Vector3.ZERO).at[who] + Vector3.UP * height
				var over: float = _down_the_picture(shot, head)
				var floor_at: float = _down_the_picture(shot, MountainScene.places(state, rules).to)
				least = -1.0 if is_nan(over) else minf(least, over)
				most = 2.0 if is_nan(floor_at) else maxf(most, floor_at)
			t.ok(least > 0.15, "player %d from %s: %.3f down the picture" % [who, places, least])
			t.ok(most < 0.92, "player %d from %s: the floor %.3f down" % [who, places, most])


# How far down the picture a point is seen, from 0 at the top to 1.
func _down_the_picture(shot: Dictionary, point: Vector3) -> float:
	var ahead: Vector3 = (shot.to - shot.from).normalized()
	var up: Vector3 = ahead.cross(Vector3.UP).normalized().cross(ahead)
	var toward: Vector3 = point - shot.from
	# Behind the camera is nowhere in the picture: it fails both bounds.
	if toward.dot(ahead) <= 0.0:
		return NAN
	var rise: float = toward.dot(up) / toward.dot(ahead) / tan(deg_to_rad(shot.fov) * 0.5)
	return (1.0 - rise) * 0.5


# The two this far apart along x, with full bars.
func _start(apart: int) -> void:
	_scene.effects.clear()
	_scene.session.state = Match.new_state(_scene.session.rules)
	_scene.session.state.phase = "fight"
	for i: int in 2:
		var fighter: Dictionary = _scene.session.state.fighters[i]
		fighter.x = (apart >> 1) * (-1 if i == 0 else 1)
		fighter.energy = 300
	_tick(0)


func _tick(first: int) -> void:
	_scene.step([first, 0])
	_scene.view.draw_between(_scene._older, _scene.session.state, 1.0)
	_scene.effects.frame(1.0 / 60.0, false, _scene.session.state, _scene.session.rules)


func _own() -> StaffThrown:
	return _scene.effects.energy_show._own[0]


func _pebble(t: Check) -> void:
	var move: Dictionary = _scene.session.rules.fighters[0].moves["Spat Pebble"]
	_start(80000)
	_tick(InputWord.ENERGY)
	var checked: int = 0
	var off: float = 0.0
	var high: float = 0.0
	var age: int = 0
	var shown: bool = true
	for i: int in 80:
		_tick(0)
		var shots: Array = _scene.session.state.projectiles
		if shots.is_empty():
			continue
		age += 1
		# The first ticks carry it from the palm onto the line.
		if age <= int(StaffThrown.LEAVES) + 1:
			continue
		var drawn: Vector3 = _own()._pebble.position
		var ruled: Vector3 = Units.point(shots[0].x, shots[0].y, shots[0].z)
		off = maxf(off, Vector2(drawn.x - ruled.x, drawn.z - ruled.z).length())
		high = maxf(high, absf(drawn.y - ruled.y))
		checked += 1
		shown = shown and _own()._pebble.visible
	var half: float = float(int(move.cover)) / Units.METER
	t.ok(checked > 10 and off <= half, "the pebble is over its shot (%d ticks, %.3f m)" % [checked, off])
	t.ok(shown, "it is drawn all the way")
	t.ok(high <= StaffThrown.ARC + 0.001, "and no higher off it than its arc (%.3f m)" % high)


func _pillar(t: Check, struck: bool) -> void:
	var move: Dictionary = _scene.session.rules.fighters[0].moves["Jade Pillar"]
	_start(50000)
	_tick(InputWord.RIGHT | InputWord.ENERGY)
	if not struck:
		# Out of its way once it can no longer follow.
		for i: int in LONGEST:
			if int(_scene.session.state.fighters[0].attack_tick) \
					> int(move.start) - int(_scene.session.rules.combat.beam_lock_ticks):
				break
			_tick(0)
		t.ok(int(_scene.session.state.fighters[0].attack_tick)
				> int(move.start) - int(_scene.session.rules.combat.beam_lock_ticks), "it can no longer follow")
		_scene.session.state.fighters[1].z = 40000
	for i: int in LONGEST:
		if int(_scene.session.state.fighters[0].attack_tick) >= int(move.start) + int(move.live) - 2 \
				and int(_scene.session.state.freeze) == 0:
			break
		_tick(0)
	t.ok(int(_scene.session.state.fighters[0].attack_tick) >= int(move.start) + int(move.live) - 2
			and int(_scene.session.state.freeze) == 0, "the pillar is full out and time runs")
	t.equal(_scene.session.state.fighters[0].attack, "Jade Pillar", "still in the pillar")
	var fighter: Dictionary = _scene.session.state.fighters[0]
	var from: Array[Vector3] = _scene.effects.energy_show.muzzle(fighter, move,
			_scene.session.rules)
	var pillar: Node3D = _own()._pillar
	var way: Vector3 = from[1]
	var back: Vector3 = pillar.position - from[0]
	var end: float = back.dot(way) + pillar._collar.position.y + pillar._collar.scale.y * 0.5
	t.ok(pillar.visible and pillar.basis.y.normalized().dot(way) > 0.999
			and (back - way * back.dot(way)).length() < 0.001, "the pillar lies on the beam's line")
	t.ok(back.dot(way) > -0.2, "and grows nothing behind him (%.2f)" % back.dot(way))
	var whole: float = float(int(move.reach) - int(move.from)) / Units.METER
	if not struck:
		t.ok(absf(end - whole) < 0.01, "missed, it ends where the beam does (%.2f of %.2f)" % [end, whole])
		return
	var other: Dictionary = _scene.session.state.fighters[1]
	var past: float = (Units.point(other.x, 0, other.z) - from[0]).dot(way) + StaffThrown.PAST
	t.ok(past < whole and absf(end - past) < 0.05,
			"struck, its end comes to rest past the other (%.2f of %.2f)" % [end, past])


# Wherever the Ultimate strikes, he, his staff and the other's head end inside.
func _places(t: Check) -> void:
	var rules: Dictionary = Loader.load_rules(["shihou", "itsuki"]).rules
	var radius: float = float(rules.arena.radius) / Units.METER
	var worst: float = 0.0
	for turn: int in 16:
		for facing: int in 8:
			for view: int in [0, 16384, 32768, 49152]:
				var state: Dictionary = Match.new_state(rules)
				state.scene_by = [1, 0]
				state.scene_left = 100
				state.view = view
				var edge: float = radius - 0.4
				var at := Vector2.from_angle(TAU * turn / 16.0) * edge
				var from: Vector2 = at + Vector2.from_angle(TAU * facing / 8.0) * 1.5
				from = from.limit_length(edge)
				for pair: Array in [[0, from], [1, at]]:
					state.fighters[pair[0]].x = roundi(pair[1].x * Units.METER)
					state.fighters[pair[0]].z = roundi(pair[1].y * Units.METER)
				var spots: Dictionary = MountainScene.places(state, rules)
				for spot: Vector3 in [spots.rest, spots.staff,
						spots.to + (spots.head as Vector3) * MountainScene.FALLEN]:
					worst = maxf(worst, Vector2(spot.x, spot.z).length())
	t.ok(worst <= radius, "the scene ends inside the wall (%.2f of %.2f)" % [worst, radius])


# A full bar alone reaches the set share of a move's glow, eased into.
func _jade(t: Check) -> void:
	var rules: Dictionary = Loader.load_rules(["shihou", "itsuki"]).rules
	var fighter: Dictionary = Match.new_state(rules).fighters[0]
	var jade := Jade.new()
	fighter.energy = 0
	jade.show(fighter, rules, 1.0 / 60.0)
	t.equal(jade.level, 0.0, "dark at an empty bar")
	fighter.energy = 300
	jade.show(fighter, rules, Jade.EASE * Jade.FULL_BAR * 0.5)
	t.ok(absf(jade.level - Jade.FULL_BAR * 0.5) < 0.001, "eased (%.3f)" % jade.level)
	jade.show(fighter, rules, 1.0)
	t.ok(absf(jade.level - 0.4) < 0.001, "two fifths at a full bar")
	fighter.attack = "Jade Pillar"
	jade.show(fighter, rules, 1.0)
	t.equal(jade.level, 1.0, "all of it in a move of Energy")
