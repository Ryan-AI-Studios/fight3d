# A strong blow is one opening, so that it counts as one flash: its bright
# shapes come with the contact, a hit does not darken the whole picture, and with
# reduced flash it is smaller with no ring or glint. A light hit is over before
# the next of a string. flash_blows.gd does the counting, which needs a window.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Effects := preload("res://view/effects/effects.gd")
const Hits := preload("res://view/effects/hits.gd")
const Look := preload("res://view/effects/look.gd")
const GuardPoint := preload("res://view/effects/guard_point.gd")
const Stage := preload("res://view/stage/blow_stage.gd")
const StageParts := preload("res://view/stage/parts.gd")

const KINDS: Array[String] = ["hit", "counter", "launch", "knockdown"]


func run(t: Check) -> void:
	for kind: String in KINDS:
		for style: String in ["anime", "donghua", "manhwa"]:
			_one_opening(t, kind, style)
	_guard_and_deflect(t)
	_low(t)
	_light_is_gone(t)
	_launch_kick(t)
	_guard_point(t)


func _event(kind: String, strength: float = 0.9, style: String = "anime") -> Dictionary:
	return {"kind": kind, "position": Vector3(0.0, 1.0, 0.0), "direction": Vector3.RIGHT,
			"strength": strength, "style": style, "color": Color(0.1, 0.4, 0.9),
			"target": Vector3(0.3, 0.0, 0.0)}


func _active(effects: Effects) -> Array:
	var found: Array = []
	var pools: Dictionary = effects.layers.get("_pools")
	for pool: String in pools:
		for layer: RefCounted in pools[pool]:
			if layer.get("active"):
				found.append([pool, layer])
	return found


func _one_opening(t: Check, kind: String, style: String) -> void:
	var full: Dictionary = _played(t, kind, style, false)
	var calm: Dictionary = _played(t, kind, style, true)
	var label: String = "%s %s" % [style, kind]
	t.equal(calm.rings + calm.glints, 0, label + ": no ring or glint with reduced flash")
	# A plain knockdown is dust alone, and reduced flash adds nothing to it.
	if kind == "knockdown":
		t.ok(full.burst == 0.0 and calm.burst == 0.0 and full.rings == 0 and full.layers > 0,
				label + ": dust alone, no burst and no ring")
		t.ok(calm.layers <= full.layers,
				label + ": never more layers, %d of %d" % [calm.layers, full.layers])
		# Under a slam the stage raises the dust, and a faint wave stays in full.
		var slam: Dictionary = _played(t, kind, style, false, false)
		var calm_slam: Dictionary = _played(t, kind, style, true, false)
		t.equal([slam.rings, calm_slam.rings], [1, 0],
				label + ": a slam's wave in full and none reduced")
	else:
		t.ok(full.glints == 1 and calm.burst > 0.0 and calm.burst <= full.burst * Hits.CALM + 0.001,
				label + ": the burst at two thirds, %.2f of %.2f" % [calm.burst, full.burst])
		t.ok(calm.layers < full.layers,
				label + ": fewer layers, %d of %d" % [calm.layers, full.layers])


# What playing one strong blow starts: how many layers, rings of light and
# glints among them, and the width of the largest burst.
func _played(t: Check, kind: String, style: String, reduced: bool,
		dusted: bool = true) -> Dictionary:
	var effects := Effects.new()
	effects.hits.floor_dust = dusted
	effects.set_reduced_flash(reduced)
	effects.play(_event(kind, 0.9, style))
	var found: Dictionary = {"layers": 0, "rings": 0, "glints": 0, "burst": 0.0}
	var late: Array[String] = []
	var late_rings: Array[float] = []
	for entry: Array in _active(effects):
		var pool: String = entry[0]
		var layer: RefCounted = entry[1]
		var values: Dictionary = layer.get("values")
		found.layers += 1
		var burst: int = int(values.kind) if pool.ends_with("rich") else -1
		# Styles 3 and 4 of a ring are dust, which gives no light.
		if burst == 3 or (pool == "ring" and int(values.style) < 3):
			found.rings += 1
			# A ring may follow its burst, but not so late as to be a second flash.
			if float(layer.get("delay")) > 2.0 / 60.0 + 0.001:
				late_rings.append(float(layer.get("delay")))
		found.glints += 1 if burst == 2 else 0
		if burst == 1:
			found.burst = maxf(found.burst, (values.size as Vector2).x)
		if burst in [0, 1, 2, 4] and float(layer.get("delay")) > 1.0 / 60.0 + 0.001:
			late.append(pool)
	t.equal(late, [] as Array[String], "%s %s: the bright shapes come with the contact" % [style, kind])
	t.equal(late_rings, [] as Array[float], "%s %s: no ring comes late" % [style, kind])
	t.equal(float(effects.screen.get("_flash_peak")), 0.0,
			"%s %s: the whole picture does not blink" % [style, kind])
	effects.free()
	return found


func _guard_and_deflect(t: Check) -> void:
	var guard := Effects.new()
	guard.play(_event("block", 0.4))
	var pools: Array = _active(guard).map(func(entry: Array) -> String: return entry[0])
	t.ok(pools.has("strands") and not pools.has("puff") and not pools.has("dust")
			and not pools.has("back_rich"), "a Guard has sparks and no puff: %s" % [pools])
	guard.free()
	var turned := Effects.new()
	turned.play(_event("deflect", 0.7))
	var colors: Array = _active(turned).map(func(entry: Array) -> Variant:
			return (entry[1].get("values") as Dictionary).get("color")).filter(
			func(color: Variant) -> bool: return color != null)
	t.ok(colors.size() >= 6 and colors.all(func(color: Color) -> bool: return color == Look.DEFLECT_GOLD),
			"all of a Deflect is gold: %d layers" % colors.size())
	turned.free()


# Low quality keeps the same burst with fewer embers.
func _low(t: Check) -> void:
	var shown: Array = []
	for quality: int in [0, 2]:
		var effects := Effects.new()
		effects.set_quality(quality)
		effects.play(_event("hit"))
		var sparks: float = 0.0
		var burst: Vector2 = Vector2.ZERO
		for entry: Array in _active(effects):
			var values: Dictionary = entry[1].get("values")
			if values.has("embers"):
				sparks = values.share
			if entry[0] == "back_rich" and int(values.kind) == 1:
				burst = values.size
		shown.append([sparks, burst])
		effects.free()
	t.ok(shown[0][0] > 0.0 and shown[0][1] != Vector2.ZERO, "Low still has embers and a burst")
	t.ok(shown[0][0] < shown[1][0] and shown[0][1] == shown[1][1],
			"fewer embers on Low, the same burst: %s" % [shown])


func _light_is_gone(t: Check) -> void:
	var effects := Effects.new()
	effects.play(_event("hit", 0.3))
	t.ok(effects.layers.active_count() > 0, "a light hit shows")
	for tick: int in 20:
		effects.advance(1.0 / 60.0)
	t.equal(effects.layers.active_count(), 0, "a light hit is gone within 20 ticks")
	effects.free()


# The stage gives a launch's kick its own, shorter fall. "last" jolts as hard as
# a launch and dies at the usual rate.
func _launch_kick(t: Check) -> void:
	var moved: Array[float] = []
	StageParts.step = false
	StageParts.turning = false
	for tier: String in ["launch", "last"]:
		var stage := Stage.new()
		stage.feel([{"id": 4, "tier": tier, "by": 0, "on": 1}], _state(100))
		var camera := Camera3D.new()
		stage.frame(camera, _state(106), Vector2.ZERO, Vector3.ZERO, false)
		moved.append(camera.position.length())
		camera.free()
		stage.free()
	StageParts.step = true
	StageParts.turning = true
	t.ok(moved[0] > 0.0 and moved[0] < moved[1] * 0.7, "a launch's kick has died sooner: %s" % [moved])


func _state(tick: int) -> Dictionary:
	return {"tick": tick, "freeze": 9, "scene_left": 0, "phase": "fight",
			"fighters": [{"x": -6000, "z": 0}, {"x": 6000, "z": 0}]}


# A guarded kick's flash sits on the guarding weapon at the foot's height; a
# weapon's stands off it toward the striker.
func _guard_point(t: Check) -> void:
	var blades: Array = []
	for ends: Array in [[Vector3(-1.0, 1.0, 0.0), Vector3(0.0, 1.0, 0.0)],
			[Vector3(0.2, 0.0, 0.0), Vector3(0.2, 2.0, 0.0)]]:
		var markers: Array = []
		for end: Vector3 in ends:
			var marker := Node3D.new()
			(Engine.get_main_loop() as SceneTree).root.add_child(marker)
			marker.global_position = end
			markers.append(marker)
		blades.append(markers)
	var feet: Array = [blades[0], blades[1]]
	for by: int in [1, 2]:
		var event: Dictionary = {"who": 0, "guarded": by, "position": Vector3(0.3, 1.0, 0.0),
				"direction": Vector3.RIGHT}
		var on: Vector3 = GuardPoint.place(event, blades, feet).position
		var from: float = 0.2 - (GuardPoint.OUT if by == 1 else 0.0)
		t.ok(on.is_equal_approx(Vector3(from, 1.0, 0.0)), "guarded %d is placed at %s" % [by, on])
	for marker: Node in blades[0] + blades[1]:
		marker.free()
