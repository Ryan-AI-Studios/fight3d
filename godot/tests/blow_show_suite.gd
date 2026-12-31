# How a blow is drawn: the large shapes behind the one struck, a glint and a star in front,
# dust rolling away, the ribbon eaten in the freeze, and the struck body
# shivering through it with its feet where they are.
extends RefCounted

const Effects := preload("res://view/effects/effects.gd")
const Layers := preload("res://view/effects/layers.gd")
const Shiver := preload("res://view/shiver.gd")
const Loader := preload("res://data/loader.gd")
const Match := preload("res://sim/match.gd")
const Attacks := preload("res://sim/attacks.gd")
const Check := preload("res://tests/check.gd")
const StageParts := preload("res://view/stage/parts.gd")

const TICK: float = 1.0 / 60.0


func run(t: Check) -> void:
	_behind(t)
	_dust(t)
	_shiver(t)
	_calm_launch(t)
	_trail_behind(t)
	_eaten_in_every_freeze(t)
	_seeds_hold(t)
	_floor_light(t)


func _hit(kind: String, extra: Dictionary = {}) -> Effects:
	var effects := Effects.new()
	var event: Dictionary = {"kind": kind, "position": Vector3(0.0, 1.1, 0.0), "direction": Vector3.RIGHT,
			"strength": 0.9, "style": 0, "color": Color.BLUE, "target": Vector3(0.3, 0.0, 0.0)}
	event.merge(extra, true)
	effects.play(event)
	return effects


func _playing(effects: Effects, kind: String) -> Array:
	return ((effects.layers.get("_pools") as Dictionary)[kind] as Array).filter(
			func(layer: Layers.Layer) -> bool: return layer.active)


func _glints(effects: Effects) -> int:
	return _playing(effects, "rich").filter(func(layer: Layers.Layer) -> bool:
			return int(layer.values.kind) == 2).size()


func _behind(t: Check) -> void:
	for kind: String in ["hit", "launch", "counter"]:
		var effects: Effects = _hit(kind)
		var large: Array = _playing(effects, "back_rich")
		t.ok(large.size() >= 2 and not _playing(effects, "back_strands").is_empty(),
				kind + ": burst and sparks are of the kind a body hides")
		t.ok(large.all(func(layer: Layers.Layer) -> bool:
				return float(layer.values.lift) < 0.0 and not layer.values.has("hole_low")),
				kind + ": set back, with nothing to open")
		var front: Array = _playing(effects, "rich")
		t.ok(_glints(effects) == 1 and front.size() == 2 and front.all(func(layer: Layers.Layer) -> bool:
				return int(layer.values.kind) in [0, 2] and (layer.values.size as Vector2).x <= 0.5),
				kind + ": only a glint and a star in front, both small")
		for tick: int in 2:
			effects.advance(TICK)
		t.equal(_playing(effects, "rich").size(), _glints(effects), kind + ": the star is gone by tick 2")
		for tick: int in 2:
			effects.advance(TICK)
		t.equal(_playing(effects, "rich").size(), 0, kind + ": and the glint by tick 4")
		effects.free()
	# A light hit's star is all there is of it: white through the third tick, and
	# with no ink or dark round it to lie on a face.
	var poke: Effects = _hit("hit", {"strength": 0.3})
	var star: Array = _playing(poke, "rich").filter(
			func(layer: Layers.Layer) -> bool: return int(layer.values.kind) == 0)
	t.ok(star.size() == 1 and float(star[0].values.get("clean", 0.0)) == 1.0
			and float(star[0].values.get("core", 0.0)) * float(star[0].life) >= 3.0 * TICK,
			"a light hit's star is clean and white through tick 3")
	poke.free()
	var heavy: Effects = _hit("hit")
	var burst: Array = _playing(heavy, "back_rich").filter(
			func(layer: Layers.Layer) -> bool: return int(layer.values.kind) == 1)
	t.ok((burst[0].values.size as Vector2).x > (burst[0].values.size as Vector2).y,
			"a heavy burst is longest along the blow")
	var silk: Effects = _hit("hit", {"style": 1})
	t.ok(float(_playing(silk, "back_strands")[0].values.curve)
			> float(_playing(heavy, "back_strands")[0].values.curve), "Shihou's sparks curl, Itsuki's run straight")
	silk.free()
	heavy.free()
	# The one struck stands deeper than the contact: the shapes go behind him.
	var near: Effects = _hit("hit")
	var deep: Effects = _hit("hit", {"target": Vector3(0.3, 0.0, -0.8)})
	t.ok(float(_playing(deep, "back_rich")[0].values.lift)
			< float(_playing(near, "back_rich")[0].values.lift) - 0.7, "set back past a body that stands deeper")
	near.free()
	deep.free()
	# Struck again in the same flight: with reduced flash nothing large and no
	# dust, or the picture changes once more than it may. With full flash as ever.
	for calm: bool in [true, false]:
		var second: Effects = _hit("hit", {"again": true, "calm": calm, "target": Vector3(0.3, 0.6, 0.0)})
		t.equal(_playing(second, "back_rich").is_empty(), calm, "a second blow's large shapes, calm %s" % calm)
		second.free()
	var light: Effects = _hit("hit", {"strength": 0.3})
	t.equal(_playing(light, "back_rich").size(), 0, "a light hit has nothing large")
	light.free()


func _dust(t: Check) -> void:
	var right: Effects = _hit("hit")
	var left: Effects = _hit("hit", {"direction": Vector3.LEFT, "target": Vector3(-0.3, 0.0, 0.0)})
	var puff: Layers.Layer = _playing(right, "dust")[0]
	t.ok(float(puff.values.away) > 0.9 and float(_playing(left, "dust")[0].values.away) < -0.9,
			"dust rolls away from the blow")
	t.ok(puff.node.position.x > 0.3 and puff.node.position.y < 0.5, "low, behind the one struck")
	right.free()
	left.free()
	var air: Effects = _hit("hit", {"target": Vector3(0.3, 0.6, 0.0)})
	t.equal(_playing(air, "dust").size(), 0, "none under one struck in the air")
	air.free()
	var launch: Effects = _hit("launch")
	t.equal(_playing(launch, "dust").size(), 0, "a launcher's feet have the landing dust and no other")
	launch.free()
	# A launched body's landing comes among the changes its flight makes.
	var solid: Array[float] = []
	for strength: float in [0.2, 0.7]:
		var landing: Effects = Effects.new()
		landing.hits.puffs = func(_at: Vector3, _seed: float, much: float) -> void: solid.append(much)
		landing.play({"kind": "land", "position": Vector3.ZERO, "strength": strength})
		landing.free()
	t.ok(solid.size() == 2 and solid[1] < solid[0], "a launched body lands in fainter dust: %s" % [solid])
	var low: Effects = Effects.new()
	low.set_quality(0)
	low.play({"kind": "hit", "position": Vector3.UP, "direction": Vector3.RIGHT, "strength": 0.9,
			"target": Vector3(0.3, 0.0, 0.0)})
	var high: Effects = _hit("hit")
	t.ok((_playing(low, "dust")[0].values.size as Vector2).x
			< (_playing(high, "dust")[0].values.size as Vector2).x, "low quality makes it smaller")
	low.free()
	high.free()


func _shiver(t: Check) -> void:
	var rules: Dictionary = Loader.load_rules(["itsuki", "shihou"]).rules
	var state: Dictionary = Match.new_state(rules)
	var striker: Dictionary = state.fighters[0]
	var struck: Dictionary = state.fighters[1]
	Attacks.begin(striker, struck, "Heaven Splitter", true)
	struck.action = "stagger"
	struck.action_tick = 0
	var sides: Array[float] = []
	var reach: Array[float] = []
	for left: int in range(int(rules.combat.freeze_heavy), -1, -1):
		state.freeze = left
		var by: Vector3 = Shiver.offset(state, 1, rules)
		sides.append(by.x)
		reach.append(by.length())
	t.ok(is_equal_approx(reach[0], Shiver.HEAVY), "4 cm on the first tick of a heavy hit")
	t.ok(sides[0] * sides[1] < 0.0, "to and fro")
	t.ok(reach[0] > reach[4] and reach[4] > reach[-3], "dying out")
	t.ok(reach[-2] == 0.0 and reach[-1] == 0.0, "nothing on the freeze's last picture, nor after")
	var place := Transform3D(Basis(Vector3.UP, 0.7), Vector3(1.0, 0.0, 2.0))
	var ankles: Array = [Vector3(-0.35, 0.08, 0.1), Vector3(0.35, 0.08, -0.1)]
	var by := Vector3(Shiver.HEAVY, 0.0, 0.0)
	var motion: Transform3D = Shiver.motion(by, place, 1.15)
	var chest: Vector3 = place.origin + Vector3.UP * 1.15
	t.ok((motion * chest - chest).distance_to(by) < 0.012, "the chest goes the 4 cm along the blow")
	for ankle: Vector3 in ankles:
		var foot: Vector3 = place * ankle
		t.ok((motion * foot).distance_to(foot) < 0.005, "his feet all but stay")
		var toe: Vector3 = foot + Vector3(signf((foot - place.origin).x) * 0.12, -0.08, 0.0)
		t.ok((motion * toe).is_equal_approx(toe), "and what is on the floor does not move at all")
	place.origin.y = 0.5
	t.ok(Shiver.motion(by, place, 1.15).is_equal_approx(Transform3D(Basis(), by)),
			"in the air he shifts")
	t.ok(Shiver.motion(Vector3.ZERO, place, 1.15) == Transform3D.IDENTITY, "and then stands")
	state.freeze = int(rules.combat.freeze_heavy)
	t.ok(Shiver.offset(state, 1, rules) != Vector3.ZERO, "the one struck shivers in this freeze")
	t.ok(Shiver.offset(state, 0, rules) == Vector3.ZERO, "the striker does not move")
	struck.parried = 1
	t.ok(Shiver.offset(state, 1, rules) == Vector3.ZERO, "nor one whose blow was deflected")
	struck.parried = 0
	struck.action = "blockstun"
	t.ok(Shiver.offset(state, 1, rules) == Vector3.ZERO, "nor one who guarded")
	Attacks.clear(striker)
	Attacks.begin(striker, struck, "First Wind", true)
	struck.action = "stagger"
	state.freeze = int(rules.combat.freeze_light)
	t.ok(is_equal_approx(Shiver.offset(state, 1, rules).length(), Shiver.LIGHT), "1.5 cm for a light one")
	# The balance table may set a freeze this short.
	for whole: int in [1, 0]:
		rules.combat.freeze_light = whole
		state.freeze = whole
		var short: Vector3 = Shiver.offset(state, 1, rules)
		t.ok(short.is_finite() and short == Vector3.ZERO, "a freeze of %d: %s" % [whole, short])


func _calm_launch(t: Check) -> void:
	for reduced: bool in [false, true]:
		var effects := Effects.new()
		effects.set_reduced_flash(reduced)
		effects.play({"kind": "swing", "who": 0, "position": Vector3.UP, "direction": Vector3.RIGHT,
				"duration": 0.5})
		effects.play({"kind": "launch", "who": 0, "position": Vector3.UP, "direction": Vector3.RIGHT,
				"strength": 0.7})
		var trail: RefCounted = (effects.get("_trails") as Array)[0]
		t.equal(trail.get("_done"), reduced, "the trail ends at contact only under reduced flash")
		t.equal(_glints(effects), 0 if reduced else 1, "and there is no glint there")
		effects.free()


func _trail_behind(t: Check) -> void:
	for case: Array in [["launch", 0.7], ["hit", 0.7], ["counter", 0.7], ["hit", 0.3]]:
		var effects := Effects.new()
		var swing: Dictionary = {"kind": "swing", "who": 0, "position": Vector3.UP,
				"direction": Vector3.RIGHT, "duration": 0.5}
		effects.play(swing)
		effects.play({"kind": case[0], "who": 0, "position": Vector3.UP, "direction": Vector3.RIGHT,
				"strength": case[1]})
		var trail: RefCounted = (effects.get("_trails") as Array)[0]
		var material := (trail.get("node") as MeshInstance3D).material_override as ShaderMaterial
		t.equal((material.get_shader_parameter("behind") as Vector4).w, 1.0,
				"%s %.1f: the trail goes behind the one struck, so that his face is seen" % [case[0], case[1]])
		effects.free()


# Whatever froze the two, a ribbon on screen is eaten away in that freeze: the
# striker's own, and one the other had only just begun.
func _eaten_in_every_freeze(t: Check) -> void:
	for kind: String in ["hit", "launch", "counter", "block", "deflect", "clash"]:
		var effects := Effects.new()
		for who: int in 2:
			effects.play({"kind": "swing", "who": who, "position": Vector3.UP, "direction": Vector3.RIGHT,
					"duration": 0.5})
		effects.advance(TICK)
		effects.play({"kind": kind, "who": 0, "position": Vector3.UP, "direction": Vector3.RIGHT,
				"strength": 0.7})
		var trails: Array = (effects.get("_trails") as Array).filter(
				func(trail: RefCounted) -> bool: return trail.get("active"))
		for tick: int in 3:
			effects.advance(TICK, true)
		t.ok(not trails.is_empty() and trails.all(func(trail: RefCounted) -> bool:
				var eaten: float = (trail.get("node") as MeshInstance3D).material_override.get_shader_parameter("eaten")
				return eaten > 0.0), kind + ": eaten from the first ticks of the freeze")
		for tick: int in 9:
			effects.advance(TICK, true)
		t.ok(trails.all(func(trail: RefCounted) -> bool: return not trail.get("active")),
				kind + ": and gone before the freeze is long over")
		effects.free()


# Later bursts take their shape from how many seeds came before: the same count
# whatever dust is drawn and at any quality. Reduced flash leaves out the rings
# of light, a launch's and a knockdown's, and their two seeds with them.
func _seeds_hold(t: Check) -> void:
	var seeds: Array = []
	for case: Array in [[true, true, 2, false], [false, true, 2, false], [true, false, 2, false],
			[true, true, 0, false], [true, true, 2, true]]:
		var effects := Effects.new()
		if case[0]:
			effects.hits.puffs = func(_at: Vector3, _seed: float, _solid: float) -> void: pass
		StageParts.dust = case[1]
		effects.set_quality(case[2])
		effects.set_reduced_flash(case[3])
		for event: Array in [["hit", 0.3], ["hit", 0.9], ["counter", 0.9], ["block", 0.4], ["deflect", 0.7],
				["launch", 0.7], ["knockdown", 0.7], ["land", 0.5]]:
			effects.play({"kind": event[0], "strength": event[1], "position": Vector3.UP,
					"direction": Vector3.RIGHT, "target": Vector3(0.3, 0.0, 0.0)})
		seeds.append(effects.hits.get("_seed"))
		effects.free()
	StageParts.dust = true
	t.equal(seeds.slice(0, 4), [seeds[0], seeds[0], seeds[0], seeds[0]], "the same seeds drawn: %s" % [seeds])
	t.ok(is_equal_approx(fposmod(seeds[0] - seeds[4], 7.0), 2.0 * 0.3819),
			"two seeds fewer with reduced flash: %s" % [seeds])


# The floor light falls evenly. A heavy blow's is lower than a Counter Hit's,
# and a launch adds a low one of its own.
func _floor_light(t: Check) -> void:
	for case: Array in [["hit", "2.4"], ["counter", "3.4"], ["launch", "2.4 1.4"]]:
		var effects := Effects.new()
		effects.play({"kind": case[0], "strength": 0.9, "position": Vector3.UP,
				"direction": Vector3.RIGHT})
		var lit: Array = effects.layers._lights.filter(
				func(layer: RefCounted) -> bool: return layer.active)
		var peaks: Array = lit.map(func(layer: RefCounted) -> String: return "%.1f" % layer.peak)
		t.equal(" ".join(peaks), case[1], case[0] + ": its floor light")
		# Each light halfway through its own life, the shortest first.
		lit.sort_custom(func(a: RefCounted, b: RefCounted) -> bool: return a.life < b.life)
		var gone: float = 0.0
		for light: RefCounted in lit:
			effects.advance(light.life * 0.5 - gone)
			gone = light.life * 0.5
			t.ok(absf(light.node.light_energy - light.peak * 0.5) < 0.01,
					case[0] + ": half gone halfway, at %s" % light.node.light_energy)
		effects.free()
