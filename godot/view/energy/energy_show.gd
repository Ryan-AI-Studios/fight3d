# What flies and fires: the beam's charge along the blade, its lane and body, and
# the wind slash.
# All of it is read from the state each picture, so that an interrupted charge, a
# freeze or a clash needs nothing of its own.
extends Node3D

const Beams := preload("res://view/effects/beams.gd")
const Energy := preload("res://view/effects/energy.gd")
const Spec := preload("res://view/effects/spec.gd")
const Meshes := preload("res://view/effects/meshes.gd")
const Textures := preload("res://view/effects/textures.gd")
const Contacts := preload("res://view/match_contacts.gd")
const Flat := preload("res://view/energy/flat.gd")
const Units := preload("res://view/units.gd")

const ORB := preload("res://view/effects/shaders/orb.gdshader")
## Where the hands throw from, as a fraction of height.
const HANDS: float = 0.62
## Ticks the lane takes to run out from the fighter as the aim locks.
const IGNITE: float = 7.0

var beams := Beams.new()
var _lanes: Array[Flat] = []
var _glows: Array[Flat] = []
var _cores: Array[Flat] = []
var _winds: Array[Flat] = []
var _slashes: Array[Flat] = []
var _orbs: Array[MeshInstance3D] = []
## Per fighter: a charge is showing, for tests.
var _charges: Array[bool] = [false, false]
## The match tick each beam left on, or -1: the star's time runs on through a hold.
var _fired: Array[int] = [-1, -1]


func _init() -> void:
	beams.true_width = true
	add_child(beams)
	for i: int in 2:
		for list: Array[Flat] in [_lanes, _glows, _winds, _cores, _slashes]:
			var shape := Flat.new()
			list.append(shape)
			add_child(shape)
		var orb: MeshInstance3D = Meshes.node(Meshes.quad(), ORB, 3)
		(orb.material_override as ShaderMaterial).set_shader_parameter("noise", Textures.noise())
		_orbs.append(orb)
		add_child(orb)
		_slashes[i].color = Color(0.85, 0.95, 1.5, 0.95)
		(_slashes[i].material_override as StandardMaterial3D).render_priority = 6


## view is the match view, drawn just now; heat is below 1 with reduced flash.
func draw(state: Dictionary, rules: Dictionary, view: Node3D, heat: float) -> void:
	beams.calm = heat < 1.0
	for i: int in 2:
		_beam(i, state, rules, view, heat)
		_slash(i, state, rules, view.older_drawn, view.blend_drawn, heat)


## Where a fighter's beam begins and the level way it runs.
static func muzzle(fighter: Dictionary, move: Dictionary, rules: Dictionary) -> Array[Vector3]:
	var angle: float = Units.radians(fighter.facing)
	var way := Vector3(cos(angle), 0.0, sin(angle))
	var height: float = float(rules.fighters[fighter.who].height) / Units.METER
	return [Units.point(fighter.x, fighter.y, fighter.z) + way * float(move.from) / Units.METER
			+ Vector3.UP * height * HANDS, way]


func _beam(i: int, state: Dictionary, rules: Dictionary, view: Node3D, heat: float) -> void:
	var fighter: Dictionary = state.fighters[i]
	var move: Dictionary = {} if fighter.attack == "" \
			else rules.fighters[fighter.who].moves[fighter.attack]
	var charging: bool = false
	var tick: float = 0.0
	var start: float = 0.0
	if not move.is_empty() and move.kind == "beam":
		start = move.start
		# The rules' own tick, so that the beam shows on the tick it hits, held or
		# not, and once live is never drawn as charging again.
		tick = maxf(float(fighter.attack_tick)
				+ (0.0 if int(state.freeze) > 0 else view.blend_drawn - 1.0), 0.0)
		if int(fighter.attack_tick) >= int(move.start):
			tick = maxf(tick, start)
		charging = tick < start
	var color: Color = Contacts.color(i, state, rules)
	var camera: Camera3D = get_viewport().get_camera_3d()
	var facing: Vector3 = camera.global_basis.z if camera != null else Vector3.BACK
	var locked: float = start - float(rules.combat.beam_lock_ticks)
	_charges[i] = false
	if charging:
		_charge(i, _blade(view, i), color, tick, start, locked, facing, heat)
	_glows[i].flush()
	_winds[i].flush()
	if move.is_empty() or move.kind != "beam":
		_fired[i] = -1
		beams.stop(i)
		_lanes[i].flush()
		_cores[i].flush()
		return
	var from: Array[Vector3] = muzzle(fighter, move, rules)
	var length: float = float(int(move.reach) - int(move.from)) / Units.METER
	var width: float = float(int(move.cover) * 2) / Units.METER
	_lane(i, from, length, width, color, tick, locked, start)
	if charging:
		_fired[i] = -1
		beams.stop(i)
	else:
		beams.start(Spec.read({"position": from[0], "direction": from[1], "who": i, "color": color,
				"style": Contacts.style(i, state, rules), "length": length, "width": width,
				"duration": float(move.live) / 60.0}), heat * 0.4, true, start / 60.0)
		beams.pose(i, tick / 60.0, _clashed(state, rules, length))
		if _fired[i] < 0 or _fired[i] > int(state.tick):
			_fired[i] = state.tick
		# A little up the blade, so that his face and arms stay clear of it.
		_star(_cores[i], from[0] + from[1] * 0.2,
				float(int(state.tick) - _fired[i]) + view.blend_drawn, facing, heat)
	_cores[i].flush()


# The sword's edge as it is drawn now, from the guard to the point.
static func _blade(view: Node3D, i: int) -> Array[Vector3]:
	var model: Node3D = view.model(i)
	if model != null:
		var sword: Transform3D = model.weapon.global_transform
		return [sword * Vector3(0.0, 0.0, -0.1), sword * Vector3(0.0, 0.0, -1.1)]
	var blade: Transform3D = view.body(i).blade().global_transform
	return [blade * Vector3(-0.5, 0.0, 0.0), blade * Vector3(0.5, 0.0, 0.0)]


# Wind drawn in to the raised blade, its light growing up the edge all the way to
# the shot. As the aim locks one pulse runs to the point.
func _charge(i: int, blade: Array[Vector3], color: Color, tick: float, start: float,
		locked: float, facing: Vector3, heat: float) -> void:
	_charges[i] = true
	var part: float = clampf(tick / start, 0.0, 1.0)
	var root: Vector3 = blade[0] + facing * 0.03
	var tip: Vector3 = blade[1] + facing * 0.03
	var lit: Vector3 = root.lerp(tip, 0.3 + 0.7 * part)
	var along: Vector3 = (tip - root).normalized()
	_glows[i].color = Color(color.r * 1.5, color.g * 1.5, color.b * 1.8, 0.3 + 0.35 * part)
	_glows[i].stroke(root - along * 0.05, lit + along * 0.08, 0.08 + 0.16 * part, facing)
	_cores[i].color = Color(0.9, 1.0, 1.25) * (1.0 + 0.4 * part * heat)
	_cores[i].color.a = 0.5 + 0.5 * part
	_cores[i].stroke(root, lit, 0.015 + 0.035 * part, facing)
	var side: Vector3 = facing.cross(Vector3.UP).normalized()
	_winds[i].color = Color(0.75, 0.86, 1.3, 0.3 + 0.45 * part)
	for k: int in 8 + int(14.0 * part):
		var phase: float = fposmod(tick / (10.0 + k % 5) + k * 0.618, 1.0)
		var angle: float = k * 2.4 + phase * 1.1
		var out: Vector3 = side * cos(angle) + Vector3.UP * sin(angle)
		var to: Vector3 = root.lerp(lit, fposmod(k * 0.377, 1.0))
		var head: Vector3 = to + out * 0.85 * (1.0 - phase)
		_winds[i].stroke(head, head + out * (0.3 - 0.2 * phase), 0.022, facing)
	var run: float = (tick - locked) / 7.0
	if run >= 0.0 and run <= 1.3:
		var front: Vector3 = root.lerp(tip, minf(run, 1.0))
		var back: Vector3 = root.lerp(tip, clampf(run - 0.35, 0.0, 1.0))
		_cores[i].stroke(back - along * 0.05, front + along * 0.05, 0.14 * heat, facing)
		if run >= 1.0:
			_cores[i].stroke(tip - side * 0.2, tip + side * 0.2, 0.035, facing)
			_cores[i].stroke(tip - Vector3.UP * 0.2, tip + Vector3.UP * 0.2, 0.035, facing)


# The flash as the beam leaves: under 90 cm across with its glow, and gone in six
# ticks.
static func _star(shape: Flat, at: Vector3, since: float, facing: Vector3, heat: float) -> void:
	if since < 0.0 or since >= 6.0:
		return
	var left: float = 1.0 - since / 6.0
	var side: Vector3 = facing.cross(Vector3.UP).normalized()
	shape.color = Color(0.9, 0.98, 1.2)
	shape.color.a = left
	for k: int in 4:
		var angle: float = PI * 0.25 * k + 0.2
		var out: Vector3 = (side * cos(angle) + Vector3.UP * sin(angle)) * (0.36 if k % 2 == 0 else 0.24)
		shape.stroke(at + facing * 0.05 - out, at + facing * 0.05 + out, 0.08 * left, facing)


# Two beams that met go no further than halfway to each other.
func _clashed(state: Dictionary, rules: Dictionary, length: float) -> float:
	for fighter: Dictionary in state.fighters:
		if int(fighter.hit) == 0 or fighter.attack == "" \
				or rules.fighters[fighter.who].moves[fighter.attack].kind != "beam":
			return length
	var first: Dictionary = state.fighters[0]
	var second: Dictionary = state.fighters[1]
	var apart: float = Units.point(first.x, 0, first.z).distance_to(Units.point(second.x, 0, second.z))
	return minf(length, maxf(apart * 0.5 - 0.5, 0.1))


# Nothing while the aim can still turn. From the lock the lane runs out along
# the floor, as wide as the beam, and stays faint.
func _lane(i: int, from: Array[Vector3], length: float, width: float, color: Color, tick: float,
		locked: float, start: float) -> void:
	var lane: Flat = _lanes[i]
	if tick >= locked and tick < start:
		var since: float = tick - locked
		var out: float = length * clampf(since / IGNITE, 0.05, 1.0)
		var fresh: float = 1.0 - clampf((since - IGNITE) / 6.0, 0.0, 1.0)
		var way: Vector3 = from[1]
		var side := Vector3(-way.z, 0.0, way.x) * width * 0.5
		var low := Vector3(from[0].x, 0.025, from[0].z)
		var far: Vector3 = low + way * out
		lane.color = Color(color.r, color.g, color.b, lerpf(0.2, 0.5, fresh))
		lane.quad(low - side, far - side, far + side, low + side)
		# Inside the lane, so that nothing is drawn wider than what hits.
		for edge: Vector3 in [side, -side]:
			var inner: Vector3 = edge - edge.normalized() * 0.05
			lane.quad(low + inner, far + inner, far + edge, low + edge)
	lane.flush()


# A bowed blade of wind, as wide as what hits, with its light trailing behind.
func _slash(i: int, state: Dictionary, rules: Dictionary, older: Dictionary, blend: float,
		heat: float) -> void:
	var shape: Flat = _slashes[i]
	var orb: MeshInstance3D = _orbs[i]
	var shot: Dictionary = _shot(state, i)
	orb.visible = not shot.is_empty()
	if shot.is_empty():
		shape.flush()
		return
	var move: Dictionary = rules.fighters[state.fighters[i].who].moves[shot.move]
	var at: Vector3 = Units.point(shot.x, shot.y, shot.z)
	var velocity: Vector3 = Units.point(shot.vx, 0, shot.vz)
	var before: Dictionary = _shot(older, i)
	at = (Units.point(before.x, before.y, before.z) if not before.is_empty() else at - velocity) \
			.lerp(at, blend)
	var way: Vector3 = velocity.normalized()
	var across := Vector3(-way.z, 0.0, way.x)
	var half: float = float(move.cover) / Units.METER
	# Tipped, so that the side-on camera sees the blade and not its edge.
	var tipped: Vector3 = (across + Vector3.UP * 0.6)
	for k: int in 16:
		var from: float = -1.0 + k / 8.0
		var to: float = -1.0 + (k + 1) / 8.0
		var a: Vector3 = at + tipped * half * from + way * 0.34 * (1.0 - from * from)
		var b: Vector3 = at + tipped * half * to + way * 0.34 * (1.0 - to * to)
		shape.quad(a, b, b - way * (0.13 * (1.0 - to * to) + 0.01),
				a - way * (0.13 * (1.0 - from * from) + 0.01))
	shape.flush()
	var camera: Camera3D = get_viewport().get_camera_3d()
	var turn: float = Energy.screen_turn(camera.global_basis, velocity) if camera != null else 0.0
	var color: Color = Contacts.color(i, state, rules)
	var material := orb.material_override as ShaderMaterial
	var values: Dictionary = {"color": color, "style": Contacts.style(i, state, rules),
			"power": heat * 0.5, "size": Vector2(1.5, half * 1.3), "stream": 1.0, "seed": i + 0.3,
			"turn": 0.0 if is_nan(turn) else turn, "clock": fposmod(int(state.tick) / 60.0, 1000.0),
			"strength": 0.55}
	for key: String in values:
		material.set_shader_parameter(key, values[key])
	orb.position = at - way * 0.35


static func _shot(state: Dictionary, who: int) -> Dictionary:
	for shot: Dictionary in state.get("projectiles", []):
		if int(shot.who) == who:
			return shot
	return {}


func clear() -> void:
	beams.clear()
	for i: int in 2:
		for shape: Flat in [_lanes[i], _glows[i], _winds[i], _cores[i], _slashes[i]]:
			shape.flush()
		_orbs[i].visible = false
