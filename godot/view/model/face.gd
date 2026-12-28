# The face: neutral, angry in an attack, shouting in a heavy one, in pain when
# hit, dazed on the ground, and blinking. One expression blends into the next.
extends RefCounted

## Shape values of each expression. A name without L or R at its end moves both
## sides if the model has it in two halves. The two wrinkle values are the skin's.
const EXPRESSIONS: Dictionary = {
	"neutral": [{}, 0.0, 0.0],
	"angry": [{"BrowDown": 0.75, "BrowPinch": 0.9, "Squint": 0.35, "Sneer": 0.5, "JawOpen": 0.16,
			"LipUp": 0.25, "LipDown": 0.35, "Corner": -0.35}, 0.85, 0.45],
	"shout": [{"BrowDown": 0.85, "BrowPinch": 1.0, "Squint": 0.45, "Sneer": 0.9, "JawOpen": 1.0,
			"LipUp": 0.7, "LipDown": 0.75, "Stretch": -0.35}, 1.0, 0.85],
	"pain": [{"BrowDown": 0.85, "BrowPinch": 1.0, "Blink": 0.8, "Squint": 0.75, "Sneer": 1.0,
			"JawOpen": 0.05, "LipUp": 0.95, "LipDown": 0.8, "Stretch": 0.9}, 1.0, 1.0],
	"dazed": [{"BrowUp": 0.3, "Blink": 0.34, "JawOpen": 0.35, "LipUp": 0.1, "Stretch": -0.4}, 0.0, 0.0],
}
## A move this damaging, or one that knocks down or launches, is shouted.
const HEAVY_DAMAGE: int = 75
## Ticks from one expression to the next, between blinks and of one blink.
const CHANGE: float = 4.0
const BLINK_EVERY: float = 210.0
const BLINK: float = 9.0

## What the face shows now, by shape name, and the two wrinkle values.
var now: Dictionary = {}
var frown: float = 0.0
var fold: float = 0.0
var _time: float = -1.0
var _meshes: Array = []
var _skin: ShaderMaterial
## Ticks by which this fighter's blinks are off from the other's.
var _offset: float = 0.0


func _init(meshes: Array = [], skin: ShaderMaterial = null, offset: float = 0.0) -> void:
	_skin = skin
	_offset = offset
	for mesh: MeshInstance3D in meshes:
		if mesh.mesh != null and mesh.get_blend_shape_count() > 0:
			_meshes.append(mesh)


## Which expression suits a state. move is the attack being made, or {}.
static func expression_of(action: String, move: Dictionary, attack_time: float) -> String:
	match action:
		"stagger", "launched", "fall":
			return "pain"
		"lie", "roll", "rise":
			return "dazed"
		"held", "broke":
			return "pain"
		"blockstun", "throw", "holding", "toss", "deflect":
			return "angry"
	if move.is_empty():
		return "neutral"
	var heavy: bool = int(move.get("damage", 0)) >= HEAVY_DAMAGE \
			or ["launch", "knockdown"].has(String(move.get("on_hit", "")))
	var striking: bool = attack_time >= float(move.start) - 3.0 \
			and attack_time < float(move.start) + float(move.live) + 4.0
	return "shout" if heavy and striking else "angry"


## How shut a blink has the eyes at a time, from 0 to 1.
static func blink(time: float) -> float:
	var into: float = fposmod(time, BLINK_EVERY)
	return maxf(0.0, 1.0 - absf(into - BLINK * 0.5) / (BLINK * 0.4)) if into < BLINK else 0.0


## time is in ticks.
func show(expression: String, time: float) -> void:
	var wanted: Array = EXPRESSIONS[expression]
	var values: Dictionary = wanted[0]
	# Some shapes are more than 1 apart, so a full change takes no limit at all.
	var step: float = INF if _time < 0.0 or time < _time - 1.0 or time - _time >= CHANGE \
			else (maxf(time - _time, 0.0)) / CHANGE
	_time = time
	for name: String in values:
		now.get_or_add(name, 0.0)
	for name: String in now:
		now[name] = move_toward(now[name], float(values.get(name, 0.0)), step)
	frown = move_toward(frown, float(wanted[1]), step)
	fold = move_toward(fold, float(wanted[2]), step)
	_apply(shapes(blink(time + _offset)))
	if _skin != null:
		_skin.set_shader_parameter("wrinkle_frown", frown)
		_skin.set_shader_parameter("wrinkle_fold", fold)


## The shape values with a blink over them: the lids never cross, so squinting and
## widening give way as the eyes shut.
func shapes(shut: float) -> Dictionary:
	var out: Dictionary = now.duplicate()
	var lids: float = maxf(float(out.get("Blink", 0.0)), shut)
	out["Blink"] = lids
	out["Wide"] = float(out.get("Wide", 0.0)) * (1.0 - lids)
	out["Squint"] = minf(float(out.get("Squint", 0.0)) * (1.0 - shut), (1.0 - lids) * 4.0)
	return out


func _apply(values: Dictionary) -> void:
	for mesh: MeshInstance3D in _meshes:
		for name: String in values:
			for full: String in [name, name + "L", name + "R"]:
				var index: int = mesh.find_blend_shape_by_name(full)
				if index >= 0:
					mesh.set_blend_shape_value(index, values[name])
