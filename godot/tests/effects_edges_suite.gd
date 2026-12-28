# Edges the real match will meet: a weapon that goes away, a slow frame, a
# second calming, an effects node outside the scene.
extends RefCounted

const Effects := preload("res://view/effects/effects.gd")
const Layers := preload("res://view/effects/layers.gd")
const Trail := preload("res://view/effects/trail.gd")
const ScreenPass := preload("res://view/effects/screen.gd")


func run(t: RefCounted) -> void:
	_blade_gone(t)
	_slow_frame(t)
	_layers(t)
	_no_scene(t)
	_behind(t)


func _swing(effects: Effects, live: float) -> RefCounted:
	effects.play({"kind": "swing", "position": Vector3.UP, "duration": live})
	return (effects.get("_trails") as Array)[0]


func _blade_gone(t: RefCounted) -> void:
	for free_it: bool in [true, false]:
		var effects := Effects.new()
		var inner := Node3D.new()
		var outer := Node3D.new()
		effects.attach_blade(0, inner, outer)
		if free_it:
			inner.free()
		var trail: RefCounted = _swing(effects, 0.2)
		effects.advance(0.02)
		t.ok(not trail.get("active"), "a %s blade ends the trail" % ("freed" if free_it else "removed"))
		if not free_it:
			inner.free()
		outer.free()
		effects.free()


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
	t.equal(given["power"], 1.0, "and leaves the caller's values alone")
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


func _behind(t: RefCounted) -> void:
	var view := Transform3D(Basis(), Vector3(0.0, 0.0, 5.0))
	t.ok(not ScreenPass.behind(view, Vector3.ZERO), "a point ahead of the camera")
	t.ok(ScreenPass.behind(view, Vector3(0.0, 0.0, 9.0)), "a point behind it")
