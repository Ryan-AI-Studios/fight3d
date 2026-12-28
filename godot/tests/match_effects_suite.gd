# The effects in a match: each event plays once, strength follows damage, a
# pause stops their time, a restart clears them and the fight is unchanged.
extends RefCounted

const Versus := preload("res://modes/versus.gd")
const Contacts := preload("res://view/match_contacts.gd")
const Session := preload("res://session/session.gd")
const StateHash := preload("res://session/state_hash.gd")
const Spec := preload("res://view/effects/spec.gd")
const InputWord := preload("res://sim/input_word.gd")
const Strike := preload("res://tests/strike_kit.gd")
const Effects := preload("res://view/effects/effects.gd")
const Textures := preload("res://view/effects/textures.gd")

const H: int = InputWord.HORIZONTAL


func run(t: RefCounted) -> void:
	_strength(t)
	_one_contact(t)
	_as_frozen(t)
	_numbers(t)
	_noise(t)
	_first_frame(t)
	await _in_a_match(t)
	_dash(t)
	_floor_dust(t)
	_one_seed(t)


func _strength(t: RefCounted) -> void:
	var rules: Dictionary = Strike.new().k.rules
	var heavy: int = rules.combat.heavy_damage
	t.ok(Contacts.strength(30, rules) <= 0.1, "a tap is small")
	t.ok(Contacts.strength(heavy - 1, rules) < 0.6, "just under heavy keeps the light look")
	t.ok(Contacts.strength(heavy, rules) >= 0.6, "what the rules call heavy looks heavy")
	t.equal(Contacts.strength(100, rules), 1.0, "the heaviest is full")
	var last: float = 0.0
	for damage: int in range(1, 130):
		var now: float = Contacts.strength(damage, rules)
		t.ok(now >= last and now <= 1.0, "strength never falls as damage rises: %d" % damage)
		last = now


# The freeze is chosen by the move, so the look is too, whatever a combo or a
# counter does to the damage.
func _as_frozen(t: RefCounted) -> void:
	var s := Strike.new()
	var look: Callable = func(move: String, dealt: int) -> float:
		return Contacts.read([{"id": 1, "tick": 1, "kind": "hit", "who": 0, "x": 0, "y": 8000, "z": 0,
				"strength": dealt, "move": move}], s.k.state, s.k.rules)[0].strength
	t.ok(look.call("Falling Leaf", 42) >= 0.6, "a heavy move scaled down still looks heavy")
	t.ok(look.call("Straight Cut", 90) < 0.6, "a light freeze never comes with a heavy look")


func _kinds(events: Array, state: Dictionary, rules: Dictionary) -> Array:
	return Contacts.read(events, state, rules).map(func(e: Dictionary) -> String: return e.kind)


func _one_contact(t: RefCounted) -> void:
	var s := Strike.new()
	var make: Callable = func(kind: String, id: int) -> Dictionary:
		return {"id": id, "tick": 1, "kind": kind, "who": 0, "x": 0, "y": 8000, "z": 0, "strength": 90,
				"move": "Straight Cut"}
	var events: Array = [make.call("counter", 1), make.call("hit", 2), make.call("launch", 3)]
	var before: Array = events.duplicate(true)
	var read: Array = Contacts.read(events, s.k.state, s.k.rules)
	t.equal(read.map(func(e: Dictionary) -> String: return e.kind), ["counter", "launch"],
			"a countered launcher plays the counter and the lift, not the plain hit")
	t.equal(read[1].flash, false, "and only the counter flashes")
	t.equal(events, before, "the events are only read")
	t.equal(_kinds([make.call("hit", 1), make.call("launch", 2)], s.k.state, s.k.rules), ["launch"],
			"a launch stands for its hit")
	t.equal(_kinds([make.call("hit", 1), make.call("knockdown", 2)], s.k.state, s.k.rules),
			["hit", "knockdown"], "a knockdown is only dust, so the hit keeps its flash")
	var other: Dictionary = make.call("hit", 4)
	other.who = 1
	t.equal(_kinds([make.call("counter", 1), make.call("hit", 2), other], s.k.state, s.k.rules),
			["counter", "hit"], "two blows on one tick each keep theirs")
	t.equal(_kinds([{"id": 9, "kind": "step", "who": 0, "x": 0, "y": 0, "z": 0}], s.k.state, s.k.rules),
			[], "walking shows nothing")


func _numbers(t: RefCounted) -> void:
	var spec: Spec = Spec.read({"strength": NAN, "width": INF, "who": NAN, "length": INF,
			"direction": Vector3.INF, "position": Vector3(NAN, 0.0, 0.0), "duration": -INF})
	t.equal([spec.strength, spec.width, spec.who, spec.length, spec.duration],
			[0.5, 0.3, 0, 8.0, -1.0], "numbers that are not finite take their defaults")
	t.equal([spec.direction, spec.at, spec.target], [Vector3.RIGHT, Vector3.ZERO, Vector3.INF],
			"and so do places")


# The streaks must join up where the picture repeats, or trails show a line.
func _noise(t: RefCounted) -> void:
	var image: Image = Textures.noise().get_image()
	var side: int = Textures.SIZE
	var inside: float = 0.0
	var across: float = 0.0
	for y: int in side:
		across += absf(image.get_pixel(side - 1, y).g - image.get_pixel(0, y).g)
		for x: int in side - 1:
			inside += absf(image.get_pixel(x, y).g - image.get_pixel(x + 1, y).g) / (side - 1)
	t.ok(across < inside * 2.0, "streak noise repeats without a seam: %.2f against %.2f" % [across, inside])


func _scene() -> Versus:
	var scene: Versus = (load("res://modes/versus.tscn") as PackedScene).instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(scene)
	scene.set_physics_process(false)
	scene.set_process(false)
	# Past the opening, so that presses count.
	scene.session.state.phase = "fight"
	scene.session.state.fighters[0].x = -8500
	scene.session.state.fighters[1].x = 8500
	return scene


func _draw(scene: Versus, waiting: bool = false) -> void:
	scene.view.draw_between(scene._older, scene.session.state, 1.0)
	scene.effects.frame(1.0 / 60.0, waiting, scene.session.state, scene.session.rules)


func _ages(scene: Versus) -> Array:
	var ages: Array = []
	for pool: Array in (scene.effects.effects.layers.get("_pools") as Dictionary).values():
		for layer: RefCounted in pool:
			if layer.get("active"):
				ages.append(layer.get("age"))
	return ages


func _in_a_match(t: RefCounted) -> void:
	var scene: Versus = _scene()
	await (Engine.get_main_loop() as SceneTree).process_frame
	var plain := Session.new(scene.session.rules, scene.session.state)
	var effects: Node3D = scene.effects.effects
	t.ok(not scene.effects.warming, "without a screen there is nothing to warm up")
	var contact: Array = []
	var ticks: int = 0
	while ticks < 60 and not scene.effects.last_kinds.has("hit"):
		var words: Array = [H if ticks == 0 else 0, 0]
		scene.step(words)
		plain.advance(words)
		_draw(scene)
		ticks += 1
	contact = scene.effects.last_kinds.duplicate()
	t.ok(contact.has("hit"), "the scripted cut lands")
	# The same tick's events once more, as a replay would send them.
	var repeat: Array = [{"id": 77, "tick": 1, "kind": "hit", "who": 0, "x": 0, "y": 8000, "z": 0,
			"strength": 50, "move": "First Wind"}]
	var before: int = effects.layers.active_count()
	scene.effects.observe(repeat, scene.session.state, scene.session.rules)
	_draw(scene)
	var first: int = effects.layers.active_count()
	scene.effects.observe(repeat, scene.session.state, scene.session.rules)
	# Lands what the tick queued without moving the effects on.
	scene.effects.frame(0.0, false, scene.session.state, scene.session.rules)
	t.ok(first > before, "a tick's events play")
	t.equal(effects.layers.active_count(), first, "and seen twice play once")
	var playing: int = effects.layers.active_count()
	t.ok(playing > 0, "and shows")
	var trail: RefCounted = (effects.get("_trails") as Array)[0]
	var shown: MeshInstance3D = trail.get("node")
	t.ok(trail.get("active") and shown.visible, "the sword's trail shows on the tick of the hit")
	# The hit's event again, as a replayed tick would send it.
	var again: Dictionary = {"id": 900001, "kind": "hit", "who": 0, "position": Vector3.UP}
	var unplayed: int = effects.layers.active_count()
	t.ok(effects.play(again) and effects.layers.active_count() > unplayed, "a new id plays")
	var once: int = effects.layers.active_count()
	t.ok(not effects.play(again) and effects.layers.active_count() == once, "a repeated id plays nothing")
	# Frozen: the flash goes on and the trail holds.
	scene.step([0, 0])
	plain.advance([0, 0])
	t.ok(int(scene.session.state.freeze) > 0, "the hit freezes the fight")
	var held: float = trail.get("_age")
	var ages: Array = _ages(scene)
	_draw(scene)
	t.equal(trail.get("_age"), held, "the trail holds still in the freeze")
	t.ok(_ages(scene) != ages, "while the flash goes on")
	# Waiting: everything holds.
	ages = _ages(scene)
	for i: int in 10:
		_draw(scene, true)
	t.equal(_ages(scene), ages, "a pause stops the effects")
	effects.screen.flash(Color.BLACK, 0.5)
	effects.screen.advance(0.001, null)
	_draw(scene, false)
	_draw(scene, true)
	t.ok(effects.screen.get("_flash_age") >= effects.screen.FLASH_LIFE
			and not (effects.screen.get("_node") as Node3D).visible, "and takes a flash off the screen")
	for i: int in 40:
		scene.step([0, 0])
		plain.advance([0, 0])
		_draw(scene)
	t.equal(StateHash.of(scene.session.state), StateHash.of(plain.state),
			"the fight with effects is the fight without them")
	_settings(t, scene)
	scene.step([H, 0])
	for i: int in 30:
		scene.step([0, 0])
		_draw(scene)
		if effects.layers.active_count() > 0:
			break
	t.ok(effects.layers.active_count() > 0, "something is playing again")
	# A new match counts its ticks from the start.
	var fresh := Session.new(scene.session.rules)
	fresh.advance([0, 0])
	scene.effects.observe([], fresh.state, scene.session.rules)
	t.equal(effects.layers.active_count(), 0, "a restart clears everything")
	scene.free()


# A tap up, let go at once, is a dash.
func _dash(t: RefCounted) -> void:
	var scene: Versus = _scene()
	scene.step([InputWord.UP, 0])
	for i: int in 20:
		if scene.effects.last_kinds.has("dash"):
			break
		scene.step([0, 0])
	t.ok(scene.effects.last_kinds.has("dash"), "a tap up is a dash")
	t.ok(scene.effects.effects.layers.active_count() > 0, "and it raises a puff")
	scene.free()


# A body knocked down raises its dust where it lands, not where it was struck.
func _floor_dust(t: RefCounted) -> void:
	var scene: Versus = _scene()
	var fighter: Dictionary = scene.session.state.fighters[1]
	fighter.x = 20000
	fighter.z = -5000
	var dust: Dictionary = {"id": 5, "kind": "knockdown", "who": 0, "position": Vector3(0.0, 1.4, 0.0),
			"target": Vector3.ZERO}
	scene.effects._falling[1] = dust
	scene.effects._land_dust(1, fighter, scene.session.rules)
	t.equal([dust.position, dust.target], [Vector3(2.0, 0.0, -0.5), Vector3(2.0, 0.0, -0.5)],
			"knockdown dust is on the floor under the body")
	scene.free()


# Two swings of one fighter before a frame: the older trail keeps its own past.
func _one_seed(t: RefCounted) -> void:
	var scene: Versus = _scene()
	var effects: Node3D = scene.effects.effects
	var past: Array = [[0.02, Vector3.ZERO, Vector3.UP], [0.04, Vector3.RIGHT, Vector3.ONE]]
	for i: int in 2:
		effects.play({"kind": "swing", "who": 0, "position": Vector3.UP})
		effects.seed_swing(0, past)
		effects.seed_swing(0, past)
	var trails: Array = effects.get("_trails")
	t.equal([trails[0].get("_count"), trails[1].get("_count")], [3, 3],
			"each trail is given its past once")
	scene.free()


func _settings(t: RefCounted, scene: Versus) -> void:
	var key := InputEventKey.new()
	key.pressed = true
	var names: Array = []
	for i: int in 3:
		key.physical_keycode = KEY_F3
		scene.effects._unhandled_input(key)
		names.append(scene.effects.message())
	t.equal(names, ["Effect quality: medium", "Effect quality: low", "Effect quality: high"],
			"F3 goes round the three qualities")
	key.physical_keycode = KEY_F4
	scene.effects._unhandled_input(key)
	t.ok(scene.effects.effects.reduced_flash and scene.effects.message() == "Reduced flash: on",
			"F4 turns reduced flash on")
	scene.effects._unhandled_input(key)
	t.ok(not scene.effects.effects.reduced_flash, "and off")
	for i: int in 150:
		scene.effects.frame(1.0 / 60.0, true, scene.session.state, scene.session.rules)
	t.equal(scene.effects.message(), "", "and the line goes away")


# A long frame right after it was asked for cannot skip a flash.
func _first_frame(t: RefCounted) -> void:
	var effects := Effects.new()
	effects.screen.flash(Color.BLACK, 0.5)
	effects.screen.ripple(Vector3.ZERO, 1.0)
	effects.advance(0.4)
	t.equal([effects.screen.get("_flash_age"), effects.screen.get("_ripple_age")], [0.0, 0.0],
			"a flash and a ripple are drawn before they age")
	effects.advance(0.02)
	t.ok(effects.screen.get("_flash_age") > 0.0, "and age from then on")
	effects.screen.calm()
	t.ok(not (effects.screen.get("_node") as Node3D).visible, "calm takes them off at once")
	effects.free()
