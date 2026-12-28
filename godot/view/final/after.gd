# What the view remembers of an offer: the rules forget it as the match closes,
# but the picture must still show what came of it. After a stroke the beaten one
# lies and the winner stands at ease; after one let pass the beaten one goes down
# as daze.gd has it.
extends RefCounted

const Scene := preload("res://view/final/final_scene.gd")
const Looks := preload("res://view/final/looks.gd")
const Daze := preload("res://view/final/daze.gd")
const Rounds := preload("res://sim/rounds.gd")
const Reactions := preload("res://sim/reactions.gd")
const Units := preload("res://view/units.gd")
const ModelFighter := preload("res://view/model/model_fighter.gd")

const OFFERED: String = "offered"
const STRUCK: String = "struck"
const FELL: String = "fell"

## "", or one of the three above.
var became: String = ""
var winner: int = -1
## The tick on which the offer or its scene was over, or -1.
var ended: int = -1
var _tick: int = 0


## Once for each drawn frame, before the bodies are posed.
func see(state: Dictionary) -> void:
	if int(state.tick) < _tick or state.phase == Rounds.OPENING:
		became = ""
		winner = -1
		ended = -1
	_tick = state.tick
	if Scene.playing(state):
		became = STRUCK
		winner = Scene.striker(state)
		ended = -1
	elif became != STRUCK and state.phase == Rounds.FINISH and int(state.final_left) > 0:
		became = OFFERED
		winner = state.final_by
		ended = -1
	elif became != "" and ended < 0:
		became = FELL if became == OFFERED else became
		ended = state.tick


## The fighter as it is to be drawn.
func shown(fighter: Dictionary, i: int) -> Dictionary:
	if ended < 0 or i == winner:
		return fighter
	var action: String = ""
	if became == STRUCK and fighter.action in [Reactions.FALL, Reactions.DAZED]:
		action = Reactions.LIE
	elif became == FELL and fighter.action in [Reactions.FALL, Reactions.LIE]:
		action = Reactions.DAZED
	if action == "":
		return fighter
	var out: Dictionary = fighter.duplicate()
	out.action = action
	# Which way a body turns over follows its speed: hold it to one.
	out.vx = 0
	out.vz = 0
	return out


## Lays this offer's pose over the walking shape, if it has one for this fighter.
## model is the fighter's finished model, or null.
func pose(shape: Dictionary, state: Dictionary, rules: Dictionary, i: int, blend: float,
		model: ModelFighter) -> void:
	var fighter: Dictionary = state.fighters[i]
	var height: float = float(rules.fighters[fighter.who].height) / Units.METER
	if fighter.action == Reactions.DAZED and became == OFFERED:
		shape.over = Daze.swaying(state, rules, i, height)
	elif ended >= 0 and became == FELL and i != winner:
		shape.over = Daze.falling(int(state.tick) - ended + blend, rules, height)
	elif ended >= 0 and became == STRUCK and i == winner:
		# Without a model the scabbard is where one would hang it.
		var mouth := Vector3(0.14, height * 0.53, -0.17)
		var along := Vector3(0.85, 0.45, 0.0).normalized()
		if model != null and model.weapon != null:
			var found: Array[Vector3] = model.sheath_mouth()
			mouth = found[0]
			along = found[1]
		var calm: Dictionary = Looks.of(state, rules, winner).scene.at_ease(height, mouth, along)
		# A stand-in has no scabbard: its blade is taken as put away. A model's
		# reach goes by the length, so it keeps its own.
		if model == null and not calm.has("monkey"):
			calm.length = 0.01
		shape.clear()
		shape.over = calm


## Which way this fighter is drawn facing, once it is over.
func yaw(state: Dictionary, rules: Dictionary, i: int, facing: float) -> float:
	if not at_ease(i):
		return facing
	return Looks.of(state, rules, winner).scene.ease_yaw(state, rules, winner, facing)


## Whether this fighter is to be left out: sent out of the arena by the scene.
func gone(state: Dictionary, rules: Dictionary, i: int) -> bool:
	return became == STRUCK and ended >= 0 and i != winner \
			and Looks.of(state, rules, winner).scene.GONE


func at_ease(i: int) -> bool:
	return became == STRUCK and ended >= 0 and i == winner


func clear() -> void:
	became = ""
	winner = -1
	ended = -1
	_tick = 0
