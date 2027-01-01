# The rules effects must keep, checked without drawing anything: events are only
# read, replayed ticks stay quiet, flashes are rationed and nothing is created
# after loading.
extends RefCounted

const Effects := preload("res://view/effects/effects.gd")
const Look := preload("res://view/effects/look.gd")
const FlashBudget := preload("res://view/effects/flash_budget.gd")
const LabFighter := preload("res://view/effects/lab_fighter.gd")
const Arena := preload("res://view/effects/arena_mood.gd")

const FOLDER: String = "res://view/effects/"


func run(t: RefCounted) -> void:
	_files_load(t)
	_events(t)
	_replays(t)
	_flashes(t)
	_reduced(t)
	_calm_picture(t)
	_trails(t)
	_pools(t)
	_ripples(t)
	_fighters(t)


func _files_load(t: RefCounted) -> void:
	var count: int = 0
	for folder: String in [FOLDER, FOLDER + "shaders/"]:
		for file_name: String in DirAccess.get_files_at(folder):
			if file_name.get_extension() in ["gd", "gdshader", "tscn"]:
				count += 1
				t.ok(load(folder + file_name) != null, file_name + " loads")
	t.ok(count >= 25, "effect files found")


func _event(kind: String, extra: Dictionary = {}) -> Dictionary:
	var result: Dictionary = {"kind": kind, "position": Vector3(0.0, 1.0, 0.0),
			"direction": Vector3.RIGHT, "strength": 0.9, "style": "donghua", "color": Color(0.1, 0.8, 0.5)}
	result.merge(extra, true)
	return result


func _events(t: RefCounted) -> void:
	var effects := Effects.new()
	for kind: String in Effects.KINDS:
		var event: Dictionary = _event(kind)
		var before: Dictionary = event.duplicate(true)
		t.ok(effects.play(event), kind + " is played")
		t.ok(event == before, kind + " leaves the event as it was")
		t.ok(effects.play({"kind": kind}), kind + " plays with nothing but its kind")
		t.ok(effects.play({"kind": kind, "position": 4, "direction": "up", "strength": [], "style": 99,
				"color": null, "who": -3}), kind + " plays with wrong types")
		effects.advance(0.05)
	effects.clear()
	for event: Dictionary in [{}, {"kind": "explode"}, {"kind": 7}, {"position": Vector3.ONE}]:
		t.ok(not effects.play(event), "unknown event is ignored: %s" % event)
	t.equal(effects.layers.active_count(), 0, "ignored events draw nothing")
	effects.free()


func _replays(t: RefCounted) -> void:
	var effects := Effects.new()
	t.ok(effects.play(_event("hit", {"id": 640})), "first time")
	var drawn: int = effects.layers.active_count()
	t.ok(drawn > 0, "a hit draws layers")
	t.ok(not effects.play(_event("hit", {"id": 640})), "a replayed tick stays quiet")
	t.equal(effects.layers.active_count(), drawn, "and adds nothing")
	t.ok(effects.play(_event("block", {"id": 640})), "a corrected kind on the same id plays")
	t.ok(effects.play(_event("hit", {"id": 641})), "the next id plays")
	for i: int in Effects.REMEMBERED + 5:
		effects.play(_event("land", {"id": 1000 + i}))
	t.ok((effects.get("_seen") as Dictionary).size() <= Effects.REMEMBERED, "memory of ids is bounded")
	effects.free()


func _flashes(t: RefCounted) -> void:
	var budget := FlashBudget.new()
	# Kept as ticks: a second added to a time in seconds can round past it.
	var granted: PackedInt32Array = []
	for tick: int in 600:
		if budget.take(tick / 60.0):
			granted.append(tick)
	t.ok(granted.size() >= 10, "flashes are still allowed")
	for start: int in granted:
		var within: int = 0
		for tick: int in granted:
			within += 1 if tick >= start and tick <= start + 60 else 0
		t.ok(within < 3, "under three full flashes in any second")
	var effects := Effects.new()
	var flashed: PackedInt32Array = []
	for tick: int in 300:
		effects.screen.flash(Color.BLACK, 0.8)
		var fresh: bool = effects.screen.get("_new_flash")
		effects.advance(1.0 / 60.0)
		if fresh:
			flashed.append(tick)
	t.ok(flashed.size() >= 8, "a burst of events still flashes, got %d" % flashed.size())
	for start: int in flashed:
		var within: int = 0
		for tick: int in flashed:
			within += 1 if tick >= start and tick <= start + 60 else 0
		t.ok(within < 3, "no second of a burst holds three flashes, from tick %d" % start)
	effects.free()


func _reduced(t: RefCounted) -> void:
	for reduced: bool in [false, true]:
		var effects := Effects.new()
		effects.set_reduced_flash(reduced)
		effects.play(_event("clash"))
		effects.screen.flash(Color.BLACK, 0.8)
		# The Ultimate still darkens the whole picture for a frame.
		effects.play(_event("ultimate_start"))
		effects.advance(0.01)
		var screen: Node = effects.screen
		var moves: bool = effects.shake_offset() != Vector2.ZERO
		var ripples: bool = screen.get("_ripple_power") > 0.0
		var flashes: bool = screen.get("_flash_peak") > 0.0
		if reduced:
			t.ok(not moves and not ripples and not flashes, "reduced flash: no shake, ripple or flash")
			t.ok(effects.layers.active_count() > 0, "reduced flash still shows the hit")
		else:
			t.ok(moves and ripples and flashes, "full setting shakes, ripples and flashes")
		effects.free()
	var low := Effects.new()
	low.set_quality(Look.Quality.LOW)
	low.play(_event("clash"))
	t.ok(low.screen.get("_ripple_power") == 0.0 and not low.layers.lights_allowed, "low drops ripple and lights")
	low.set_quality(50)
	t.equal(low.quality, Look.Quality.HIGH, "quality is kept in range")
	low.free()


# The 3D picture as a whole is calmer with the setting on, and only then.
func _calm_picture(t: RefCounted) -> void:
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	var arena := Arena.new()
	root.add_child(arena)
	arena.build()
	var effects := Effects.new()
	root.add_child(effects)
	var world: Environment = effects.get_world_3d().environment
	t.ok(world == arena.environment, "the effects see the arena's environment")
	var before: Dictionary = _stored(world)
	effects.set_reduced_flash(true)
	t.ok(world.adjustment_enabled and is_equal_approx(world.adjustment_brightness, Arena.CALM_PICTURE),
			"reduced flash dims the picture")
	effects.set_reduced_flash(false)
	t.ok(not world.adjustment_enabled, "and off clears it")
	t.equal(_stored(world), before, "leaving the arena's environment as it was")
	effects.free()
	arena.free()


static func _stored(resource: Resource) -> Dictionary:
	var kept: Dictionary = {}
	for one: Dictionary in resource.get_property_list():
		if int(one.usage) & PROPERTY_USAGE_STORAGE != 0:
			kept[one.name] = resource.get(one.name)
	return kept


func _trails(t: RefCounted) -> void:
	var effects := Effects.new()
	effects.play(_event("swing", {"duration": 0.1}))
	var trail: RefCounted = (effects.get("_trails") as Array)[0]
	effects.advance(0.05)
	effects.advance(0.05)
	t.ok(trail.get("active") and (trail.get("node") as Node3D).visible, "trail shows while the swing is live")
	t.equal(_busy(effects), 1, "one swing makes exactly one trail")
	effects.advance(0.2)
	t.ok(not trail.get("active"), "trail ends soon after the live ticks")
	t.equal(_busy(effects), 0, "no trail is left")
	effects.free()


func _busy(effects: Effects) -> int:
	var busy: int = 0
	for trail: RefCounted in effects.get("_trails") as Array:
		busy += 1 if trail.get("active") else 0
	return busy


func _count(node: Node) -> int:
	var total: int = 1
	for child: Node in node.get_children():
		total += _count(child)
	return total


func _pools(t: RefCounted) -> void:
	var effects := Effects.new()
	var nodes: int = _count(effects)
	for i: int in 1000:
		effects.play(_event(Effects.KINDS[i % Effects.KINDS.size()], {"who": i % 2, "id": i}))
		if i % 10 == 0:
			effects.advance(0.03)
			effects.set_quality(i % 3)
	t.equal(_count(effects), nodes, "no nodes are made after loading")
	for i: int in 200:
		effects.advance(0.05)
	for i: int in 20:
		effects.advance(0.05)
	t.equal(effects.layers.active_count(), 0, "every one-shot layer finishes")
	effects.free()


func _ripples(t: RefCounted) -> void:
	for kind: String in ["hit", "block", "deflect", "knockdown", "land", "counter", "beam"]:
		var effects := Effects.new()
		effects.play(_event(kind, {"strength": 0.3, "duration": 0.1}))
		t.equal(effects.screen.get("_ripple_power"), 0.0, "no ripple from a light " + kind)
		# A beam fires after its charge, which is when its ripple would come.
		var most: float = 0.0
		for i: int in 42:
			effects.advance(1.0 / 60.0)
			most = maxf(most, effects.screen.get("_ripple_power"))
		t.equal(most, 0.0, "no ripple at any step after a light " + kind)
		effects.free()
	for kind: String in ["hit", "counter", "launch"]:
		var effects := Effects.new()
		effects.play(_event(kind))
		t.equal(effects.screen.get("_ripple_power"), 0.0, "a heavy %s does not bend the picture" % kind)
		effects.free()


## The lab leans on the stand-in body, so this fails if that body changes shape.
func _fighters(t: RefCounted) -> void:
	for staff: bool in [false, true]:
		var fighter := LabFighter.new()
		fighter.build(1.75, staff)
		for style: int in 3:
			fighter.dress(style, Look.SIGNATURES[style])
		var body: Object = fighter.get("_body")
		t.ok(body.get("_sword") is Node3D and body.has_method("_apply"),
				"the stand-in still has what the lab moves")
		var held := body.get("_sword") as Node3D
		fighter.pose(-1.0)
		var guard: Transform3D = held.transform
		fighter.pose(LabFighter.WINDUP + LabFighter.LIVE * 0.5)
		t.ok(not held.transform.is_equal_approx(guard), "a swing moves the weapon")
		fighter.free()
