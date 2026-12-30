# The face: neutral, angry in an attack, shouting in a heavy one, in pain when
# hit, dazed on the ground, and blinking. One expression blends into the next.
# A head that brings its own table of expressions has more of them, and shows
# them at more moments; one without keeps the table here.
extends RefCounted

const Rounds := preload("res://sim/rounds.gd")

## Shape values of each expression. A name without L or R at its end moves both
## sides if the model has it in two halves. The two wrinkle values are the skin's,
## also under a head's own table of the same names.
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
## Scenes ask for these by name; without a table of its own a head shows this.
const INSTEAD: Dictionary = {"shock": "pain"}
## A move this damaging, or one that knocks down or launches, is shouted.
const HEAVY_DAMAGE: int = 75
## Moves that mock: landing one draws a grin. Named here, as no move data marks a taunt.
const TAUNTS: Array[String] = ["Scratch", "Scratch Scratch", "Tail Feint"]
## Ticks from one expression to the next, between blinks and of one blink.
const CHANGE: float = 4.0
const BLINK_EVERY: float = 210.0
const BLINK: float = 9.0
## A raised brow pulls the lid with it, about 2 mm: this much more closing per unit
## of BrowUp keeps the eyes of a head with its own table from showing in a blink.
## A head whose lids cross that way gives its own number as face.brow_lift.
const BROW_LIFT: float = 0.35
## For a head with its own table: one blink in each stretch of this many ticks, at
## an uneven time in its own player's half, so that the two never blink together.
const STRETCH: float = 240.0

## What the face shows now, by shape name, and the two wrinkle values.
var now: Dictionary = {}
var frown: float = 0.0
var fold: float = 0.0
## The expression last asked for, and how shut the lids were drawn, 0 to 1.
var showing: String = "neutral"
var lids: float = 0.0
var brow_lift: float = BROW_LIFT
var _time: float = -1.0
var _meshes: Array = []
var _skin: ShaderMaterial
## Ticks by which this fighter's blinks are off from the other's.
var _offset: float = 0.0
## The head's own expressions by name, or {}.
var _table: Dictionary = {}


func _init(meshes: Array = [], skin: ShaderMaterial = null, offset: float = 0.0,
		table: Dictionary = {}) -> void:
	_skin = skin
	_offset = offset
	_table = table
	for mesh: MeshInstance3D in meshes:
		if mesh.mesh != null and mesh.get_blend_shape_count() > 0:
			_meshes.append(mesh)


func has_table() -> bool:
	return not _table.is_empty()


## Which expression suits a state. move is the attack being made, or {}.
static func expression_of(action: String, move: Dictionary, attack_time: float) -> String:
	match action:
		"stagger", "launched", "fall":
			return "pain"
		"lie", "roll", "rise", "spring":
			return "dazed"
		"held", "broke":
			return "pain"
		"blockstun", "throw", "holding", "toss", "deflect":
			return "angry"
	if move.is_empty():
		return "neutral"
	return "shout" if _heavy(move) and _striking(move, attack_time) else "angry"


static func _heavy(move: Dictionary) -> bool:
	return int(move.get("damage", 0)) >= HEAVY_DAMAGE \
			or ["launch", "knockdown", "heavy"].has(String(move.get("on_hit", "")))


static func _striking(move: Dictionary, attack_time: float) -> bool:
	return attack_time >= float(move.start) - 3.0 \
			and attack_time < float(move.start) + float(move.live) + 4.0


## The names that suit player i at a moment, the best first: a head shows the
## first one its table has. rides is true while he sits or stands on his staff.
static func moments(state: Dictionary, i: int, move: Dictionary, attack_time: float,
		rides: bool) -> Array[String]:
	var fighter: Dictionary = state.fighters[i]
	var plain: String = expression_of(fighter.action, move, attack_time)
	if fighter.action == "dazed":
		return ["dazed"]
	if fighter.action in ["guard", "blockstun"]:
		return ["angry"]
	if plain == "pain" or plain == "dazed":
		return [plain]
	if String(state.get("phase", "")) in [Rounds.CLOSING, Rounds.OVER] \
			and int(state.get("winner", -1)) == i and move.is_empty():
		return ["grin", "smirk", plain]
	var out: Array[String] = []
	if rides or String(move.get("name", "")) == "Drawn Breath":
		out.append("serene")
	if TAUNTS.has(String(move.get("name", ""))) and int(fighter.get("hit", 0)) != 0 \
			and String(state.fighters[1 - i].action) in ["stagger", "launched", "fall"]:
		out.append("grin")
	if not move.is_empty() and (int(move.get("energy", 0)) != 0 or int(move.get("ultimate", 0)) != 0) \
			and _striking(move, attack_time):
		out.append("shout")
	out.append(plain)
	return out


## The first of the names this head can show.
func first_of(names: Array[String]) -> String:
	for name: String in names:
		if _table.has(name):
			return name
	return "neutral"


## How shut a blink has the eyes at a time, from 0 to 1.
static func blink(time: float) -> float:
	var into: float = fposmod(time, BLINK_EVERY)
	return maxf(0.0, 1.0 - absf(into - BLINK * 0.5) / (BLINK * 0.4)) if into < BLINK else 0.0


## As blink, at uneven times that depend only on the time: player is 0 or 1.
static func uneven_blink(time: float, player: int) -> float:
	var stretch: int = floori(time / STRETCH)
	var from: float = STRETCH * 0.5 * player \
			+ float(posmod(hash([stretch, player]), int(STRETCH * 0.5 - BLINK * 2.0)))
	var into: float = fposmod(time, STRETCH) - from
	return maxf(0.0, 1.0 - absf(into - BLINK * 0.5) / (BLINK * 0.4)) \
			if into >= 0.0 and into < BLINK else 0.0


## time is in ticks. A name the head's table lacks shows its neutral.
func show(expression: String, time: float) -> void:
	var values: Dictionary
	var folds: Array
	if has_table():
		values = _table.get(expression, _table.get("neutral", {}))
		folds = EXPRESSIONS.get(expression, EXPRESSIONS.neutral)
	else:
		folds = EXPRESSIONS.get(INSTEAD.get(expression, expression), EXPRESSIONS.neutral)
		values = folds[0]
	# Some shapes are more than 1 apart, so a full change takes no limit at all.
	var step: float = INF if _time < 0.0 or time < _time - 1.0 or time - _time >= CHANGE \
			else (maxf(time - _time, 0.0)) / CHANGE
	_time = time
	showing = expression
	for name: String in values:
		now.get_or_add(name, 0.0)
	for name: String in now:
		now[name] = move_toward(now[name], float(values.get(name, 0.0)), step)
	frown = move_toward(frown, float(folds[1]), step)
	fold = move_toward(fold, float(folds[2]), step)
	var shut: float = uneven_blink(time, 1 if _offset > 0.0 else 0) if has_table() \
			else blink(time + _offset)
	_apply(shapes(shut))
	if _skin != null:
		_skin.set_shader_parameter("wrinkle_frown", frown)
		_skin.set_shader_parameter("wrinkle_fold", fold)


## The shape values with a blink over them, each eye by itself: a blink only
## closes an eye further, and as it does squinting and widening give way, so that
## the lids never cross. With no blink the expression is as its table has it.
func shapes(shut: float) -> Dictionary:
	var out: Dictionary = now.duplicate()
	# The head's own blink may move more than the lids, over a resting face.
	# Each of them is written when no blink is on too, so that it goes back.
	var row: Dictionary = _table.get("blink", {})
	for name: String in row:
		if not name.begins_with("Blink"):
			var value: float = out.get_or_add(name, 0.0)
			if showing == "neutral" and shut > 0.0:
				out[name] = maxf(value, float(row[name]) * shut)
	lids = 1.0
	for side: String in (["L", "R"] if has_table() else [""]):
		var closed: float = float(out.get("Blink" + side, out.get("Blink", 0.0)))
		var both: float = maxf(closed, shut)
		lids = minf(lids, both)
		# Only the shape closes further: lids, and what gives way, go by the lid.
		var brow: float = float(out.get("BrowUp" + side, out.get("BrowUp", 0.0))) if has_table() else 0.0
		out["Blink" + side] = both + brow_lift * maxf(brow, 0.0) * shut
		var wide: float = float(out.get("Wide" + side, out.get("Wide", 0.0)))
		var squint: float = float(out.get("Squint" + side, out.get("Squint", 0.0)))
		if has_table():
			# A row is left as it is until the blink passes its lid, and from there
			# gives way bit by bit.
			var live: float = maxf(shut - closed, 0.0) / (1.0 - closed) if closed < 1.0 else 0.0
			out["Wide" + side] = wide * (1.0 - live)
			out["Squint" + side] = squint * (1.0 - live)
		else:
			out["Wide" + side] = wide * (1.0 - both)
			out["Squint" + side] = minf(squint * (1.0 - shut), (1.0 - both) * 4.0)
	return out


func _apply(values: Dictionary) -> void:
	for mesh: MeshInstance3D in _meshes:
		for name: String in values:
			for full: String in [name, name + "L", name + "R"]:
				var index: int = mesh.find_blend_shape_by_name(full)
				if index >= 0:
					mesh.set_blend_shape_value(index, values[name])
