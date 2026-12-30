# The camera and the stage answering a blow: who moves the view, that it comes
# back, and what each part leaves when switched off.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Parts := preload("res://view/stage/parts.gd")
const Moves := preload("res://view/stage/camera_moves.gd")
const Stage := preload("res://view/stage/blow_stage.gd")
const Effects := preload("res://view/effects/effects.gd")
const EffectParts := preload("res://view/effect_parts.gd")
const Reactions := preload("res://sim/reactions.gd")
const Versus := preload("res://modes/versus.gd")
const Spec := preload("res://view/effects/spec.gd")

const MID := Vector3(0.0, 0.95, 0.0)
const NONE := Vector2.ZERO


func run(t: Check) -> void:
	_curves(t)
	_tiers(t)
	_settings(t)
	_marks(t)
	_dimming(t)
	_one_dust(t)
	_landings(t)
	_left_dim(t)
	_dust_in_time(t)


func _curves(t: Check) -> void:
	for tier: String in Moves.KNOCK:
		t.ok(float(Moves.KNOCK[tier][0]) > 0.0 and float(Moves.KNOCK[tier][1]) > 0.0
				and float(Moves.KNOCK[tier][0]) <= float(Moves.KNOCK.slam[0]), "a slam jolts hardest, " + tier)
	t.ok(Moves.knock(0.0, 9.0, 0.3, Vector2(0.0, -1.0)).y < -0.9, "the first kick is along the blow")
	var down := Vector2(0.0, -1.0)
	t.ok(Moves.knock(0.0, 9.0, 0.3, down, 3.0) == Moves.knock(0.0, 9.0, 0.3, down)
			and Moves.knock(6.0, 9.0, 0.3, down, float(Moves.FALL_BY.launch)).length()
			< Moves.knock(6.0, 9.0, 0.3, down).length() * 0.6,
			"a launcher's kick is as hard and dies sooner")
	t.ok(Moves.knock(10.0, 9.0, 0.3, Vector2(0.0, -1.0)) != NONE, "it lasts past the freeze")
	t.equal(Moves.knock(15.0, 9.0, 0.3, Vector2(0.0, -1.0)), NONE, "and ends 6 ticks after it")
	t.ok(Moves.step(1.0, 9.0) == 1.0, "the step is there in 2 ticks")
	t.equal(Moves.step(9.0, 9.0), 1.0, "and held through the freeze")
	t.equal(Moves.step(21.0, 9.0), 0.0, "and back 12 ticks later")


func _state(tick: int, freeze: int = 9, phase: String = "fight") -> Dictionary:
	return {"tick": tick, "freeze": freeze, "scene_left": 0, "phase": phase,
			"fighters": [{"x": -6000, "z": 0}, {"x": 6000, "z": 0}]}


func _blow(id: int, tier: String) -> Dictionary:
	return {"id": id, "tier": tier, "by": 0, "on": 1}


# The camera as the view leaves it, moved by the stage at a tick.
func _seen(stage: Stage, tick: int, reduced: bool = false, old: Vector2 = NONE) -> Transform3D:
	var camera := Camera3D.new()
	camera.position = MID + Vector3(0.0, 1.3, 6.5)
	camera.basis = Basis.looking_at(MID - camera.position)
	camera.position += camera.basis.x * old.x + camera.basis.y * old.y
	stage.frame(camera, _state(tick), old, MID, reduced)
	var result: Transform3D = camera.transform
	camera.free()
	return result


func _still() -> Transform3D:
	var stage := Stage.new()
	var result: Transform3D = _seen(stage, 100)
	stage.free()
	return result


func _tiers(t: Check) -> void:
	var still: Transform3D = _still()
	for tier: String in ["block", "light"]:
		var stage := Stage.new()
		stage.feel([_blow(1, tier)], _state(100))
		t.equal(_seen(stage, 101), still, "no camera for a " + tier)
		stage.free()
	for tier: String in ["heavy", "counter", "launch", "slam", "last"]:
		var stage := Stage.new()
		stage.feel([_blow(1, tier)], _state(100))
		var moved: Transform3D = _seen(stage, 102)
		t.ok(not moved.is_equal_approx(still), "the view moves for " + tier)
		var closer: bool = moved.origin.distance_to(MID) < still.origin.distance_to(MID) - 0.1
		t.equal(closer, Moves.STEP.has(tier), "a step closer only where one belongs, " + tier)
		t.equal(_seen(stage, 102), moved, "the same every time it is drawn, " + tier)
		t.equal(_seen(stage, 160), still, "and it comes back, " + tier)
		t.equal(_seen(stage, 99), still, "nothing before the blow, " + tier)
		stage.free()
	var stage := Stage.new()
	for i: int in 3:
		stage.feel([_blow(i, "slam")], _state(100 + i * 4))
	t.equal(_seen(stage, 200), still, "after three in a row the view stands where it stood")
	stage.free()
	stage = Stage.new()
	stage.feel([_blow(1, "launch")], _state(100, 0))
	stage.feel([], _state(113, 0))
	t.ok(not _seen(stage, 113).is_equal_approx(still), "with no freeze the step still eases out")
	stage.free()


func _settings(t: Check) -> void:
	var still: Transform3D = _still()
	var stage := Stage.new()
	stage.feel([_blow(1, "slam")], _state(100))
	var full: Transform3D = _seen(stage, 100)
	var calm: Transform3D = _seen(stage, 100, true)
	t.ok(calm.origin.is_equal_approx(still.origin), "reduced flash has no step")
	t.ok(calm.basis.z.angle_to(still.basis.z) < full.basis.z.angle_to(still.basis.z) * 0.3,
			"and a quarter of the knock")
	Parts.shake = 0.0
	Parts.step = false
	t.ok(_seen(stage, 100, false, Vector2(0.05, 0.02)).is_equal_approx(still),
			"at nought nothing shakes the view")
	var effects := Effects.new()
	effects.play({"kind": "clash", "who": 0, "x": 0, "y": 0, "z": 0})
	effects.advance(0.01)
	t.equal(effects.shake_offset(), NONE, "nor a clash, which keeps the old shake")
	Parts.shake = 1.0
	effects.advance(0.01)
	t.ok(effects.shake_offset() != NONE, "which the setting brings back")
	Parts.step = true
	Parts.knock = false
	var stepped: Transform3D = _seen(stage, 100)
	t.ok(stepped.basis.is_equal_approx(still.basis) and not stepped.origin.is_equal_approx(still.origin),
			"the knock switched off, the step stays")
	Parts.step = false
	t.equal(_seen(stage, 100), still, "both off, the view is left alone")
	Parts.step = true
	Parts.knock = true
	Parts.turning = false
	t.ok(_seen(stage, 100).basis.is_equal_approx(still.basis), "moving, the camera does not turn")
	Parts.turning = true
	effects.free()
	stage.free()


func _marks(t: Check) -> void:
	var stage := Stage.new()
	stage.puff(Vector3.ZERO, 0.3, 0.9)
	stage.turn(_state(1))
	t.equal(stage.marks.rolling.size(), 0, "dust raised while loading is gone at the first tick")
	stage.feel([_blow(1, "heavy")], _state(100))
	t.equal(stage.marks.cracked.size(), 0, "no cracks under a heavy blow")
	for i: int in 6:
		stage.feel([_blow(10 + i, "slam")], _state(110 + i, 0))
	t.equal(stage.marks.cracked.size(), stage.marks.MOST, "cracks are capped")
	stage.feel([], _state(112))
	t.equal(stage.marks.cracked.size(), 1, "and gone again in a match gone back")
	stage.feel([], _state(400))
	t.equal(stage.marks.cracked.size(), 1, "they stay for the round")
	t.equal(stage.marks.rolling.size(), 0, "the dust does not")
	stage.feel([], _state(401, 0, "opening"))
	t.equal(stage.marks.cracked.size(), 0, "a new round has a whole floor")
	Parts.cracks = false
	Parts.dust = false
	stage.feel([_blow(30, "slam")], _state(500, 0))
	t.equal(stage.marks.cracked.size() + stage.marks.rolling.size(), 0, "both switch off")
	Parts.cracks = true
	Parts.dust = true
	stage.free()


func _dimming(t: Check) -> void:
	var effects := Effects.new()
	effects.play({"kind": "ultimate_start", "who": 0, "x": 0, "y": 0, "z": 0})
	var screen: Node = effects.screen
	effects.advance(1.0 / 60.0)
	var first: float = screen.call("dimmed")
	t.ok(first > 0.0 and first < 0.05 and screen.get("_flash_peak") == 0.0, "it dims, with no dark frame")
	for i: int in 24:
		effects.advance(1.0 / 60.0)
	t.ok(absf(float(screen.call("dimmed")) - 0.35) < 0.001, "to its depth")
	effects.play({"kind": "ultimate_end", "who": 0, "x": 0, "y": 0, "z": 0})
	for i: int in 60:
		effects.advance(1.0 / 60.0)
	t.equal(screen.call("dimmed"), 0.0, "and comes back")
	Parts.dim = false
	effects.play({"kind": "ultimate_start", "who": 1, "x": 0, "y": 0, "z": 0})
	t.ok(screen.get("_flash_peak") > 0.0, "switched off, the dark frame is back")
	Parts.dim = true
	effects.free()


# A slam has the stage's dust and no other; off, the blows raise their own.
func _one_dust(t: Check) -> void:
	var raised: Array = []
	for own: bool in [true, false]:
		Parts.dust = own
		var effects := Effects.new()
		var down: Dictionary = {"kind": "knockdown", "who": 1, "position": Vector3.ZERO}
		EffectParts.land(effects, [null, down], [null, down.duplicate()], [0, 0], 1,
				{"action": Reactions.FALL, "action_tick": 99, "x": 0, "z": 0, "who": 0},
				{"combat": {"fall_ticks": 40}, "fighters": [{"name": "Itsuki"}]})
		raised.append(effects.layers.active_count())
		t.ok(effects.hits.floor_dust, "and later blows raise dust again")
		effects.free()
	Parts.dust = true
	t.ok(raised[0] < raised[1], "a slam's own blows raise no dust under the stage's: %s" % [raised])


# Every landing and a launcher's feet have the stage's dust, smaller than a slam's;
# switched off, the blows raise their own again.
func _landings(t: Check) -> void:
	var stage := Stage.new()
	var effects := Effects.new()
	effects.hits.puffs = stage.puff
	stage.feel([], _state(100))
	var at: Dictionary = {"who": 1, "x": 0, "y": 0, "z": 0}
	for kind: String in ["knockdown", "land"]:
		var before: int = effects.layers.active_count()
		var rolling: int = stage.marks.rolling.size()
		effects.play(at.merged({"kind": kind}))
		t.equal(stage.marks.rolling.size(), rolling + 1, "the stage's dust for a " + kind)
		t.ok(float(stage.marks.rolling[-1][2]) < 0.7, "smaller than a slam's, " + kind)
		t.ok(effects.layers.active_count() - before <= 2, "and none of the blows' own, " + kind)
	t.equal(stage.marks.cracked.size(), 0, "with no cracks")
	var seeds: Array = []
	for own: bool in [true, false]:
		Parts.dust = own
		var fresh := Effects.new()
		fresh.hits.puffs = stage.puff
		fresh.play(at.merged({"kind": "land"}))
		seeds.append(fresh.hits.get("_seed"))
		fresh.free()
	Parts.dust = true
	t.equal(seeds[0], seeds[1], "later bursts keep their shape with the dust on or off")
	var before_dash: int = stage.marks.rolling.size()
	effects.play(at.merged({"kind": "land", "dash": true}))
	t.equal(stage.marks.rolling.size(), before_dash, "a dash is no landing")
	Parts.dust = false
	var rolled: int = stage.marks.rolling.size()
	var drawn: int = effects.layers.active_count()
	effects.play(at.merged({"kind": "land"}))
	t.equal(stage.marks.rolling.size(), rolled, "switched off, no dust of the stage's")
	t.ok(effects.layers.active_count() > drawn, "and the blow's own")
	Parts.dust = true
	var risen: int = stage.marks.rolling.size()
	effects.hits.glare = false
	effects.hits.launch(Spec.read({"kind": "launch", "who": 1}))
	t.equal(stage.marks.rolling.size(), risen, "with reduced flash the feet keep the old dust")
	effects.hits.glare = true
	effects.hits.launch(Spec.read({"kind": "launch", "who": 1}))
	t.equal(stage.marks.rolling.size(), risen + 1, "and otherwise have the stage's")
	effects.free()
	stage.free()


# However the Ultimate ends, the picture comes all the way back.
func _left_dim(t: Check) -> void:
	for how: String in ["broken off at once", "skipped part way", "drawn three times a tick"]:
		var effects := Effects.new()
		var screen: Node = effects.screen
		screen.call("darken", Color.BLACK, 0.7)
		for i: int in 30:
			screen.call("hold_drain", 0.0 if how == "broken off at once" else minf(i / 10.0, 1.0),
					Color.WHITE)
			effects.advance(1.0 / 60.0)
		if how == "drawn three times a tick":
			var last: float = screen.call("dimmed")
			for drain: float in [0.8, 0.6, 0.4, 0.2]:
				for i: int in 3:
					screen.call("hold_drain", drain, Color.WHITE)
					effects.advance(1.0 / 180.0)
					t.ok(float(screen.call("dimmed")) <= last + 0.0001, "never darker on the way back")
					last = screen.call("dimmed")
		# What the show does once there is no scene left to draw.
		screen.call("hold_drain", 0.0, Color.WHITE)
		screen.call("lift")
		for i: int in 30:
			effects.advance(1.0 / 60.0)
		t.equal(screen.call("dimmed"), 0.0, "as bright as before, " + how)
		effects.free()


# The stage's landing dust is filed under the tick it lands on, also after a match
# has gone back, so that it is not taken away as something not yet seen.
func _dust_in_time(t: Check) -> void:
	var scene: Versus = (load("res://modes/versus.tscn") as PackedScene).instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(scene)
	scene.set_physics_process(false)
	scene.set_process(false)
	scene.session.state.phase = "fight"
	for i: int in 20:
		scene.step([0, 0])
	scene.session.state.tick -= 8
	# As after a rewind the effects have already started over from.
	scene.effects._tick = int(scene.session.state.tick)
	scene.effects._falling[1] = {"id": 77, "kind": "knockdown", "who": 0, "position": Vector3.ZERO}
	scene.step([0, 0])
	var rolling: Array = scene.stage.marks.rolling
	t.equal([rolling.size(), rolling[0][1] if not rolling.is_empty() else -1],
			[1, int(scene.session.state.tick)], "the dust of a landing eight ticks back is there")
	scene.free()
