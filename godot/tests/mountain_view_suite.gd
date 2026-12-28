# Corners of the staff fighter's drawing: the scene at the wall, what shows when,
# and what one fighter's drawing must not leave behind for the next. Stand-ins.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Match := preload("res://sim/match.gd")
const InputWord := preload("res://sim/input_word.gd")
const Loader := preload("res://data/loader.gd")
const Versus := preload("res://modes/versus.gd")
const MatchView := preload("res://view/match_view.gd")
const Looks := preload("res://view/energy/looks.gd")
const MountainScene := preload("res://view/energy/mountain_scene.gd")
const StoneStaff := preload("res://view/energy/stone_staff.gd")
const Units := preload("res://view/units.gd")

var _scene: Versus


func run(t: Check) -> void:
	_wall(t)
	_falls_when_it_lands(t)
	_no_direction(t)
	var tree := Engine.get_main_loop() as SceneTree
	var models: bool = MatchView.models
	MatchView.models = false
	_scene = (load("res://modes/versus.tscn") as PackedScene).instantiate()
	_scene.fighters.assign(["shihou", "itsuki"])
	tree.root.add_child(_scene)
	_scene.set_physics_process(false)
	_scene.set_process(false)
	await tree.process_frame
	_wrap(t)
	_other_show(t)
	_next_pebble(t)
	_beside_the_pillar(t)
	_other_fighter(t)
	tree.root.remove_child(_scene)
	_scene.free()
	MatchView.models = models
	await tree.process_frame


func _scene_state(rules: Dictionary, mine: Vector2, theirs: Vector2) -> Dictionary:
	var state: Dictionary = Match.new_state(rules)
	var spots: Array[Vector2] = [mine, theirs]
	for i: int in 2:
		state.fighters[i].x = roundi(spots[i].x * Units.METER)
		state.fighters[i].z = roundi(spots[i].y * Units.METER)
	state.scene_by = [1, 0]
	state.scene_left = 300
	return state


# Wherever the wall is, he ends beside the fallen one, never on their chest.
func _wall(t: Check) -> void:
	var rules: Dictionary = Loader.load_rules(["shihou", "itsuki"]).rules
	var edge: float = float(rules.arena.radius) / Units.METER - 0.35
	var least: float = 9.0
	for turn: int in 64:
		for facing: int in 16:
			for view: int in [0, 16384, 32768, 49152]:
				var at := Vector2.from_angle(TAU * turn / 64.0) * edge
				var from: Vector2 = (at + Vector2.from_angle(TAU * facing / 16.0) * 1.15) \
						.limit_length(edge)
				var state: Dictionary = _scene_state(rules, from, at)
				state.view = view
				var spots: Dictionary = MountainScene.places(state, rules)
				var chest: Vector3 = spots.to + (spots.head as Vector3) * MountainScene.CHEST
				least = minf(least, chest.distance_to(spots.rest))
	t.ok(least > 0.55, "he stands clear of their chest (%.2f m)" % least)


func _falls_when_it_lands(t: Check) -> void:
	var rules: Dictionary = Loader.load_rules(["shihou", "itsuki"]).rules
	var state: Dictionary = _scene_state(rules, Vector2(-1, 0), Vector2(1, 0))
	var heights: Array[float] = [1.6, 1.8]
	var lies: Array = []
	for tick: float in [MountainScene.LAND - 1.0, float(MountainScene.LAND)]:
		var bodies: Dictionary = MountainScene.bodies(tick, state, rules, heights,
				Vector3.ZERO, Vector3.ZERO)
		lies.append(bodies.pose[1].get("action", "") == "lie")
	t.equal(lies, [false, true], "they go down as it lands, not under it in the air")


func _no_direction(t: Check) -> void:
	var column := StoneStaff.new()
	column.span(Vector3.ONE, Vector3.ONE, 0.3, 0.0)
	t.ok(absf(column.basis.determinant() - 1.0) < 0.001, "a column of no length still stands")
	column.free()


# The hand wrap shows on the staff at hand size only.
func _wrap(t: Check) -> void:
	var rules: Dictionary = _scene.session.rules
	var state: Dictionary = _scene_state(rules, Vector2(-1, 0), Vector2(1, 0))
	var whole: int = rules.fighters[0].moves["Five Finger Mountain"].scene
	var show: Node3D = _scene.effects.ultimate_show._others[Looks.of(0, rules).show]
	var seen: Array = []
	for tick: int in range(MountainScene.DROP - 24, MountainScene.SHRINK):
		state.scene_left = whole - tick
		show.draw(state, rules, 1.0, _scene.effects.effects)
		if show._wrap.visible:
			seen.append(tick)
	t.equal(seen, [], "no wrap on empty ground as the grown staff lets go")
	state.scene_left = whole - MountainScene.HOP - 8
	show.draw(state, rules, 1.0, _scene.effects.effects)
	t.ok(show._wrap.visible, "and one at the hands while it is small")
	show.clear()


# Another look's scene right after Itsuki's: its own picture stays.
func _other_show(t: Check) -> void:
	var rules: Dictionary = _scene.session.rules
	var state: Dictionary = _scene_state(rules, Vector2(-1, 0), Vector2(1, 0))
	var shows: Node3D = _scene.effects.ultimate_show
	shows._playing = true
	shows.draw(state, rules, 1.0, _scene.effects.effects)
	t.ok(shows._others[Looks.of(0, rules).show].visible, "the mountain is not cleared as it starts")
	shows.clear()


func _tick(first: int) -> void:
	_scene.step([first, 0])
	_draw()


func _draw() -> void:
	_scene.view.draw_between(_scene._older, _scene.session.state, 1.0)
	_scene.effects.frame(1.0 / 60.0, false, _scene.session.state, _scene.session.rules)


func _start() -> void:
	_scene.effects.clear()
	_scene.session.state = Match.new_state(_scene.session.rules)
	_scene.session.state.phase = "fight"
	_scene.session.state.fighters[0].x = -40000
	_scene.session.state.fighters[1].x = 40000
	_scene.session.state.fighters[0].energy = 300
	_tick(0)


# One pebble in the place of another, with no frame between them without one.
func _next_pebble(t: Check) -> void:
	_start()
	_tick(InputWord.ENERGY)
	for i: int in 45:
		_tick(0)
		if not _scene.session.state.projectiles.is_empty() and i > 30:
			break
	var own: Node3D = _scene.effects.energy_show._own[0]
	var shot: Dictionary = _scene.session.state.projectiles[0]
	var began: int = own._thrown_at
	shot.x = int(shot.x) - 20000
	_scene.session.state.tick = int(_scene.session.state.tick) + 1
	_scene.view.older_drawn = _scene.session.state
	_draw()
	t.ok(own._thrown_at > began, "a new pebble leaves the palm afresh")


# Somebody reeling beside the pillar, which never touched them, leaves it whole.
func _beside_the_pillar(t: Check) -> void:
	var move: Dictionary = _scene.session.rules.fighters[0].moves["Jade Pillar"]
	_start()
	_tick(InputWord.RIGHT | InputWord.ENERGY)
	var other: Dictionary = {}
	for i: int in 120:
		var mine: Dictionary = _scene.session.state.fighters[0]
		other = _scene.session.state.fighters[1]
		if int(mine.attack_tick) > int(move.start) - int(_scene.session.rules.combat.beam_lock_ticks):
			other.z = 40000
			other.action = "stagger"
			other.action_tick = 1
			other.stun_left = 20
		if int(mine.attack_tick) >= int(move.start) + int(move.live) - 2:
			break
		_tick(0)
	_draw()
	var pillar: Node3D = _scene.effects.energy_show._own[0]._pillar
	var long: float = pillar._collar.position.y + pillar._collar.scale.y * 0.5
	t.ok(pillar.visible and long > 10.0, "the pillar runs its length (%.1f m)" % long)


func _other_fighter(t: Check) -> void:
	_start()
	_tick(InputWord.ENERGY)
	var shows: Node3D = _scene.effects.energy_show
	var old: Node3D = shows._own[0]
	var names: Array[String] = ["itsuki", "itsuki"]
	var fresh: Dictionary = Match.new_state(_scene.session.rules)
	shows.draw(fresh, Loader.load_rules(names).rules, _scene.view, 1.0)
	t.ok(shows._own[0] == null and old.get_parent() == null,
			"nothing of the last fighter's drawing is left")
