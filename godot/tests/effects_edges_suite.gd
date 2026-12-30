# Edges the real match will meet: a weapon that goes away, a slow frame, a
# second calming, an effects node outside the scene.
extends RefCounted

const Effects := preload("res://view/effects/effects.gd")
const Layers := preload("res://view/effects/layers.gd")
const Trail := preload("res://view/effects/trail.gd")
const ScreenPass := preload("res://view/effects/screen.gd")
const Energy := preload("res://view/effects/energy.gd")


## The suites have no scene, so this trail takes a marker's word for being in one.
class PlacedTrail extends Trail:
	func _placed(marker: Node3D) -> bool:
		return marker.get_meta("placed", true)

	func _place(marker: Node3D) -> Vector3:
		return marker.position


func run(t: RefCounted) -> void:
	_blade_gone(t)
	_cut_short(t)
	_slow_frame(t)
	_layers(t)
	_no_scene(t)
	await _warms_all(t)
	_behind(t)
	_fire_last(t)
	_projectile_turn(t)


func _swing(effects: Effects, live: float) -> RefCounted:
	effects.play({"kind": "swing", "position": Vector3.UP, "duration": live})
	return (effects.get("_trails") as Array)[0]


# A stopped swing's ribbon keeps no later place, however the blade moves then.
func _cut_short(t: RefCounted) -> void:
	for advanced: int in [0, 2]:
		var trail := PlacedTrail.new()
		var inner := Node3D.new()
		var outer := Node3D.new()
		trail.start(0, [inner, outer], Vector3.UP, Vector3.RIGHT, 0.5, 0, Color.BLUE, 1.0, 0.0)
		for i: int in advanced:
			trail.advance(0.02)
		trail.seed_past([[0.02, Vector3.ZERO, Vector3.RIGHT], [0.04, Vector3.BACK, Vector3.ONE]])
		trail.finish()
		var kept: int = trail._count
		outer.position = Vector3(0.0, 3.0, 0.0)
		trail.hold()
		t.ok(trail.node.visible, "its ribbon stands in the freeze, not only after it")
		trail.advance(0.02)
		t.equal(trail._count, kept, "cut short after %d frames, it takes no new place" % advanced)
		trail.node.free()
		inner.free()
		outer.free()


func _blade_gone(t: RefCounted) -> void:
	for free_it: bool in [true, false]:
		var trail := PlacedTrail.new()
		var inner := Node3D.new()
		var outer := Node3D.new()
		trail.start(0, [inner, outer], Vector3.UP, Vector3.RIGHT, 0.2, 0, Color.BLUE, 1.0, 0.0)
		trail.advance(0.02)
		t.ok(trail.active, "the trail is running on its blade")
		if free_it:
			inner.free()
		else:
			inner.set_meta("placed", false)
		trail.advance(0.02)
		t.ok(not trail.active, "a %s blade ends the trail" % ("freed" if free_it else "removed"))
		if not free_it:
			inner.free()
		outer.free()
		trail.node.free()
	# The real check, not the stand-in's answer: these markers are in no scene.
	var plain := Trail.new()
	var near := Node3D.new()
	var far := Node3D.new()
	plain.start(0, [near, far], Vector3.UP, Vector3.RIGHT, 0.2, 0, Color.BLUE, 1.0, 0.0)
	t.ok(not plain.active, "a blade outside the scene starts no trail")
	near.free()
	far.free()
	plain.node.free()


func _slow_frame(t: RefCounted) -> void:
	for frame: float in [0.1, 0.5]:
		var effects := Effects.new()
		var trail: RefCounted = _swing(effects, 0.05)
		effects.advance(frame)
		t.ok(trail.get("active") and (trail.get("node") as Node3D).visible,
				"a short swing still draws in a frame of %.1f s" % frame)
		var times: PackedFloat32Array = trail.get("_times")
		t.ok(absf(times[0] - 0.05) < 0.0001, "with its last sample at the end")
		effects.advance(0.2)
		t.ok(not trail.get("active"), "and then ends")
		effects.free()


func _layers(t: RefCounted) -> void:
	var layers := Layers.new()
	var given: Dictionary = {"power": 1.0, "white": 1.0}
	layers.spawn("flash", Vector3.ZERO, 1.0, 0.0, given)
	layers.calm(0.2)
	layers.calm(0.35)
	var layer: RefCounted = (layers.get("_pools") as Dictionary)["flash"][0]
	var material := layer.get("material") as ShaderMaterial
	t.equal(material.get_shader_parameter("power"), 0.2, "calming never turns a layer up")
	t.equal(given, {"power": 1.0, "white": 1.0}, "and leaves the caller's values alone")
	layers.spawn("sparks", Vector3.ZERO, 0.0, 0.0, {})
	var sparks: RefCounted = (layers.get("_pools") as Dictionary)["sparks"][0]
	t.ok(float((sparks.get("material") as ShaderMaterial).get_shader_parameter("life")) > 0.0,
			"sparks never get a life of zero")
	layers.free()


func _no_scene(t: RefCounted) -> void:
	var effects := Effects.new()
	effects.warm_up(Vector3.ZERO)
	t.ok(effects.automatic, "warming up outside the scene stops and gives control back")
	t.equal(effects.layers.active_count(), 0, "and leaves nothing playing")
	effects.free()


# Whatever is not drawn while loading is compiled at its first use, mid-fight.
func _warms_all(t: RefCounted) -> void:
	var effects := Effects.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(effects)
	effects.set_quality(0)
	await effects.warm_up(Vector3.ZERO)
	var pools: Dictionary = effects.layers.get("_pools")
	for kind: String in Layers.SHADERS:
		t.ok((pools[kind] as Array).any(func(layer: RefCounted) -> bool:
				return not (layer.get("values") as Dictionary).is_empty()), "warm-up draws %s" % kind)
	effects.free()


func _behind(t: RefCounted) -> void:
	var view := Transform3D(Basis(), Vector3(0.0, 0.0, 5.0))
	t.ok(not ScreenPass.behind(view, Vector3.ZERO), "a point ahead of the camera")
	t.ok(ScreenPass.behind(view, Vector3(0.0, 0.0, 9.0)), "a point behind it")


## A listener told of the shot may clear or restart that beam.
func _fire_last(t: RefCounted) -> void:
	var effects := Effects.new()
	effects.play({"kind": "beam", "position": Vector3.UP})
	var fired: Array[bool] = [false]
	effects.beams.on_fire = func(_spec: RefCounted) -> void:
		fired[0] = true
		effects.beams.clear()
	effects.advance(0.56)
	t.ok(fired[0], "the beam fired, so there was something to clear")
	var beam: RefCounted = (effects.beams.get("_beams") as Array)[0]
	for part: String in ["body", "ground", "muzzle", "head"]:
		t.ok(not (beam.get(part) as Node3D).visible, "a beam cleared as it fires stays cleared: " + part)
	effects.free()


func _projectile_turn(t: RefCounted) -> void:
	var effects := Effects.new()
	effects.play({"kind": "projectile", "position": Vector3.UP, "direction": Vector3.LEFT})
	var orb := (effects.energy.get("_orbs") as Array)[0].get("material") as ShaderMaterial
	t.ok(absf(absf(orb.get_shader_parameter("turn")) - PI) < 0.001, "a projectile leaves pointing its way")
	t.ok(is_nan(Energy.screen_turn(Basis(), Vector3(0.0, 0.0, 9.0))), "no angle along the camera's line")
	t.ok(is_nan(Energy.screen_turn(Basis(), Vector3.ZERO)), "nor standing still")
	t.ok(absf(Energy.screen_turn(Basis(), Vector3.UP) - PI * 0.5) < 0.001, "up is a quarter turn")
	effects.free()
