# The two throws from the open hand: the light starts at the drawn palm, the
# palm is where the rules start the shot, the blade stays out of it and nothing
# jumps from one tick to the next, also when a blow cuts the charge short.
# Stand-ins always, and the finished model where its art is there.
extends RefCounted

const Versus := preload("res://modes/versus.gd")
const MatchView := preload("res://view/match_view.gd")
const Art := preload("res://view/model/art.gd")
const Energy := preload("res://view/energy/energy_show.gd")
const Units := preload("res://view/units.gd")
const Kit := preload("res://tests/energy_kit.gd")
const Check := preload("res://tests/check.gd")

## The most each may travel in a tick: the free hand (flung, or taking the hilt
## again after a blow), the sword hand, the hips and the point.
const PALM: float = 0.3
const HAND: float = 0.12
const HIPS: float = 0.08
const POINT: float = 0.55
const NEAR: float = 0.05

var _scene: Versus
var _words := Kit.new()


func run(t: Check) -> void:
	var was: bool = MatchView.models
	for models: bool in [false, true]:
		if models and Art.manifest("itsuki").is_empty():
			print("energy_cast_suite: no art, stand-ins only")
			continue
		MatchView.models = models
		_scene = (load("res://modes/versus.tscn") as PackedScene).instantiate()
		var tree := Engine.get_main_loop() as SceneTree
		tree.root.add_child(_scene)
		_scene.set_physics_process(false)
		_scene.set_process(false)
		await tree.process_frame
		for name: String in ["Loose Wind", "Horizon"]:
			for who: int in 2:
				_throw(t, name, who, "%s by player %d, %s" % [name, who + 1,
						"model" if models else "stand-in"])
				_cut_short(t, name, who, "%s by player %d hit, %s" % [name, who + 1,
						"model" if models else "stand-in"])
		tree.root.remove_child(_scene)
		_scene.free()
	MatchView.models = was


func _start(apart: float) -> void:
	_scene.effects.clear()
	_scene.session.state = Kit.Kit.Match.new_state(_scene.session.rules)
	_scene.session.state.phase = "fight"
	for i: int in 2:
		var fighter: Dictionary = _scene.session.state.fighters[i]
		fighter.x = roundi(apart * 5000.0) * (-1 if i == 0 else 1)
		fighter.energy = 300
	for i: int in 3:
		_tick([0, 0])


func _tick(words: Array) -> void:
	_scene.step(words)
	_scene.view.draw_between(_scene._older, _scene.session.state, 1.0)
	_scene.effects.frame(1.0 / 60.0, false, _scene.session.state, _scene.session.rules)


# Where the palm, the sword hand, the hips and the blade's two ends are drawn.
func _drawn(who: int) -> Dictionary:
	var view: MatchView = _scene.view
	var model: Node3D = view.model(who)
	var found: Dictionary = {"palm": view.palm(who)}
	if model != null:
		var sword: Transform3D = model.weapon.global_transform
		found.merge({"hand": model.to_global(model.rig.at("WeaponR")),
				"hips": model.to_global(model.rig.at("Hips")),
				"root": sword * Vector3(0.0, 0.0, -0.1), "tip": sword * Vector3(0.0, 0.0, -1.1)})
	else:
		var blade: Transform3D = view.body(who).blade().global_transform
		found.merge({"hand": blade * Vector3(-0.5, 0.0, 0.0),
				"hips": view.body(who).to_global(view.body(who).joints().hips.origin),
				"root": blade * Vector3(-0.5, 0.0, 0.0), "tip": blade * Vector3(0.5, 0.0, 0.0)})
	return found


# The farthest each part travelled between two ticks, added to what was found.
func _moved(most: Dictionary, last: Dictionary, now: Dictionary) -> void:
	for key: String in ["palm", "hand", "hips", "tip"]:
		most[key] = maxf(most.get(key, 0.0), (now[key] as Vector3).distance_to(last[key]))


func _smooth(t: Check, most: Dictionary, what: String) -> void:
	t.ok(most.palm < PALM and most.hand < HAND and most.hips < HIPS and most.tip < POINT,
			"%s: nothing jumps (%s)" % [what, most])


func _throw(t: Check, name: String, who: int, what: String) -> void:
	_start(8.0)
	var rules: Dictionary = _scene.session.rules
	var move: Dictionary = rules.fighters[who].moves[name]
	var show: Energy = _scene.effects.energy_show
	var words: Array = [0, 0]
	words[who] = _words.word(name, who)
	var last: Dictionary = _drawn(who)
	var most: Dictionary = {}
	var light: float = 0.0
	var start: float = 0.0
	var blade: float = INF
	var low: float = INF
	var began: int = 0
	var strayed: float = 0.0
	var gathered: int = 0
	var let_go: int = 0
	_tick(words)
	for i: int in int(move.total) + 4:
		var fighter: Dictionary = _scene.session.state.fighters[who]
		var now: Dictionary = _drawn(who)
		_moved(most, last, now)
		last = now
		low = minf(low, (now.tip as Vector3).y)
		var at: int = fighter.attack_tick
		if fighter.attack == name:
			var facing: Vector3 = _scene.view.get("_camera").global_basis.z
			if at < int(move.start):
				gathered += 1
				var charge: Vector3 = show._glows[who].mesh.get_aabb().get_center() - facing * 0.05
				light = maxf(light, charge.distance_to(now.palm))
			var beam: bool = move.kind == "beam"
			var fired: bool = at == int(move.start)
			if beam and at >= int(move.start) and at < int(move.start) + int(move.live):
				let_go += 1
				light = maxf(light, (show._palms[who].position - facing * 0.06).distance_to(now.palm))
				var from: Array[Vector3] = Energy.muzzle(fighter, move, rules)
				start = maxf(start, (now.palm as Vector3).distance_to(from[0]))
				light = maxf(light, (show.beams._beams[who].spec.at as Vector3).distance_to(now.palm))
				blade = minf(blade, _off_line(now, from) - float(move.cover) / Units.METER)
				# The recoil moves the beam's root back, never its end.
				var spec: RefCounted = show.beams._beams[who].spec
				var end: Vector3 = (spec.at as Vector3) + (spec.direction as Vector3) * float(spec.length)
				var length: float = float(int(move.reach) - int(move.from)) / Units.METER
				strayed = maxf(strayed, end.distance_to(from[0] + from[1] * length))
			elif not beam and fired:
				let_go += 1
				began += _scene.session.state.projectiles.size()
				var shot: Dictionary = _scene.session.state.projectiles[0]
				var way := Vector3(shot.vx, 0.0, shot.vz).normalized()
				var spot: Vector3 = Units.point(shot.x, shot.y, shot.z)
				start = (now.palm as Vector3).distance_to(spot)
				# The crescent's back is drawn at the palm on this tick: its bow
				# reaches 0.34 m ahead of that.
				var back: Vector3 = show._slashes[who].mesh.get_aabb().get_center() - way * 0.17
				light = maxf(light, back.distance_to(now.palm))
				blade = _off_line(now, [spot, way]) - float(move.cover) / Units.METER
		_tick([0, 0])
	t.ok(gathered > 0 and let_go > 0, "%s: it is gathered and let go (%d, %d)" % [what, gathered,
			let_go])
	t.ok(light <= NEAR, "%s: the light starts at the palm (%.3f m)" % [what, light])
	# A shot has flown one tick when it is first seen.
	var allowed: float = NEAR if move.kind == "beam" else NEAR + float(move.speed) / Units.METER
	t.ok(start <= allowed, "%s: the palm is where the rules start it (%.3f m)" % [what, start])
	t.ok(blade > 0.0 and (move.kind == "beam" or began > 0),
			"%s: the blade is outside what hits (%.3f m clear)" % [what, blade])
	t.ok(strayed < 0.005, "%s: the beam ends where the rules have it (%.3f m off)" % [what, strayed])
	t.ok(low > 0.02, "%s: the point stays above the floor (%.3f)" % [what, low])
	_smooth(t, most, what)


# The nearest the blade comes to the line a shot runs along.
func _off_line(now: Dictionary, from: Array) -> float:
	var nearest: float = INF
	for k: int in 11:
		var rel: Vector3 = (now.root as Vector3).lerp(now.tip, k / 10.0) - (from[0] as Vector3)
		var way: Vector3 = from[1]
		nearest = minf(nearest, (rel - way * maxf(rel.dot(way), 0.0)).length())
	return nearest


# The other fighter cuts him while he gathers, and he is seen back to his guard.
func _cut_short(t: Check, name: String, who: int, what: String) -> void:
	_start(1.7)
	var words: Array = [0, 0]
	words[who] = _words.word(name, who)
	var cut: Array = [0, 0]
	cut[1 - who] = Kit.InputWord.HORIZONTAL
	var last: Dictionary = _drawn(who)
	var most: Dictionary = {}
	var hit: int = -1
	var charged: bool = false
	_tick(words)
	for i: int in 90:
		var staggered: bool = _scene.session.state.fighters[who].action == "stagger"
		var now: Dictionary = _drawn(who)
		_moved(most, last, now)
		last = now
		if hit < 0 and staggered:
			hit = i
		elif hit < 0:
			charged = charged or _scene.effects.energy_show._charges[who]
		_tick(cut if i == 1 else [0, 0])
	t.ok(hit > 0 and hit < 30, "%s: the blow lands during the charge (%d)" % [what, hit])
	t.ok(charged, "%s: he was gathering when it landed" % what)
	t.ok(not _scene.effects.energy_show._charges[who], "%s: the charge is gone" % what)
	_smooth(t, most, what)
