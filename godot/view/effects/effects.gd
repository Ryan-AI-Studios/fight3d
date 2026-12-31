# The one way in. Hand every event to play(); call attach_blade() once per
# fighter so swings can follow the weapon. Effects only read: they never change
# the fight.
#
# Event: {kind, id?, position, direction, strength 0..1, style, color, who?,
# duration?, length?, speed?, width?, target?}. Unknown kinds are ignored.
extends Node3D

const Look := preload("res://view/effects/look.gd")
const Spec := preload("res://view/effects/spec.gd")
const Layers := preload("res://view/effects/layers.gd")
const Hits := preload("res://view/effects/hits.gd")
const Trail := preload("res://view/effects/trail.gd")
const Energy := preload("res://view/effects/energy.gd")
const Beams := preload("res://view/effects/beams.gd")
const ScreenPass := preload("res://view/effects/screen.gd")
const WarmUp := preload("res://view/effects/warm_up.gd")

const TRAILS: int = 6
const REMEMBERED: int = 256
const KINDS: Array[String] = ["muzzle", "pierced", "clash", "swing", "hit", "block", "counter", "deflect", "launch", "knockdown",
		"land", "grow", "projectile", "beam", "ultimate_start", "ultimate_end", "charge", "aura_start",
		"aura_end"]

## Set false to drive advance() yourself, as the tests and pictures do.
var automatic: bool = true
var quality: int = Look.Quality.HIGH
var reduced_flash: bool = false
var layers: Layers
var energy: Energy
var beams: Beams
var screen: ScreenPass
var hits: Hits
var _trails: Array[Trail] = []
var _next_trail: int = 0
# The trail each fighter last started.
var _newest: Dictionary = {}
var _blades: Dictionary = {}
var _seen: Dictionary = {}
var _order: Array[String] = []
var _clock: float = 0.0


func _init() -> void:
	layers = Layers.new()
	energy = Energy.new()
	beams = Beams.new()
	screen = ScreenPass.new()
	hits = Hits.new(layers)
	add_child(screen)
	add_child(layers)
	add_child(energy)
	add_child(beams)
	for i: int in TRAILS:
		var trail := Trail.new()
		_trails.append(trail)
		add_child(trail.node)
	beams.on_fire = _beam_fired
	set_quality(Look.Quality.HIGH)


func set_quality(level: int) -> void:
	quality = clampi(level, Look.Quality.LOW, Look.Quality.HIGH)
	hits.spark_share = Look.SPARKS[quality]
	hits.dust_size = hits.Dust.SIZES[quality]
	layers.lights_allowed = Look.LIGHTS[quality]
	screen.ripple_allowed = Look.RIPPLE[quality]


func set_reduced_flash(on: bool) -> void:
	reduced_flash = on
	screen.reduced = on
	_set_heat()
	# Someone turning this on needs it for what is on screen now.
	beams.set_calm(on, hits.heat)
	energy.set_power(hits.heat)
	if on:
		layers.calm(hits.heat)
		screen.calm()
		for trail: Trail in _trails:
			trail.calm(hits.heat)


func attach_blade(who: int, inner: Node3D, outer: Node3D) -> void:
	_blades[who] = [inner, outer]


## See Trail.seed_past. Call right after the swing is played.
func seed_swing(who: int, past: Array) -> void:
	var trail: Trail = _newest.get(who)
	# Only while it has not been advanced, and not reused for the other fighter.
	if trail != null and trail.who == who and trail.fresh():
		trail.seed_past(past)


## The swing was cut short: its trail takes no more places.
func end_swing(who: int) -> void:
	for trail: Trail in _trails:
		if trail.active and trail.who == who:
			trail.finish()


## Takes every trail away: what follows would hold them on screen.
func stop_trails() -> void:
	for trail: Trail in _trails:
		trail.stop()


## True when the event did something. A repeated id, a replayed tick, is quiet.
func play(event: Dictionary) -> bool:
	var s: Spec = Spec.read(event)
	if not KINDS.has(s.kind):
		return false
	if event.get("id") != null and not _first_time("%s/%s/%d" % [event.id, s.kind, s.who]):
		return false
	_aim(s)
	_set_heat(s.calm)
	match s.kind:
		"swing":
			_swing(s)
		"hit":
			hits.hit(s)
			if s.strength >= 0.6:
				_heavy(s, 0.0, 0.02)
			# Any blow's ribbon goes past the one struck, so that his face is seen.
			Trail.set_behind(_trails, s.who, s, s.strength >= 0.6, reduced_flash or s.calm)
		"clash":
			hits.clash(s)
			_heavy(s, 1.0, 0.04)
		"block":
			hits.block(s)
		"counter":
			hits.counter(s)
			_heavy(s, 0.0, 0.055 if s.strength >= 0.6 else 0.02)
			Trail.set_behind(_trails, s.who, s, s.strength >= 0.6, reduced_flash or s.calm)
		"deflect":
			hits.deflect(s)
			screen.shake(0.025)
		"launch":
			hits.launch(s)
			Trail.set_behind(_trails, s.who, s)
			# Reduced flash asks for calm: the swing's trail stops where it struck.
			if reduced_flash and not s.calm:
				end_swing(s.who)
			_heavy(s, 0.0, 0.025)
		"knockdown":
			hits.knockdown(s)
			screen.shake(0.05)
		"land":
			hits.land(s)
		"grow":
			hits.grow(s)
		"projectile":
			energy.projectile(s, hits.heat, hits.lean)
		"beam":
			beams.start(s, hits.heat, true)
		"muzzle":
			# The star at the hands is drawn with the beam: small, so that the cut is seen.
			screen.shake(0.075)
		"pierced":
			# Set back behind the one hit, who is read through it.
			var camera: Camera3D = _camera()
			if camera != null:
				s.at += (s.at - camera.global_position).normalized() * 0.45
			hits.pierced(s)
			screen.shake(0.05)
		"charge":
			beams.start(s, hits.heat, false)
		"aura_start":
			energy.aura(s, hits.heat)
		"aura_end":
			energy.end_aura(s.who)
		"ultimate_start":
			_ultimate(s)
		"ultimate_end":
			screen.set_drain(false, s.color)
	return true


## Where the camera is now decides which way flat layers lean.
func _aim(s: Spec) -> void:
	var camera: Camera3D = _camera()
	hits.lean = _screen_angle(camera, s.direction)
	hits.right = camera.global_basis.x if camera != null else Vector3.RIGHT
	hits.forward = -camera.global_basis.z if camera != null else Vector3.FORWARD


## Reduced flash keeps every shape but leaves the middle in the signature color.
## Only full-picture flashes are rationed: a contact is too small to count.
func _set_heat(calm: bool = false) -> void:
	hits.glare = not (reduced_flash or calm)
	hits.heat = 0.35 if reduced_flash or calm else 1.0
	beams.calm = reduced_flash


# Hits have no ripple: it doubled the ink outlines into black blocks.
func _heavy(s: Spec, ripple: float, shake: float) -> void:
	if ripple > 0.0:
		screen.ripple(s.at, ripple)
	screen.shake(shake)


func _swing(s: Spec) -> void:
	var trail: Trail = _trails[_next_trail]
	_next_trail = (_next_trail + 1) % TRAILS
	_newest[s.who] = trail
	trail.start(s.who, _blades.get(s.who, []), s.at, s.direction,
			s.duration if s.duration > 0.0 else 0.12, s.style, s.color, hits.heat,
			fposmod(_next_trail * 0.37, 1.0))


func _beam_fired(s: Spec) -> void:
	_aim(s)
	_set_heat()
	hits.muzzle(s)
	screen.shake(0.075)


func _ultimate(s: Spec) -> void:
	screen.set_drain(true, s.color)
	screen.darken(Color(0.0, 0.0, 0.01), 0.8)
	var chest: Vector3 = s.at
	# All of this stands behind the fighter: the start of an attack stays visible.
	layers.spawn("back_flash", chest, 0.6, 0.05, {"color": s.color, "size": Vector2.ONE * 4.2,
			"shape": s.style, "seed": 2.0, "power": hits.heat * 0.6, "turn": 0.0, "lift": -0.6})
	layers.spawn("back_slash", chest, 0.65, 0.08, {"color": s.color, "size": Vector2(7.0, 0.55),
			"turn": PI * 0.5, "bend": 0.0, "power": hits.heat * 0.6, "ink": 1.0, "lift": -0.7})
	for i: int in 2:
		layers.spawn("ring", chest, 0.55 + 0.15 * i, 0.12 + i * 0.16, {"color": s.color,
				"size": Vector2.ONE * (4.2 + i * 1.6), "thickness": 0.05, "style": 2 if i == 0 else s.style,
				"flat_ground": false, "seed": 0.3 + 0.4 * i, "power": hits.heat * 0.6, "turn": 0.0,
				"lift": -0.6})
	layers.flare(chest, s.color, 2.5, 0.7)


func _first_time(key: String) -> bool:
	if _seen.has(key):
		return false
	_seen[key] = true
	_order.append(key)
	if _order.size() > REMEMBERED:
		_seen.erase(_order.pop_front())
	return true


func _camera() -> Camera3D:
	return get_viewport().get_camera_3d() if is_inside_tree() else null


## The way a world direction points on screen; right is 0, up is a quarter turn.
func _screen_angle(camera: Camera3D, direction: Vector3) -> float:
	var local: Vector3 = direction
	if camera != null:
		local = camera.global_basis.inverse() * direction
	return atan2(local.y, local.x) if Vector2(local.x, local.y).length() > 0.05 else 0.0


## Await this once while loading, with the screen covered and a camera looking
## at the point given.
func warm_up(at: Vector3) -> void:
	await WarmUp.run(self, at)
	screen.budget = ScreenPass.FlashBudget.new()


func shake_offset() -> Vector2:
	return screen.shake_offset()


func _process(delta: float) -> void:
	if automatic:
		advance(delta)


## held keeps the trails still, as in a hit's freeze; everything else goes on.
func advance(delta: float, held: bool = false) -> void:
	_clock += delta
	var camera: Camera3D = _camera()
	layers.advance(delta)
	if camera != null:
		energy.aim_projectiles(camera)
	energy.advance(delta)
	beams.advance(delta)
	for trail: Trail in _trails:
		if held:
			trail.hold(delta)
		else:
			trail.advance(delta)
	screen.advance(delta, camera)


func clear() -> void:
	layers.clear()
	energy.clear()
	beams.clear()
	screen.clear()
	for trail: Trail in _trails:
		trail.stop()
	# A new round counts ticks from the start again.
	_seen.clear()
	_order.clear()
