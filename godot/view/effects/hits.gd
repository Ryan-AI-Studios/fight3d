# What each kind of contact looks like. Every hit is layered in time: a hard
# first frame, the shape opening, streaks leaving, then a soft end.
extends RefCounted

const Look := preload("res://view/effects/look.gd")
const Spec := preload("res://view/effects/spec.gd")
const Layers := preload("res://view/effects/layers.gd")
const Dust := preload("res://view/effects/dust.gd")
const Behind := preload("res://view/effects/behind.gd")
const Rich := preload("res://view/effects/rich.gd")
const StageParts := preload("res://view/stage/parts.gd")

## Meters the standing dust is set back, so that a body in it stays in front.
const BEHIND: float = 0.5
## How solid the stage's dust is where more would count as a flash: at a
## launcher's feet, under the burst, and every landing with reduced flash.
const SOLID: float = 0.9
const FAINT: float = 0.45

## Off while a slam lands, whose dust is the stage's own: no chips either, which
## are round and read as bubbles beside it.
var floor_dust: bool = true
## The stage's own landing dust, called with a spot, a seed and how solid it is.
## Unset, and with that part off, the blows raise theirs.
var puffs: Callable
var layers: Layers
var spark_share: float = 1.0
## Below 1 when the reduced-flash setting is on or the flash budget is spent.
var heat: float = 1.0
## False with reduced flash: no white middle, and a strong blow is one opening at
## two thirds of the size with no ring. The halo behind a heavy blow shrinks
## to two thirds again with the setting (see reduced).
var glare: bool = true
## True with the reduced-flash setting alone, not when the flash budget is spent.
var reduced: bool = false
## The size of a strong blow's burst with reduced flash.
const CALM: float = 2.0 / 3.0
## Screen right in the world, for layers placed side by side.
var right: Vector3 = Vector3.RIGHT
## The way the camera looks, and how much smaller dust is at a lower quality.
var forward: Vector3 = Vector3.FORWARD
var dust_size: float = 1.0
## {"lift": meters} while the large shapes of a blow go behind the one struck.
var _back: Dictionary = {}
## Screen angle of the event's direction, set before each play.
var lean: float = 0.0
## Shader values that open a big contact over its target; empty otherwise.
var _opening: Dictionary = {}
## {"once": true} while playing a strong blow, else empty: see flash.gdshader.
var _once: Dictionary = {}
var _seed: float = 0.0


func _init(target: Layers) -> void:
	layers = target


func _next_seed() -> float:
	_seed = fposmod(_seed + 0.3819, 7.0)
	return _seed


func _flash(s: Spec, size: float, life: float, color: Color, turn: float = 0.0,
		extra: Dictionary = {}) -> void:
	layers.spawn("flash" if _back.is_empty() else "back_flash", s.at, life, 0.0, {"color": color, "size": Vector2.ONE * size,
			"shape": s.style, "seed": _next_seed(), "power": heat, "turn": turn, "white": 1.0 if glare else 0.0}.merged(extra, true).merged(_once).merged(_opening).merged(_back, true))


func _sparks(s: Spec, color: Color, life: float, reach: float, aim: float, spread: float,
		amount: float, extra: Dictionary = {}) -> void:
	var values: Dictionary = {"color": color, "reach": reach, "aim": aim, "spread": spread,
			"fraction": amount, "share": spark_share, "power": heat, "weight": 1.0, "gravity": 1.0,
			"motes": 0.0, "thickness": [0.032, 0.034, 0.038][s.style]}
	values.merge(extra, true)
	values.merge(_once)
	values.merge(_opening)
	layers.spawn("sparks", s.at, life, 0.02 if _once.is_empty() else 0.0, values)


func _ring(s: Spec, color: Color, size: float, life: float, delay: float, thickness: float,
		style: int, flat: bool = false, at: Vector3 = Vector3.INF) -> void:
	layers.spawn("ring", s.at if at == Vector3.INF else at, life, delay, {"color": color,
			"size": Vector2.ONE * size, "thickness": thickness, "style": style, "flat_ground": flat,
			"seed": _next_seed(), "power": heat, "turn": 0.0, "lift": 0.3}.merged(_once)
			.merged({} if flat else _opening).merged({} if flat else _back, true))


func _cut(s: Spec, color: Color, length: float, width: float, turn: float, life: float,
		delay: float = 0.0, bend: float = 0.0, brightness: float = 1.0) -> void:
	layers.spawn("slash" if _back.is_empty() else "back_slash", s.at, life, delay, {"color": color, "size": Vector2(length, width),
			"turn": turn, "bend": bend, "power": heat * brightness, "ink": [1.0, 0.0, 1.0][s.style]}.merged(_once).merged(_opening).merged(_back))


## Flecks that suit the style: petals and ink drops, or torn chips.
func _flecks(s: Spec, color: Color, reach: float, amount: float) -> void:
	# Half as many where they pass in front of the one struck.
	amount *= 1.0 if _back.is_empty() else 0.5
	if s.style == Look.Style.DONGHUA:
		var pale: Color = color.lerp(Color(0.85, 1.0, 0.7), 0.5)
		_sparks(s, pale, 0.75 if _once.is_empty() else 0.5, reach * 0.8, lean, 0.8, amount * 0.6,
				{"motes": 1.0, "gravity": 0.35, "thickness": 0.022})
	elif s.style == Look.Style.MANHWA:
		_sparks(s, color.darkened(0.5), 0.5, reach, lean + 0.6, 1.0, amount * 0.5,
				{"motes": 0.0, "gravity": 1.6, "thickness": 0.055, "power": 0.0})


## The upper body to open over: just past the contact, along the blow, unless
## the event says where the target stands.
func _open_over(s: Spec, big: bool) -> void:
	_opening = {}
	_once = {}
	_back = {}
	if not big:
		return
	var along := Vector3(s.direction.x, 0.0, s.direction.z)
	var body: Vector3 = s.at + along.normalized() * 0.32
	if s.target != Vector3.INF:
		body = Vector3(s.target.x, s.at.y, s.target.z)
	_opening = {"hole_low": body + Vector3(0.0, -0.42, 0.0), "hole_high": body + Vector3(0.0, 0.3, 0.0)}


# Sparks in front of a struck body: few and thin, thrown on past him from the
# contact, and a few short ones all round.
func _cone(s: Spec, life: float, reach: float, aim: float, amount: float) -> void:
	var thin: float = [0.032, 0.034, 0.038][s.style] * 0.45
	_sparks(s, s.color, life, reach, aim, 70.0 / 360.0, amount,
			{"share": spark_share * 0.38, "thickness": thin, "gravity": 0.35})
	_sparks(s, s.color, life * 0.5, reach * 0.35, aim, 1.0, amount,
			{"share": spark_share * 0.08, "thickness": thin})


func hit(s: Spec) -> void:
	_open_over(s, false)
	if s.strength >= 0.6:
		_set_back_of(s)
		Rich.heavy(self, s)
		# A puff behind the back foot of one struck on his feet.
		if s.target != Vector3.INF and s.target.y < 0.05:
			_roll(s, s.target + Vector3(s.direction.x, 0.0, s.direction.z).normalized() * 0.3, 2.4, 0.5)
	else:
		Rich.light(self, s)


# The one struck stands in front of what is large.
func _set_back_of(s: Spec) -> void:
	_once = {"once": true}
	_back = Behind.set_back(s, forward)


## Struck by a beam: two thirds of a heavy hit and over in a few ticks, so that
## the body is read again at once.
func pierced(s: Spec) -> void:
	_open_over(s, true)
	Rich.pierced(self, s)
	_sparks(s, s.color, 0.3, 1.25, lean, 0.42, 0.8)
	_cut(s, s.color, 1.9, 0.09, lean, 0.1)
	layers.flare(s.at, s.color, 1.6, 0.14)


## Two beams meeting: a white burst that each one's color leaves from its side.
func clash(s: Spec) -> void:
	_open_over(s, false)
	_flash(s, 2.2, 0.28, s.color.lerp(s.other, 0.5).lerp(Color.WHITE, 0.65), lean)
	var middle: Vector3 = s.at
	for side: Array in [[s.color, lean + PI], [s.other, lean]]:
		s.at = middle + right * 0.4 * cos(side[1])
		_sparks(s, side[0], 0.42, 1.8, side[1], 0.3, 0.8)
		for turn: float in [0.7, -0.7]:
			_cut(s, side[0], 1.9, 0.11, side[1] + turn, 0.2)
	s.at = middle
	layers.flare(middle, Color.WHITE, 2.0, 0.2)


## A blow that was stopped.
func block(s: Spec) -> void:
	_open_over(s, false)
	Rich.block(self, s)


## A Counter Hit, its large shapes behind the one struck like a heavy blow's.
func counter(s: Spec) -> void:
	_open_over(s, false)
	_set_back_of(s)
	Rich.counter(self, s)


func deflect(s: Spec) -> void:
	_open_over(s, false)
	Rich.deflect(self, s)


## A beam leaving: a burst at the source that dwarfs the charge, thrown forward
## and back, and cut across so the first frame is hard.
func muzzle(s: Spec) -> void:
	_back = {}
	# It opens over the one firing a few ticks in, as a heavy hit does.
	_once = {}
	var along := Vector3(s.direction.x, 0.0, s.direction.z).normalized()
	var body: Vector3 = s.at - along * 0.55
	_opening = {"hole_low": body + Vector3(0.0, -0.42, 0.0), "hole_high": body + Vector3(0.0, 0.3, 0.0)}
	_flash(s, 3.1, 0.24, s.color, lean)
	_cut(s, s.color, 3.4, 0.3, lean + PI * 0.5, 0.22)
	_cut(s, s.color, 2.2, 0.16, lean + PI * 0.5 + 0.6, 0.18, 0.02)
	_cut(s, s.color, 2.2, 0.16, lean + PI * 0.5 - 0.6, 0.18, 0.02)
	_ring(s, s.color, 2.4, 0.26, 0.0, 0.1, s.style)
	_ring(s, s.color, 3.6, 0.36, 0.05, 0.05, s.style)
	_sparks(s, s.color, 0.45, 1.9, lean, 0.28, 1.0)
	_sparks(s, s.color, 0.35, 1.2, lean + PI, 0.4, 0.6)
	_flecks(s, s.color, 1.3, 1.0)
	layers.flare(s.at, s.color, 3.4, 0.5)


## The hit that sends someone up: the burst and its sparks drive skyward.
func launch(s: Spec) -> void:
	_open_over(s, false)
	_set_back_of(s)
	Rich.heavy(self, s, PI * 0.5)
	var floor_at := Vector3(s.at.x, 0.0, s.at.z)
	if glare:
		# Small, clean and unlit: a wide brush stroke on the floor counted by itself.
		layers.spawn("ring", floor_at, 0.3, 0.0, {"color": s.color, "size": Vector2.ONE * 2.0,
				"thickness": 0.025, "style": 0, "flat_ground": true, "seed": _next_seed(),
				"power": 0.0, "turn": 0.0, "lift": 0.0, "pale": 0.15}.merged(_once))
	# With reduced flash the feet keep the dim dust of old: without it the burst
	# over them counts once more.
	_dust(floor_at, 2.6, 0.6, glare, FAINT)
	layers.flare(s.at, s.color, 1.4, 0.25)


## A strong blow's dust is dim and small, so that it rolls out after the burst
## without counting as another one.
func _dust(at: Vector3, size: float, life: float, landing: bool = true,
		solid: float = SOLID) -> void:
	if not floor_dust:
		return
	if landing and puffs.is_valid() and StageParts.dust:
		puffs.call(at, _next_seed(), solid if glare else FAINT)
		# As many seeds as the two rings below, so that every later burst keeps
		# its shape with the part on or off.
		_next_seed()
		return
	var dim: bool = not _once.is_empty()
	if dim and not glare:
		size *= CALM
	layers.spawn("ring", at, life, 0.0, {"color": Color(0.42, 0.38, 0.34) if dim else Color(0.55, 0.5, 0.45),
			"size": Vector2.ONE * size, "style": 3, "flat_ground": true, "seed": _next_seed(),
			"power": 0.0, "thickness": 0.1}.merged(_once))
	# A standing bank reads from the side-on camera, where the floor ring is thin.
	var tall: float = size * 0.34
	# Set back along the line of sight, which also sinks it: the camera looks down.
	layers.spawn("ring", at + Vector3(0.0, tall * 0.5 + BEHIND * 0.25, 0.0), life, 0.0, {"color": Color(0.45, 0.4, 0.36) if dim else Color(0.6, 0.54, 0.48),
			"size": Vector2(size * 1.05, tall), "style": 4, "flat_ground": false, "seed": _next_seed(),
			"power": 0.0, "turn": 0.0, "thickness": 0.1, "lift": -BEHIND}.merged(_once))


# The rolling dust of one struck on his feet. one_way drives it on past him.
func _roll(s: Spec, at: Vector3, width: float, life: float, one_way: bool = true) -> void:
	if not floor_dust:
		return
	var away: float = Vector3(s.direction.x, 0.0, s.direction.z).normalized().dot(right) if one_way else 0.0
	Dust.roll(layers, Vector3(at.x, 0.0, at.z), width * dust_size, life, away, _next_seed())


func knockdown(s: Spec) -> void:
	_open_over(s, false)
	_once = {"once": true}
	var at := Vector3(s.at.x, 0.0, s.at.z)
	_dust(at, 2.4, 0.8)
	if glare:
		# Drawn or not, its seed is taken, so that later bursts keep their shape.
		var seed: float = _next_seed()
		# A slam, which has the stage's dust, adds a faint wave of the same color.
		# In a plain knockdown the dust is enough.
		if not floor_dust:
			layers.spawn("ring", at, 0.3, 0.0, {"color": Color(0.55, 0.5, 0.45),
					"size": Vector2.ONE * 2.2, "style": 1, "flat_ground": true, "seed": seed,
					"power": 0.0, "lift": 0.0, "pale": 0.0, "dense": 0.25}.merged(_once))


# The staff running out: a small glint and chips of stone off its end. It stays
# well under what a flash may cover.
func grow(s: Spec) -> void:
	_open_over(s, false)
	_flash(s, 0.45, 0.12, Color(1.0, 0.97, 0.9))
	# A few small angular chips, gone in a fifth of a second.
	layers.spawn("chips", s.at, 12.0 / 60.0, 0.0, {"drive": s.direction, "share": 0.05 * spark_share,
			"color": s.color.darkened(0.25)})


func land(s: Spec) -> void:
	_open_over(s, false)
	# A launched body comes down among the changes its flight already makes: its
	# dust is faint, so as not to be one more.
	_dust(Vector3(s.at.x, 0.0, s.at.z), lerpf(1.3, 2.2, s.strength), 0.45, not s.dash,
			FAINT if s.strength >= 0.5 else SOLID)
