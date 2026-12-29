# A strong blow is one opening, so that it counts as one flash: nothing of it
# starts late, a hit does not darken the whole picture, and with reduced flash
# it is two thirds of the size with no ring. flash_blows.gd does the counting,
# which needs a window.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Effects := preload("res://view/effects/effects.gd")
const Hits := preload("res://view/effects/hits.gd")

const KINDS: Array[String] = ["hit", "counter", "launch", "knockdown"]


func run(t: Check) -> void:
	for kind: String in KINDS:
		for style: String in ["anime", "donghua", "manhwa"]:
			_one_opening(t, kind, style)
	_others_as_before(t)


# The quick contacts keep their own movement: only a strong blow holds still.
func _others_as_before(t: Check) -> void:
	for kind: String in ["hit", "block", "deflect", "land", "clash", "muzzle", "pierced"]:
		# Played after a strong blow, so that its own choice not to hold is tried.
		var effects := Effects.new()
		effects.play({"kind": "launch", "position": Vector3(0.0, 1.0, 0.0), "strength": 0.8})
		var held: int = _once_layers(effects)
		effects.play({"kind": kind, "position": Vector3(0.0, 1.0, 0.0), "strength": 0.3})
		t.equal(_once_layers(effects), held, "light " + kind + ": moves as it did")
		effects.free()
	# The staff running out just after a strong blow takes nothing from it.
	var after := Effects.new()
	after.play({"kind": "launch", "position": Vector3(0.0, 1.0, 0.0), "strength": 0.8})
	var strong: int = _once_layers(after)
	after.play({"kind": "grow", "position": Vector3(0.0, 1.0, 0.0), "strength": 0.3})
	t.equal(_once_layers(after), strong, "grow after a launch: moves as it did")
	after.free()


func _once_layers(effects: Effects) -> int:
	var count: int = 0
	var pools: Dictionary = effects.layers.get("_pools")
	for pool: String in pools:
		for layer: RefCounted in pools[pool]:
			if layer.get("active") and (layer.get("values") as Dictionary).has("once"):
				count += 1
	return count


func _one_opening(t: Check, kind: String, style: String) -> void:
	var full: Dictionary = _played(t, kind, style, false)
	var calm: Dictionary = _played(t, kind, style, true)
	var label: String = "%s %s" % [style, kind]
	t.ok(full.rings > 0, label + ": a ring of light in full")
	t.equal(calm.rings, 0, label + ": none with reduced flash")
	# A knockdown is dust and sparks alone.
	var burst: bool = full.heart > 0.0 and calm.heart > 0.0 and calm.heart <= full.heart * Hits.CALM + 0.001
	t.ok(full.heart == 0.0 and calm.heart == 0.0 if kind == "knockdown" else burst,
			label + ": the burst at two thirds, %.2f of %.2f" % [calm.heart, full.heart])
	t.ok(calm.layers < full.layers, label + ": fewer layers, %d of %d" % [calm.layers, full.layers])


# What playing one strong blow starts: how many layers, how many of them rings of
# light, and the size of the largest burst.
func _played(t: Check, kind: String, style: String, reduced: bool) -> Dictionary:
	var effects := Effects.new()
	effects.set_reduced_flash(reduced)
	effects.play({"kind": kind, "position": Vector3(0.0, 1.0, 0.0), "direction": Vector3.RIGHT,
			"strength": 0.9, "style": style, "color": Color(0.1, 0.4, 0.9)})
	var found: Dictionary = {"layers": 0, "rings": 0, "heart": 0.0}
	var late: Array[String] = []
	var pools: Dictionary = effects.layers.get("_pools")
	for pool: String in pools:
		for layer: RefCounted in pools[pool]:
			if not layer.get("active"):
				continue
			var values: Dictionary = layer.get("values")
			if not values.get("once", false):
				late.append(pool + " moving")
			found.layers += 1
			if float(layer.get("delay")) > 0.0:
				late.append(pool)
			# Styles 3 and 4 are dust, which gives no light.
			if pool == "ring" and int(values.style) < 3:
				found.rings += 1
			if pool == "flash":
				found.heart = maxf(found.heart, (values.size as Vector2).x)
	t.equal(late, [] as Array[String], "%s %s: all of it starts at once" % [style, kind])
	t.equal(float(effects.screen.get("_flash_peak")), 0.0,
			"%s %s: the whole picture does not blink" % [style, kind])
	effects.free()
	return found
