# What flies and fires: the charge in the open hand, the beam's lane and body, and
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
const PalmGlow := preload("res://view/energy/palm_glow.gd")
const ViewMoves := preload("res://view/view_moves.gd")
const Units := preload("res://view/units.gd")
const Cast := preload("res://view/cast_pose.gd")
const Look := preload("res://view/effects/look.gd")

const ORB := preload("res://view/effects/shaders/orb.gdshader")
## Ticks a wind takes from the palm onto the rules' line.
const LEAVES: float = 8.0
## Ticks the lane takes to run out from the fighter as the aim locks.
const IGNITE: float = 7.0
## A pillar of stone starts this far before his hand, and at most this much
## further out than the rules' beam, so that both hands can reach forward.
const HAND: float = 0.08
const STONE_FURTHER: float = 0.2

var beams := Beams.new()
var _lanes: Array[Flat] = []
var _glows: Array[Flat] = []
var _cores: Array[Flat] = []
var _palms: Array[PalmGlow] = []
var _winds: Array[Flat] = []
var _slashes: Array[Flat] = []
var _orbs: Array[MeshInstance3D] = []
## Per fighter: a charge is showing, for tests.
var _charges: Array[bool] = [false, false]
## Per fighter: how far a shot in the air began from the palm, and when.
var _offsets: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _thrown_at: Array[int] = [-1, -1]
var _left: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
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
		_palms.append(PalmGlow.new())
		add_child(_palms[i])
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
		_slash(i, state, rules, view, heat)


## Where a fighter's beam begins and the level way it runs.
static func muzzle(fighter: Dictionary, move: Dictionary, rules: Dictionary) -> Array[Vector3]:
	var angle: float = Units.radians(fighter.facing)
	var way := Vector3(cos(angle), 0.0, sin(angle))
	var height: float = float(rules.fighters[fighter.who].height) / Units.METER
	return [Units.point(fighter.x, fighter.y, fighter.z) + way * float(move.from) / Units.METER
			+ Vector3.UP * height * Cast.BEAM_HEIGHT, way]


func _beam(i: int, state: Dictionary, rules: Dictionary, view: Node3D, heat: float) -> void:
	var fighter: Dictionary = state.fighters[i]
	var move: Dictionary = {} if fighter.attack == "" \
			else rules.fighters[fighter.who].moves[fighter.attack]
	var charging: bool = false
	var tick: float = 0.0
	var start: float = 0.0
	if not move.is_empty() and ViewMoves.thrown_or_fired(move):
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
		_charge(i, view.palm(i), color, tick, start, locked if move.kind == "beam" else INF, facing,
				heat)
	_glows[i].flush()
	_winds[i].flush()
	_palms[i].visible = false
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
		# Back with the palm as the recoil pushes it, and still on the rules' line.
		var palm: Vector3 = view.palm(i)
		# Stone grows from in front of his front hand, never over it.
		var style: int = Contacts.style(i, state, rules)
		var further: float = STONE_FURTHER if style == Look.Style.DONGHUA else 0.0
		var back: float = clampf((palm - from[0]).dot(from[1]) + (HAND if further > 0.0 else 0.0),
				-0.08, further)
		# A clash close in leaves less pillar than that to start beyond.
		var reaches: float = _clashed(state, rules, length)
		back = minf(back, maxf(reaches, 0.0))
		beams.start(Spec.read({"position": from[0] + from[1] * back, "direction": from[1], "who": i,
				"color": color, "style": style, "length": length - back,
				"width": width,
				"duration": float(move.live) / 60.0}), heat * 0.4, true, start / 60.0)
		# From further back by as much, so that its end stays where the rules have it.
		beams.pose(i, tick / 60.0, maxf(reaches - back, 0.0))
		if _fired[i] < 0 or _fired[i] > int(state.tick):
			_fired[i] = state.tick
		if tick < start + float(move.live):
			_palms[i].show_at(palm + facing * 0.06, color)
		_star(_cores[i], palm,
				float(int(state.tick) - _fired[i]) + view.blend_drawn, facing, heat)
	_cores[i].flush()


# Wind drawn in close round the open hand, and light gathering in it. As a
# beam's aim locks the palm flashes once.
func _charge(i: int, palm: Vector3, color: Color, tick: float, start: float, locked: float,
		facing: Vector3, heat: float) -> void:
	_charges[i] = true
	var part: float = clampf(tick / start, 0.0, 1.0)
	var beam: bool = locked != INF
	var at: Vector3 = palm + facing * 0.05
	var side: Vector3 = facing.cross(Vector3.UP).normalized()
	_winds[i].color = Color(0.75, 0.86, 1.3, 0.35 + 0.45 * part)
	for k: int in 6 + int(10.0 * part):
		var phase: float = fposmod(tick / (10.0 + k % 5) + k * 0.618, 1.0)
		var angle: float = k * 2.4 + phase * 2.2
		var out: Vector3 = side * cos(angle) + Vector3.UP * sin(angle)
		var head: Vector3 = at + out * (0.05 + 0.3 * (1.0 - phase))
		_winds[i].stroke(head, head + out.rotated(facing.normalized(), 0.9) * (0.12 - 0.06 * phase), 0.018,
				facing)
	var size: float = 0.05 + (0.11 if beam else 0.05) * part
	_glows[i].color = Color(color.r * 1.5, color.g * 1.5, color.b * 1.8, 0.35 + 0.4 * part)
	_cores[i].color = Color(0.9, 1.0, 1.25) * (1.0 + 0.3 * part * heat)
	_cores[i].color.a = 0.4 + 0.6 * part
	for k: int in 4:
		var angle: float = PI * 0.25 * k + tick * 0.05
		var out: Vector3 = side * cos(angle) + Vector3.UP * sin(angle)
		_glows[i].stroke(at - out * size * 1.4, at + out * size * 1.4, size * 0.9, facing)
		_cores[i].stroke(at - out * size * 0.6, at + out * size * 0.6, size * 0.35, facing)
	var since: float = tick - locked
	if since >= 0.0 and since < 7.0:
		var left: float = 1.0 - since / 7.0
		for way: Vector3 in [side, Vector3.UP]:
			_cores[i].stroke(at - way * 0.3, at + way * 0.3, 0.05 * left * heat, facing)


# The flash as the beam leaves: thin rays under 75 cm across, gone in four ticks.
static func _star(shape: Flat, at: Vector3, since: float, facing: Vector3, heat: float) -> void:
	if since < 0.0 or since >= 4.0:
		return
	var left: float = 1.0 - since / 4.0
	var side: Vector3 = facing.cross(Vector3.UP).normalized()
	shape.color = Color(0.9, 0.98, 1.2)
	shape.color.a = left * heat
	for k: int in 4:
		var angle: float = PI * 0.25 * k + 0.2
		var out: Vector3 = (side * cos(angle) + Vector3.UP * sin(angle)) * (0.36 if k % 2 == 0 else 0.24)
		shape.stroke(at + facing * 0.05 - out, at + facing * 0.05 + out, 0.045 * left, facing)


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
func _slash(i: int, state: Dictionary, rules: Dictionary, view: Node3D, heat: float) -> void:
	var older: Dictionary = view.older_drawn
	var blend: float = view.blend_drawn
	var shape: Flat = _slashes[i]
	var orb: MeshInstance3D = _orbs[i]
	var shot: Dictionary = _shot(state, i)
	orb.visible = not shot.is_empty()
	if shot.is_empty():
		_thrown_at[i] = -1
		shape.flush()
		return
	var move: Dictionary = rules.fighters[state.fighters[i].who].moves[shot.move]
	var at: Vector3 = Units.point(shot.x, shot.y, shot.z)
	var velocity: Vector3 = Units.point(shot.vx, 0, shot.vz)
	var before: Dictionary = _shot(older, i)
	at = (Units.point(before.x, before.y, before.z) if not before.is_empty() else at - velocity) \
			.lerp(at, blend)
	# It leaves the open hand and settles onto the rules' line.
	if _thrown_at[i] < 0 or _thrown_at[i] > int(state.tick):
		_thrown_at[i] = state.tick
		_offsets[i] = view.palm(i) - at
		_left[i] = view.palm(i)
	at += _offsets[i] * clampf(1.0 - (int(state.tick) - _thrown_at[i] + blend - 1.0) / LEAVES, 0.0, 1.0)
	var way: Vector3 = velocity.normalized()
	# How far it has come, so that its trail never reaches back through him.
	var gone: float = maxf((at - _left[i]).dot(way), 0.0)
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
			"power": heat * 0.5, "size": Vector2(clampf(gone * 1.4, 0.15, 1.5), half * 1.3), "stream": 1.0, "seed": i + 0.3,
			"turn": 0.0 if is_nan(turn) else turn, "clock": fposmod(int(state.tick) / 60.0, 1000.0),
			"strength": 0.55}
	for key: String in values:
		material.set_shader_parameter(key, values[key])
	orb.position = at - way * minf(gone * 0.3, 0.35)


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
		_palms[i].visible = false
		_fired[i] = -1
		_thrown_at[i] = -1
		_charges[i] = false
