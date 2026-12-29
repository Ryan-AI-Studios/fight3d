# Small points of the fight's display: what a Deflect cancels, when a thrown
# body slams, and lines that must not run into each other.
extends RefCounted

const Versus := preload("res://modes/versus.gd")
const Contacts := preload("res://view/match_contacts.gd")
const Gait := preload("res://view/gait.gd")
const Kit := preload("res://tests/sim_kit.gd")


func run(t: RefCounted) -> void:
	var scene: Versus = (load("res://modes/versus.tscn") as PackedScene).instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(scene)
	scene.set_physics_process(false)
	scene.set_process(false)
	scene.session.state.phase = "fight"
	_deflected_swing(t, scene)
	_slam(t, scene)
	_dash_chain(t)
	var notice: Label = scene.hud._notice
	var message: Label = scene.effects._message
	t.ok(message.offset_bottom <= notice.offset_top, "a setting's line is above the notice")
	scene.hud.set_lines("help", "one\ntwo\nthree", "a\nb\nc")
	t.ok(notice.offset_bottom <= message.offset_top,
			"a long notice over move names stands above the setting's line too")
	scene.hud.set_lines("help", "one", "")
	t.ok(message.offset_bottom <= notice.offset_top, "and a short one goes back")
	scene.free()


# A swing still waiting when its cut is deflected never starts a trail.
func _deflected_swing(t: RefCounted, scene: Versus) -> void:
	var state: Dictionary = scene.session.state
	var rules: Dictionary = scene.session.rules
	var swing: Dictionary = Contacts.read([{"id": 2, "tick": state.tick, "kind": "swing", "who": 0,
			"x": 0, "y": 0, "z": 0, "strength": 75, "move": "Straight Cut"}], state, rules)[0]
	scene.effects._tick = state.tick
	scene.effects._landing.append([swing, {}])
	scene.effects.observe([{"id": 3, "tick": state.tick, "kind": "deflected", "who": 1, "x": 0,
			"y": 8000, "z": 0, "strength": 0, "move": ""}], state, rules)
	scene.effects._land_blows(false)
	t.equal(scene.effects._swinging[0], "", "the deflected swing never starts")


# A thrown body is still in the air when a dropped one would be down.
func _slam(t: RefCounted, scene: Versus) -> void:
	var rules: Dictionary = scene.session.rules
	var thrown: Dictionary = scene.session.state.fighters[1]
	thrown.action = "fall"
	scene.effects._slam[1] = {"kind": "hit", "position": Vector3.ZERO}
	var waiting: Array = []
	for tick: int in [int(rules.combat.fall_ticks) - 5, int(rules.combat.fall_ticks) - 1]:
		thrown.action_tick = tick
		scene.effects._land_dust(1, thrown, rules)
		waiting.append(scene.effects._slam[1] != null)
	t.equal(waiting, [true, false], "the slam waits for the thrown body to land")


# A second dash out of the first goes the new way, and the lean and the sword
# come over and out of it a little at a time.
func _dash_chain(t: RefCounted) -> void:
	var k := Kit.new()
	var gait := Gait.new()
	var ways: Array[Vector3] = []
	var restarts: int = 0
	var records: Array = []
	for i: int in 60:
		var word: int = Kit.U if i < 2 else (Kit.D if i >= 12 and i < 14 else 0)
		k.hold(0, word)
		var fighter: Dictionary = k.fighter(1)
		gait.observe(fighter, k.rules, k.state.tick)
		records.append(gait.record(k.state.tick))
		if fighter.action == "step" and int(fighter.action_tick) == 1:
			restarts += 1
		if fighter.action == "dash" and int(fighter.action_tick) > 3 \
				and int(fighter.action_tick) < 9:
			ways.append(records[-1].way)
	t.equal(restarts, 2, "one dash chains into another")
	t.ok(ways[0].dot(ways[-1]) < -0.9, "and the second goes its own way: %s, %s" % [ways[0], ways[-1]])
	var worst: Vector2 = Vector2.ZERO
	var leant: float = 0.0
	for i: int in range(1, records.size()):
		leant = maxf(leant, absf(records[i].tilt))
		worst.x = maxf(worst.x, absf(records[i].tilt - records[i - 1].tilt))
		worst.y = maxf(worst.y, ((records[i].drag as Vector3) - records[i - 1].drag).length())
	t.ok(leant > 0.2 and worst.x <= 0.081 and worst.y <= 0.301,
			"lean and sword never jump: leant %f, steps %s" % [leant, worst])
	t.ok(is_zero_approx(records[-1].tilt) and (records[-1].drag as Vector3).length() < 0.001,
			"and both come back to rest")
