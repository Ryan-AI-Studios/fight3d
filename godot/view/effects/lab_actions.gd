# Sends the lab's fighters through each effect, as the match view would send
# events from the simulation.
extends RefCounted

const Look := preload("res://view/effects/look.gd")
const Effects := preload("res://view/effects/effects.gd")
const LabFighter := preload("res://view/effects/lab_fighter.gd")

const EVERYTHING: Array[String] = ["swing", "light", "heavy", "block", "counter", "deflect", "launch",
		"knockdown", "land", "charge", "projectile", "beam", "aura", "ultimate"]
const ULTIMATE_SECONDS: float = 1.6
const WORST_AURA: float = 1.3
const CHARGE_SECONDS: float = 0.8

var styles: Array[int] = [0, 1]
var _effects: Effects
var _fighters: Array[LabFighter]
var _swinging := PackedFloat32Array([-1.0, -1.0])
var _sent: Array[bool] = [false, false]
var _ultimate_left: float = 0.0
var _charge_left: float = 0.0
var _pile_up: float = 0.0
var _heavy_in: float = 0.0
var _aura_on: Array[bool] = [false, false]
## Seconds left of an aura that ends by itself.
var _aura_left := PackedFloat32Array([0.0, 0.0])


func _init(effects: Effects, fighters: Array[LabFighter]) -> void:
	_effects = effects
	_fighters = fighters


func event(kind: String, at: Vector3, direction: Vector3, strength: float, who: int = 0,
		extra: Dictionary = {}) -> void:
	var values: Dictionary = {"kind": kind, "position": at, "direction": direction, "strength": strength,
			"style": styles[who], "color": Look.SIGNATURES[styles[who]], "who": who}
	values.merge(extra, true)
	_effects.play(values)


func swing(who: int, level: bool = false) -> void:
	_fighters[who].sweep = level
	_swinging[who] = 0.0
	_sent[who] = false


func run(action: String) -> void:
	var contact := Vector3(0.68, 1.2, 0.2)
	var along := Vector3(1.0, -0.15, 0.0)
	var chest := Vector3(-0.75, 1.2, 0.0)
	match action:
		"swing":
			swing(0)
		"sweep":
			swing(0, true)
		"light":
			event("hit", contact, along, 0.3)
		"heavy":
			event("hit", contact, along, 0.95)
		"block":
			event("block", contact, along, 0.5)
		"counter":
			event("counter", contact, along, 0.9)
		"deflect":
			event("deflect", Vector3(0.15, 1.35, 0.2), along, 0.7)
		"launch":
			event("launch", contact + Vector3(0.1, -0.1, 0.0), Vector3(0.5, 1.0, 0.0), 0.9)
		"knockdown":
			event("knockdown", Vector3(1.0, 0.0, 0.0), along, 0.9)
		"land":
			event("land", Vector3(1.0, 0.0, 0.0), along, 0.5)
		"charge":
			event("charge", Vector3(-0.35, 1.2, 0.2), Vector3.RIGHT, 0.6, 0, {"duration": CHARGE_SECONDS})
			_charge_left = CHARGE_SECONDS
		"projectile":
			event("projectile", Vector3(-0.3, 1.2, 0.2), Vector3.RIGHT, 0.6, 0, {"speed": 3.2, "duration": 0.9})
		"beam":
			_charge_left = 0.0
			event("beam", Vector3(-0.4, 1.2, 0.2), Vector3.RIGHT, 0.7, 0, {"length": 1.75, "duration": 0.6})
		"long_beam":
			_charge_left = 0.0
			event("beam", Vector3(-0.4, 1.2, 0.2), Vector3.RIGHT, 0.7, 0, {"length": 12.0, "duration": 10.0 / 60.0})
		"aura":
			_aura_on[0] = not _aura_on[0]
			_aura_left[0] = 0.0
			event("aura_start" if _aura_on[0] else "aura_end", _fighters[0].position, along, 1.0)
		"ultimate":
			_ultimate_left = ULTIMATE_SECONDS
			event("ultimate_start", chest, along, 1.0)
		"worst":
			_charge_left = 0.0
			# Both auras and the beam first. The beam charges before it fires, and
			# the swings and the heavy hit are timed to land while it is widest.
			for who: int in 2:
				_aura_on[who] = false
				_aura_left[who] = WORST_AURA
				event("aura_start", _fighters[who].position, along, 1.0, who, {"duration": WORST_AURA})
			event("beam", Vector3(-0.4, 1.2, 0.2), Vector3.RIGHT, 1.0, 0, {"length": 12.0, "duration": 0.7})
			_pile_up = 0.33
			_heavy_in = 0.0
	_light_up()


## Each fighter glows as much as the brightest thing still running on them.
func _light_up() -> void:
	for who: int in 2:
		var level: float = 0.25
		if _aura_on[who] or _aura_left[who] > 0.0:
			level = 0.8
		if who == 0 and (_charge_left > 0.0 or _ultimate_left > 0.0):
			level = 1.0
		_fighters[who].set_energy(level)


func advance(delta: float) -> void:
	for who: int in 2:
		if _aura_left[who] > 0.0:
			_aura_left[who] -= delta
			if _aura_left[who] <= 0.0:
				_light_up()
	if _charge_left > 0.0:
		_charge_left -= delta
		if _charge_left <= 0.0:
			_light_up()
	if _pile_up > 0.0:
		_pile_up -= delta
		if _pile_up <= 0.0:
			swing(0)
			swing(1)
			_heavy_in = LabFighter.WINDUP + 0.03
	if _heavy_in > 0.0:
		_heavy_in -= delta
		if _heavy_in <= 0.0:
			event("hit", Vector3(0.68, 1.2, 0.2), Vector3(1.0, -0.15, 0.0), 1.0)
	for who: int in 2:
		if _swinging[who] >= 0.0:
			_swinging[who] += delta
			if not _sent[who] and _swinging[who] >= LabFighter.WINDUP:
				_sent[who] = true
				event("swing", _fighters[who].position + Vector3.UP * 1.2,
						Vector3.RIGHT if who == 0 else Vector3.LEFT, 0.8, who, {"duration": LabFighter.LIVE})
			if _swinging[who] > LabFighter.WINDUP + LabFighter.LIVE + LabFighter.RECOVER:
				_swinging[who] = -1.0
		_fighters[who].pose(_swinging[who])
	if _ultimate_left > 0.0:
		_ultimate_left -= delta
		if _ultimate_left <= 0.0:
			event("ultimate_end", Vector3.ZERO, Vector3.RIGHT, 1.0)
			_light_up()


func reset() -> void:
	_swinging.fill(-1.0)
	_ultimate_left = 0.0
	_charge_left = 0.0
	_pile_up = 0.0
	_heavy_in = 0.0
	_aura_on = [false, false]
	_aura_left.fill(0.0)
	_light_up()
	for fighter: LabFighter in _fighters:
		fighter.pose(-1.0)
