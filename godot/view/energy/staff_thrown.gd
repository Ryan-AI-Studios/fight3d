# The staff fighter's projectile and beam: a jade pebble on a low arc, and the
# staff itself run out as a pillar of stone, as thick as what hits and ending
# where it ends. One of these draws one fighter.
extends Node3D

const Shapes := preload("res://view/shapes.gd")
const Flat := preload("res://view/energy/flat.gd")
const Contacts := preload("res://view/match_contacts.gd")
const ViewMoves := preload("res://view/view_moves.gd")
const Units := preload("res://view/units.gd")
const LongStaff := preload("res://view/energy/long_staff.gd")

## Ticks a pebble takes from the palm onto the rules' line, the height of its
## arc and the distance the arc takes.
const LEAVES: float = 8.0
const ARC: float = 0.14
const ARC_LONG: float = 3.0
const STONE := Color(0.33, 0.35, 0.34)
const JADE := Color(0.2, 0.85, 0.6)
const CRACKS: int = 36

var _pebble := Node3D.new()
var _wisp := Flat.new()
var _pillar := Node3D.new()
var _shaft: MeshInstance3D
var _cap: MeshInstance3D
var _cracks: Array[MeshInstance3D] = []
## His own staff for the pillar, or null without art; then the stone one draws.
var _long: MeshInstance3D = LongStaff.make()
var _motes := Flat.new()
var _offset := Vector3.ZERO
var _left := Vector3.ZERO
var _thrown_at: int = -1


func _init() -> void:
	var stone: Material = Shapes.material(STONE)
	var jade: Material = Shapes.material(JADE, 0.6)
	var ball := SphereMesh.new()
	ball.radius = 0.085
	ball.height = 0.15
	ball.radial_segments = 7
	ball.rings = 4
	Shapes.add(_pebble, ball, jade, Vector3.ZERO)
	# A rind of the stone it was, around the jade.
	Shapes.box(_pebble, Vector3(0.1, 0.1, 0.19), stone, Vector3.ZERO)
	add_child(_pebble)
	_pebble.visible = false
	add_child(_wisp)
	add_child(_motes)
	# Along its own x, a meter long before it is stretched.
	_shaft = Shapes.cylinder(_pillar, 1.0, 1.0, stone, Vector3.ZERO)
	_cap = Shapes.cylinder(_pillar, 1.0, 1.0, jade, Vector3.ZERO)
	for node: Node in _pillar.get_children():
		(node as Node3D).rotation.z = -PI * 0.5
	for i: int in CRACKS:
		_cracks.append(Shapes.box(_pillar, Vector3(0.24, 0.02, 0.02), jade, Vector3.ZERO))
	add_child(_pillar)
	_pillar.visible = false
	if _long != null:
		add_child(_long)


## show is the energy_show.gd that asks, for its beam's line and floor lane.
func draw(i: int, state: Dictionary, rules: Dictionary, view: Node3D, heat: float,
		show: Node3D) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	var facing: Vector3 = camera.global_basis.z if camera != null else Vector3.BACK
	_beam(i, state, rules, view, show, facing)
	_shot(i, state, rules, view, facing)


func _beam(i: int, state: Dictionary, rules: Dictionary, view: Node3D, show: Node3D,
		facing: Vector3) -> void:
	var fighter: Dictionary = state.fighters[i]
	var move: Dictionary = {} if fighter.attack == "" \
			else rules.fighters[fighter.who].moves[fighter.attack]
	_motes.flush()
	_pillar.visible = false
	if _long != null:
		_long.visible = false
	var lane: Flat = show._lanes[i]
	if move.is_empty() or move.kind != "beam":
		lane.flush()
		return
	var start: float = move.start
	var tick: float = maxf(float(fighter.attack_tick)
			+ (0.0 if int(state.freeze) > 0 else view.blend_drawn - 1.0), 0.0)
	if int(fighter.attack_tick) >= int(move.start):
		tick = maxf(tick, start)
	var from: Array[Vector3] = show.muzzle(fighter, move, rules)
	var length: float = float(int(move.reach) - int(move.from)) / Units.METER
	var half: float = float(int(move.cover)) / Units.METER
	var color: Color = Contacts.color(i, state, rules)
	var locked: float = start - float(rules.combat.beam_lock_ticks)
	show._lane(i, from, length, half * 2.0, color, tick, locked, start)
	if tick < start:
		_gather(from, tick / start, tick, facing)
		return
	var since: float = tick - start
	var live: float = move.live
	# Full on the tick it hits; then it thins to the staff it was and draws back.
	var thin: float = 1.0 - smoothstep(live, live + 8.0, since)
	var long: float = show._clashed(state, rules, length) \
			* (1.0 - smoothstep(live + 6.0, live + 18.0, since))
	if long <= 0.01:
		return
	var way: Vector3 = from[1]
	var radius: float = lerpf(0.03, half, thin)
	if _long != null:
		_long.span(from[0], from[0] + way * long, radius, 0.7)
		return
	_pillar.visible = true
	_pillar.transform = Transform3D(Basis(way, Vector3.UP, way.cross(Vector3.UP)), from[0])
	_shaft.scale = Vector3(radius * 0.9, long, radius * 0.9)
	_shaft.position = Vector3(long * 0.5, 0.0, 0.0)
	_cap.scale = Vector3(radius, 0.18, radius)
	_cap.position = Vector3(long - 0.09, 0.0, 0.0)
	# Crooked lines of jade wandering round the stone.
	for k: int in CRACKS:
		var at: float = (k + 0.5) * length / CRACKS
		var turn: float = k * 1.9
		var crack: MeshInstance3D = _cracks[k]
		crack.visible = at < long - 0.25 and thin > 0.5
		crack.position = Vector3(at, cos(turn) * radius * 0.92, sin(turn) * radius * 0.92)
		crack.rotation = Vector3(turn, 0.45 if k % 2 == 0 else -0.45, 0.0)


# Motes of jade drawn in to the end of the staff.
func _gather(from: Array[Vector3], part: float, tick: float, facing: Vector3) -> void:
	var side: Vector3 = facing.cross(Vector3.UP).normalized()
	_motes.color = Color(JADE, 0.35 + 0.45 * part)
	for k: int in 5 + int(7.0 * part):
		var phase: float = fposmod(tick / (14.0 + k % 4) + k * 0.618, 1.0)
		var out: Vector3 = side * cos(k * 2.4) + Vector3.UP * sin(k * 2.4)
		var head: Vector3 = from[0] + out * (0.05 + 0.4 * (1.0 - phase))
		_motes.stroke(head, head + out * 0.09, 0.025, facing)
	_motes.flush()


func _shot(i: int, state: Dictionary, rules: Dictionary, view: Node3D, facing: Vector3) -> void:
	var shot: Dictionary = _of(state, i)
	_pebble.visible = not shot.is_empty()
	_wisp.flush()
	if shot.is_empty():
		_thrown_at = -1
		return
	var blend: float = view.blend_drawn
	var at: Vector3 = Units.point(shot.x, shot.y, shot.z)
	var velocity: Vector3 = Units.point(shot.vx, 0, shot.vz)
	var before: Dictionary = _of(view.older_drawn, i)
	at = (Units.point(before.x, before.y, before.z) if not before.is_empty() else at - velocity) \
			.lerp(at, blend)
	if _thrown_at < 0 or _thrown_at > int(state.tick):
		_thrown_at = state.tick
		_offset = view.palm(i) - at
		_left = view.palm(i)
	at += _offset * clampf(1.0 - (int(state.tick) - _thrown_at + blend - 1.0) / LEAVES, 0.0, 1.0)
	var way: Vector3 = velocity.normalized()
	var gone: float = maxf((at - _left).dot(way), 0.0)
	var high: float = ARC * sin(PI * clampf(gone / ARC_LONG, 0.0, 1.0))
	at.y += high
	_pebble.position = at
	_pebble.rotation = Vector3(state.tick * 0.31, 0.0, state.tick * 0.23)
	_wisp.color = Color(JADE, 0.8)
	var tail: float = clampf(gone, 0.05, 0.7)
	for k: int in 3:
		var off: Vector3 = Vector3.UP * (k - 1) * 0.06
		_wisp.stroke(at - way * 0.08 + off * 0.5, at - way * tail * (1.0 - 0.2 * absi(k - 1)) + off
				- Vector3.UP * high * 0.3, 0.06, facing)
	_wisp.flush()


static func _of(state: Dictionary, who: int) -> Dictionary:
	for shot: Dictionary in state.get("projectiles", []):
		if int(shot.who) == who:
			return shot
	return {}


func clear() -> void:
	_pebble.visible = false
	_pillar.visible = false
	if _long != null:
		_long.visible = false
	_wisp.flush()
	_motes.flush()
	_thrown_at = -1
