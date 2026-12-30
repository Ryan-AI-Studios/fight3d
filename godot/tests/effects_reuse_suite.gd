# What must hold when a pooled effect is used again, and the rules that came
# with that: nothing carries over from the last use.
extends RefCounted

const Effects := preload("res://view/effects/effects.gd")
const Layers := preload("res://view/effects/layers.gd")
const FlashBudget := preload("res://view/effects/flash_budget.gd")
const LabFighter := preload("res://view/effects/lab_fighter.gd")
const LabActions := preload("res://view/effects/lab_actions.gd")
const Spec := preload("res://view/effects/spec.gd")


func run(t: RefCounted) -> void:
	_idle_first(t)
	_defaults_return(t)
	_new_round(t)
	_beam_restart(t)
	_budget_edge(t)
	_openings(t)
	_beam_shape(t)
	_lab(t)
	_calm_ribbon(t)
	_calm_at_once(t)
	_null_ids(t)
	_lab_energy(t)


func _event(kind: String, extra: Dictionary = {}) -> Dictionary:
	var result: Dictionary = {"kind": kind, "position": Vector3(0.0, 1.2, 0.0), "direction": Vector3.RIGHT,
			"strength": 0.9, "style": 0}
	result.merge(extra, true)
	return result


func _pool(layers: Layers, kind: String) -> Array:
	return (layers.get("_pools") as Dictionary)[kind]


func _idle_first(t: RefCounted) -> void:
	var layers := Layers.new()
	var pool: Array = _pool(layers, "ring")
	layers.spawn("ring", Vector3.ZERO, 5.0, 0.0, {})
	# Fill the rest with short ones, let them finish, then ask for another.
	for i: int in pool.size() - 1:
		layers.spawn("ring", Vector3.ZERO, 0.1, 0.0, {})
	layers.advance(0.2)
	layers.spawn("ring", Vector3.ONE, 0.1, 0.0, {})
	t.ok(pool[0].active and pool[0].age > 0.1, "a long effect is not cut off while others are idle")
	layers.free()


func _defaults_return(t: RefCounted) -> void:
	var layers := Layers.new()
	var pool: Array = _pool(layers, "ring")
	for i: int in pool.size():
		layers.spawn("ring", Vector3.ZERO, 0.1, 0.0, {"lift": -0.6, "size": Vector2.ONE})
	t.equal(pool[0].material.get_shader_parameter("lift"), -0.6, "the lift was set")
	layers.advance(0.2)
	layers.spawn("ring", Vector3.ZERO, 0.1, 0.0, {"size": Vector2.ONE})
	t.equal(pool[0].material.get_shader_parameter("lift"), null, "an ultimate's lift does not stay on a ring")
	layers.free()


func _new_round(t: RefCounted) -> void:
	var effects := Effects.new()
	t.ok(effects.play(_event("hit", {"id": 12})), "first round")
	effects.clear()
	t.ok(effects.play(_event("hit", {"id": 12})), "the same tick in a new round plays")
	effects.free()


func _beam_restart(t: RefCounted) -> void:
	var effects := Effects.new()
	effects.play(_event("beam"))
	effects.advance(0.7)
	var beam: RefCounted = (effects.beams.get("_beams") as Array)[0]
	t.ok((beam.get("muzzle") as Node3D).visible, "a firing beam has its muzzle")
	effects.play(_event("beam", {"position": Vector3.ONE}))
	for part: String in ["body", "ground", "muzzle", "head"]:
		t.ok(not (beam.get(part) as Node3D).visible, "a restarted beam hides its old " + part)
	effects.free()


func _budget_edge(t: RefCounted) -> void:
	var budget := FlashBudget.new()
	t.ok(budget.take(0.0) and budget.take(0.0), "two at once")
	t.ok(not budget.take(1.0), "a flash exactly a second old still counts")
	t.ok(budget.take(1.001), "and no longer after that")


func _opened(effects: Effects, kind: String) -> float:
	var most: float = 0.0
	for layer: RefCounted in _pool(effects.layers, kind):
		if layer.get("active"):
			var value: Variant = (layer.get("material") as ShaderMaterial).get_shader_parameter("hole")
			most = maxf(most, value if value != null else 0.0)
	return most


func _busy(effects: Effects, kind: String) -> bool:
	return _pool(effects.layers, kind).any(func(layer: RefCounted) -> bool: return layer.get("active"))


## A beam's source burst stays whole for four ticks and is open over the one
## firing after; a small glint off the staff never opens.
func _openings(t: RefCounted) -> void:
	var effects := Effects.new()
	effects.hits.muzzle(Spec.read(_event("muzzle")))
	for tick: int in 4:
		effects.advance(1.0 / 60.0)
		t.ok(_busy(effects, "flash"), "the burst is there on tick %d" % (tick + 1))
		t.equal(_opened(effects, "flash"), 0.0, "and whole on tick %d" % (tick + 1))
	for tick: int in 4:
		effects.advance(1.0 / 60.0)
	t.equal(_opened(effects, "flash"), 1.0, "open by tick 8")
	effects.free()
	var small := Effects.new()
	small.play(_event("grow"))
	var playing: int = 0
	var most: float = 0.0
	for tick: int in 30:
		small.advance(1.0 / 60.0)
		if _busy(small, "flash"):
			playing += 1
			most = maxf(most, _opened(small, "flash"))
	t.ok(playing > 4, "the small one is watched")
	t.equal(most, 0.0, "and does not open on any tick")
	small.free()


func _beam_shape(t: RefCounted) -> void:
	var effects := Effects.new()
	var live: float = 10.0 / 60.0
	effects.play(_event("beam", {"length": 12.0, "width": 0.3, "duration": live, "strength": 1.0}))
	effects.advance(0.56)
	effects.advance(live - 0.03)
	var beam: RefCounted = (effects.beams.get("_beams") as Array)[0]
	var body := (beam.get("body") as MeshInstance3D).material_override as ShaderMaterial
	t.equal(body.get_shader_parameter("half_width"), 0.15, "the core is the hit width, whatever the strength")
	t.equal(body.get_shader_parameter("body_left"), 1.0, "full for the whole live time")
	var reach: Vector3 = body.get_shader_parameter("to_point")
	t.ok(absf(reach.x - 12.0) < 0.001, "the beam reaches its length")
	effects.advance(0.1)
	t.ok(body.get_shader_parameter("body_left") < 1.0, "it thins after the live time")
	effects.advance(0.2)
	t.ok(not (beam.get("body") as Node3D).visible, "and is gone")
	effects.free()
	for reduced: bool in [false, true]:
		var other := Effects.new()
		other.set_reduced_flash(reduced)
		other.play(_event("beam"))
		other.advance(0.56)
		var part: RefCounted = (other.beams.get("_beams") as Array)[0]
		var values := (part.get("body") as MeshInstance3D).material_override as ShaderMaterial
		t.equal(float(values.get_shader_parameter("punch")) > 0.0, not reduced, "only full flash has the hard first frame")
		t.ok((part.get("body") as Node3D).visible, "the beam shows either way")
		other.free()


func _lab(t: RefCounted) -> void:
	var effects := Effects.new()
	var fighters: Array[LabFighter] = []
	for i: int in 2:
		var fighter := LabFighter.new()
		fighter.build(1.7, i == 1)
		fighter.dress(i, Color.BLUE)
		fighters.append(fighter)
	var actions := LabActions.new(effects, fighters)
	actions.run("worst")
	for tick: int in 120:
		actions.advance(1.0 / 60.0)
	t.ok(not actions.get("_aura_on")[0] and fighters[0].energy < 0.3, "a timed aura leaves nothing stuck")
	actions.run("aura")
	t.ok(actions.get("_aura_on")[0], "and the next press turns the aura on")
	actions.reset()
	actions.run("worst")
	for tick: int in 25:
		actions.advance(1.0 / 60.0)
	t.ok(float(actions.get("_heavy_in")) > 0.0, "a heavy hit is pending")
	actions.run("worst")
	t.equal(actions.get("_heavy_in"), 0.0, "a second worst moment drops it")
	for fighter: LabFighter in fighters:
		fighter.free()
	effects.free()


## Turning reduced flash on changes what is already on screen, with no new event
## and no time passing.
func _calm_at_once(t: RefCounted) -> void:
	var effects := Effects.new()
	effects.play(_event("beam"))
	effects.play(_event("aura_start", {"who": 1}))
	effects.advance(0.56)
	effects.play(_event("ultimate_start"))
	effects.screen.flash(Color.BLACK, 0.8)
	effects.play(_event("counter"))
	effects.play(_event("swing", {"duration": 0.2}))
	var trail := (effects.get("_trails") as Array)[0].get("_material") as ShaderMaterial
	var aura := (effects.energy.get("_auras") as Array)[1].get("material") as ShaderMaterial
	var beam: RefCounted = (effects.beams.get("_beams") as Array)[0]
	var body := (beam.get("body") as MeshInstance3D).material_override as ShaderMaterial
	t.ok(float(body.get_shader_parameter("punch")) > 0.0, "the beam starts hard")
	t.equal(body.get_shader_parameter("power"), 1.0, "at full heat")
	t.equal(trail.get_shader_parameter("power"), 1.0, "the swing trail is bright")
	t.equal(aura.get_shader_parameter("power"), 1.0, "so is the aura")
	t.equal(_white(effects), 1.0, "a glint is white")
	t.ok(effects.screen.get("_flash_age") < effects.screen.FLASH_LIFE, "the full-picture flash is on")
	t.ok(effects.shake_offset() != Vector2.ZERO, "and the camera shakes")
	effects.set_reduced_flash(true)
	t.equal(trail.get_shader_parameter("power"), 0.35, "the trail dims at once")
	t.equal(aura.get_shader_parameter("power"), 0.35, "and the aura")
	t.equal(body.get_shader_parameter("punch"), 0.0, "a firing beam loses its hard frame at once")
	t.equal(body.get_shader_parameter("power"), 0.35, "and its heat")
	t.ok(not effects.hits.glare and effects.hits.heat == 0.35, "and so does the next contact")
	t.ok(_busy(effects, "rich"), "shapes already playing stay")
	t.equal(_white(effects), 0.0, "but lose their white")
	t.ok(effects.screen.get("_flash_age") >= effects.screen.FLASH_LIFE, "the full-picture flash ends")
	t.equal(effects.shake_offset(), Vector2.ZERO, "and the shake")
	effects.free()


func _white(effects: Effects) -> float:
	var most: float = 0.0
	for layer: RefCounted in _pool(effects.layers, "rich"):
		var value: Variant = (layer.get("material") as ShaderMaterial).get_shader_parameter("white")
		if layer.get("active") and value != null:
			most = maxf(most, value)
	return most


func _null_ids(t: RefCounted) -> void:
	var effects := Effects.new()
	t.ok(effects.play(_event("hit", {"id": null})), "an id of null is no id")
	t.ok(effects.play(_event("hit", {"id": null})), "so a second one plays too")
	effects.free()


func _lab_energy(t: RefCounted) -> void:
	var effects := Effects.new()
	var fighters: Array[LabFighter] = []
	for i: int in 2:
		var fighter := LabFighter.new()
		fighter.build(1.7, i == 1)
		fighter.dress(i, Color.BLUE)
		fighters.append(fighter)
	var actions := LabActions.new(effects, fighters)
	actions.run("charge")
	t.equal(fighters[0].energy, 1.0, "a charge lights the fighter")
	for tick: int in 60:
		actions.advance(1.0 / 60.0)
	t.equal(fighters[0].energy, 0.25, "and lets go when it ends")
	actions.run("aura")
	actions.run("ultimate")
	for tick: int in 120:
		actions.advance(1.0 / 60.0)
	t.equal(fighters[0].energy, 0.8, "an ending ultimate leaves the aura lit")
	actions.reset()
	actions.run("worst")
	actions.run("ultimate")
	for tick: int in 85:
		actions.advance(1.0 / 60.0)
	t.equal(fighters[0].energy, 1.0, "an ending aura leaves the ultimate lit")
	for fighter: LabFighter in fighters:
		fighter.free()
	effects.free()


# A ribbon is faint with reduced flash: at full one sweep counted as a flash more.
func _calm_ribbon(t: RefCounted) -> void:
	for calm: bool in [true, false]:
		var effects := Effects.new()
		effects.set_reduced_flash(calm)
		effects.play({"kind": "swing", "who": 0, "position": Vector3.UP, "duration": 0.2})
		effects.advance(1.0 / 60.0)
		effects.advance(1.0 / 60.0)
		var trail: Object = (effects.get("_trails") as Array)[0]
		var material: ShaderMaterial = (trail.get("node") as MeshInstance3D).material_override
		var solid: float = material.get_shader_parameter("solid")
		t.ok(solid < 0.31 if calm else solid > 0.99, "the ribbon's solidness, calm %s: %.2f" % [calm, solid])
		var fade: float = material.get_shader_parameter("fade")
		t.ok(fade > 0.99, "and its shape whole while the swing is live, calm %s: %.2f" % [calm, fade])
		effects.free()
