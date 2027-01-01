# A hit built of parts that follow one another: glint, torn burst, puff of dust,
# sparks in jets, embers and a broken ring, with the burst's light on both.
extends RefCounted

const Spec := preload("res://view/effects/spec.gd")
const Look := preload("res://view/effects/look.gd")
const Behind := preload("res://view/effects/behind.gd")

## The floor light of a heavy blow. A Counter Hit keeps the stronger one.
const HEAVY_LIGHT: float = 2.4
const COUNTER_LIGHT: float = 3.4

const TICK: float = 1.0 / 60.0
## Meters across the small star that marks the spot, and how much larger it is
## where it is all there is of the burst.
const STAR: float = 0.38
const ALONE: float = 1.2
## How fast it cools toward the fighter's color.
const COOL: float = 0.5
## Dust knocked out of Itsuki's coat, and the paler stone dust of Shihou.
const GREY_DUST := Color(0.56, 0.51, 0.46)
const STONE_DUST := Color(0.72, 0.69, 0.63)


## A light hit: a small uneven star, a puff and a few thin sparks.
static func light(hits: RefCounted, s: Spec) -> void:
	var seed: float = hits._next_seed()
	var curl: float = 1.0 if s.style == Look.Style.DONGHUA else 0.0
	# The star opens on the contact, white and then thinning, so that a face is
	# readable again by the fifth tick.
	if hits.glare:
		_shape(hits, "rich", s, 2, Vector2.ONE * 0.42, 3.0 * TICK, 0.0, seed, seed, 0.0, 0.0)
	_shape(hits, "rich", s, 0, Vector2.ONE * STAR * ALONE, 9.0 * TICK, 0.0, hits.lean + seed, seed, curl,
			0.0, {"cool": COOL, "clean": 1.0, "core": 5.0 / 9.0})
	_puff(hits, s, 1.05, _late(seed) * TICK, 16.0 * TICK, 2 + int(seed * 7.0) % 2, 0.08)
	_jets(hits, s, hits.lean, 0.16, 0.8, 10.0 * TICK, _late(seed * 7.3) * TICK, 0.18, 3.0)
	_flare(hits, s, 1.1, 8.0 * TICK)


## A heavy hit, a launch and, with up set, one that drives skyward.
static func heavy(hits: RefCounted, s: Spec, up: float = INF, size: float = 1.0,
		floor_light: float = HEAVY_LIGHT) -> void:
	var seed: float = hits._next_seed()
	var curl: float = 1.0 if s.style == Look.Style.DONGHUA else 0.0
	var rises: bool = up != INF
	var along: float = up if rises else hits.lean
	var scale: float = (1.0 if hits.glare else hits.CALM) * size
	# Cut off behind the struck body, so that he reads against it.
	var set_back: Dictionary = Behind.set_back(s, hits.forward)
	if hits.glare:
		_shape(hits, "rich", s, 2, Vector2.ONE * 0.5, 3.0 * TICK, 0.0, seed, seed, 0.0, 0.0)
	# In reduced flash a second heavy blow in one flight comes among the changes
	# of the first and of the flight: sparks and chips only, with no large shape,
	# no dust and no light, or it is one more.
	var second: bool = s.again and not hits.glare
	if not second:
		# The large shapes stand behind him with their middle on the contact as the
		# camera sees it; this small one in front shows the spot.
		# Gone by the second tick: longer, it lay on a face beside the burst, and
		# his copy close counted it once more on a countered Mountain Fall.
		_shape(hits, "rich", s, 0, Vector2.ONE * STAR, 2.0 * TICK, 0.0, hits.lean + seed, seed + 4.0, curl,
				0.0, {"cool": COOL, "clean": 1.0, "core": 1.0})
		# Smaller with reduced flash: at the calm size alone, its glow tipped one more
		# change over on a countered Monkey Leap.
		var calm: float = hits.CALM if hits.reduced else 1.0
		_shape(hits, "back_rich", s, 4, Vector2.ONE * 3.0 * scale * calm, 12.0 * TICK, 0.0, 0.0, seed, 0.0, 0.0,
				set_back)
		_shape(hits, "back_rich", s, 1, Vector2(2.2, 1.8) * scale, 13.0 * TICK, TICK, along, seed + 1.0, curl,
				0.72, set_back.merged({"power": hits.heat * 0.3}))
	# The ring is kept for the hardest blows.
	if hits.glare and (rises or s.strength >= 0.85):
		_shape(hits, "back_rich", s, 3, Vector2.ONE * 2.6, 13.0 * TICK, 2.0 * TICK, along, seed + 2.0, 0.0, 0.0,
				set_back)
	var down: bool = not rises and s.direction.y < -0.3
	if second:
		pass
	elif rises:
		# A little after the burst: with it, Skyhook at its edge counted once more.
		_puff(hits, s, 1.45 * scale, (5.0 + _late(seed)) * TICK, 24.0 * TICK, 3, 0.55, -0.35,
				Vector2(0.15, 1.0))
	else:
		# Stretched along the blow with gaps in it, and low after a downward cut.
		# Longer, it counted as one flash more after a second blow in a flight.
		var way := Vector2(cos(hits.lean), 0.04 if down else maxf(sin(hits.lean) * 0.5, 0.0) + 0.12)
		_puff(hits, s, 1.5 * scale, (2.0 + _late(seed)) * TICK, 18.0 * TICK, 4, 0.55, -0.35, way,
				1.0, 0.4 if down else 0.1)
	# Fine curved sparks in three to five jets, out along the blow and never
	# down across the legs of the one struck.
	var out: float = along if rises else atan2(maxf(sin(along), 0.4), cos(along))
	var jets: float = 3.0 + float(int(seed * 11.0) % 3)
	# Gone by the eleventh tick: longer, they and the torn burst going out under
	# them counted as one flash more, twice over with his copy close.
	_jets(hits, s, out, 0.62 if down else 0.9, 2.5 * scale, 11.0 * TICK, _late(seed * 7.3) * TICK, 0.22,
			jets, 0.8 if rises else 1.8, set_back)
	if down:
		# A chop also throws two jets down and on along its cut.
		var cut: float = atan2(-0.75, 0.66 if cos(along) >= 0.0 else -0.66)
		_jets(hits, s, cut, 0.3, 2.2 * scale, 14.0 * TICK, TICK, 0.09, 2.0, 0.8, set_back)
	if rises:
		# A few long thin streaks straight up with the body.
		_jets(hits, s, up, 0.1, 2.6 * scale, 14.0 * TICK, TICK, 0.07, 7.0, 0.1, set_back)
	_embers(hits, s, along, scale)
	_chips(hits, s)
	_flare(hits, s, floor_light, 11.0 * TICK)


## Struck by a beam: the soft halo and torn burst of a heavy hit, behind the one
## struck and soon gone.
static func pierced(hits: RefCounted, s: Spec) -> void:
	var seed: float = hits._next_seed()
	var set_back: Dictionary = Behind.set_back(s, hits.forward)
	_shape(hits, "back_rich", s, 4, Vector2.ONE * 2.8, 8.0 * TICK, 0.0, 0.0, seed, 0.0, 0.0, set_back)
	_shape(hits, "back_rich", s, 1, Vector2(2.4, 2.1), 7.0 * TICK, 0.0, hits.lean, seed + 1.0,
			1.0 if s.style == Look.Style.DONGHUA else 0.0, 0.5, set_back)


## Counter Hit: the heavy burst at the blow's own size, so that a countered tap
## is still a tap, told apart by two pale cuts crossed through it in an X on screen, whichever way
## the blow goes: upright and level they read as a lens flare.
static func counter(hits: RefCounted, s: Spec) -> void:
	var scale: float = lerpf(0.6, 1.1, s.strength)
	heavy(hits, s, INF, scale, COUNTER_LIGHT)
	var pale: Color = s.color.lerp(Color.WHITE, 0.6)
	var size: Vector2 = Vector2(2.0, 0.4) * scale * (1.0 if hits.glare else hits.CALM)
	var set_back: Dictionary = Behind.set_back(s, hits.forward)
	var seed: float = hits._next_seed()
	_shape(hits, "back_rich", s, 6, size, 14.0 * TICK, 0.0, 0.75, seed, 0.0, 0.0,
			set_back.merged({"color": pale}))
	if hits.glare:
		_shape(hits, "back_rich", s, 6, size, 14.0 * TICK, 0.0, -0.75, seed + 3.0, 0.0, 0.0,
				set_back.merged({"color": pale}))


## A blow that was stopped: it goes back the way it came, flat and dull. Two
## curved cuts stand against it, with a narrow torn flash and sparks. No puff.
static func block(hits: RefCounted, s: Spec) -> void:
	var seed: float = hits._next_seed()
	var back: float = hits.lean + PI
	s.color = s.color.lerp(Color(0.55, 0.6, 0.7), 0.6)
	hits._cut(s, s.color, 0.95, 0.17, back + PI * 0.5, 0.24, 0.0, 0.55, 0.25)
	hits._cut(s, s.color, 0.7, 0.1, back + PI * 0.5, 0.2, 0.03, 0.8, 0.25)
	_shape(hits, "rich", s, 0, Vector2(0.3, 0.8), 8.0 * TICK, 0.0, back, seed, 0.0, 0.45,
			{"white": 0.0})
	_jets(hits, s, back, 0.22, 0.9, 11.0 * TICK, 0.0, 0.14, 3.0)
	_flare(hits, s, 0.6, 6.0 * TICK)


## Gold, round and exact: unlike any hit, so a Deflect reads at a glance.
static func deflect(hits: RefCounted, s: Spec) -> void:
	var seed: float = hits._next_seed()
	s.color = Look.DEFLECT_GOLD
	if hits.glare:
		_shape(hits, "rich", s, 2, Vector2.ONE * 0.9, 6.0 * TICK, 0.0, seed, seed, 0.0, 0.0)
	# One torn ring, gone before the opening is played.
	_shape(hits, "rich", s, 5, Vector2.ONE * 1.85, 11.0 * TICK, 0.0, hits.lean, seed, 0.0, 0.0)
	hits._cut(s, s.color, 1.85, 0.17, 0.0, 10.0 * TICK)
	hits._cut(s, s.color, 1.35, 0.17, PI * 0.5, 10.0 * TICK)
	hits._cut(s, s.color, 0.75, 0.09, PI * 0.25, 8.0 * TICK)
	hits._cut(s, s.color, 0.75, 0.09, -PI * 0.25, 8.0 * TICK)
	_jets(hits, s, 0.0, 0.6, 1.4, 18.0 * TICK, 0.0, 1.0, 8.0, 0.2)
	_embers(hits, s, PI * 0.5, 1.0)
	_flare(hits, s, 1.4, 10.0 * TICK)


# Small parts start up to two ticks apart, by the event's own seed.
static func _late(seed: float) -> float:
	return float(int(fposmod(seed, 1.0) * 3.0))


# Stones off the floor under one who stands on it.
static func _chips(hits: RefCounted, s: Spec) -> void:
	if s.target == Vector3.INF or s.target.y >= 0.05:
		return
	var along := Vector3(s.direction.x, 0.0, s.direction.z).normalized()
	hits.layers.spawn("chips", s.target + along * 0.2, 36.0 * TICK, 2.0 * TICK,
			{"drive": along, "share": 0.1 * hits.spark_share})


static func _shape(hits: RefCounted, pool: String, s: Spec, kind: int, size: Vector2, life: float,
		delay: float, turn: float, seed: float, curl: float, dark: float, extra: Dictionary = {},
		at: Vector3 = Vector3.INF) -> void:
	hits.layers.spawn(pool, s.at if at == Vector3.INF else at, life, delay, {"color": s.color,
			"size": size, "turn": turn, "seed": seed, "kind": kind, "curl": curl, "dark": dark,
			"power": hits.heat, "white": 1.0 if hits.glare else 0.0}.merged(extra, true))


# away is the way on screen the dust goes; left out, the far side of the blow.
static func _puff(hits: RefCounted, s: Spec, width: float, delay: float, life: float, clumps: int,
		lit: float, lift: float = 0.12, away: Vector2 = Vector2.ZERO, stretch: float = 0.0,
		drop: float = 0.0) -> void:
	var along := Vector3(s.direction.x, 0.0, s.direction.z).normalized()
	if away == Vector2.ZERO:
		away = Vector2(cos(hits.lean), sin(hits.lean) * 0.5 + 0.12)
	hits.layers.spawn("puff", s.at + along * 0.32 + Vector3.UP * (0.04 - drop), life, delay, {
			"color": STONE_DUST if s.stone else GREY_DUST, "glow": s.color,
			"size": Vector2.ONE * width * 1.5 * hits.dust_size, "away": away.normalized(),
			"seed": hits._next_seed(), "lit": lit * hits.heat, "clumps": clumps, "lift": lift,
			"drift": 0.18, "stretch": stretch})


# Thin curved sparks in clumps, of very uneven length. behind, when given, puts
# them past the one struck.
static func _jets(hits: RefCounted, s: Spec, aim: float, amount: float, reach: float, life: float,
		delay: float, spread: float, jets: float, gravity: float = 1.0, behind: Dictionary = {}) -> void:
	hits.layers.spawn("strands" if behind.is_empty() else "back_strands", s.at, life, delay, {
			"color": s.color, "reach": reach, "aim": aim, "spread": spread,
			"share": hits.spark_share * amount, "power": hits.heat, "jets": jets, "gravity": gravity,
			"curve": 1.3 if s.style == Look.Style.DONGHUA else 0.85, "thickness": 0.013,
			"white": 1.0 if hits.glare else 0.0}.merged(behind))


static func _embers(hits: RefCounted, s: Spec, aim: float, scale: float) -> void:
	hits.layers.spawn("sparks", s.at, 36.0 * TICK, 9.0 * TICK, {"color": s.color, "reach": 0.95 * scale,
			"aim": aim, "spread": 0.6, "fraction": 1.0, "share": hits.spark_share * 0.28,
			"power": hits.heat, "weight": 1.0, "gravity": 0.25, "motes": 0.0, "thickness": 0.01,
			"embers": 1.0})


static func _flare(hits: RefCounted, s: Spec, energy: float, life: float) -> void:
	# None in reduced flash: the shape on the body carries the blow.
	if not hits.glare:
		return
	# Well off the body: at point-blank it left a round bright patch on the chest.
	hits.layers.flare(s.at - hits.forward * 0.9 + Vector3.UP * 0.45, s.color.lerp(Color.WHITE, 0.25), energy, life)
