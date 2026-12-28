# The sounds of the Final Stroke's scene, each at the tick of the scene it starts
# on, and the fall of an offer let pass, which no event tells of. Silent without
# files, as every sound is.
extends RefCounted

const Scene := preload("res://view/final/final_scene.gd")
const Daze := preload("res://view/final/daze.gd")
const Rounds := preload("res://sim/rounds.gd")
const Reactions := preload("res://sim/reactions.gd")
const Units := preload("res://view/units.gd")

const LINE: Array = [[4, "last_line_breath"], [Scene.CUT_FROM, "last_line_cut"],
		[Scene.TEAR, "last_line_tear"], [Scene.INK, "last_line_ink"],
		[Scene.SHEATHE, "last_line_sheathe"], [Scene.CLICK, "last_line_click"]]

## What the last state asked to be heard: [name, tick, place].
var cues: Array = []
var _scene: int = -1
var _left: int = 0
## The fighter seen dazed, until its fall has been heard, or -1, and the tick it
## was let go.
var _dazed: int = -1
var _fell: int = -1


## Call once for each tick. Returns the names to cut off and fills cues.
func stops(state: Dictionary, rules: Dictionary) -> Array[String]:
	cues = []
	var cut: Array[String] = []
	var playing: bool = Scene.playing(state)
	if playing or state.phase == Rounds.OPENING:
		# A body struck down in the scene is down already: no thud afterwards.
		_dazed = -1
		_fell = -1
	for i: int in 2:
		var fighter: Dictionary = state.fighters[i]
		if not playing and fighter.action == Reactions.DAZED:
			_dazed = i
			_fell = -1
		elif _dazed == i:
			_fell = int(state.tick) if _fell < 0 else _fell
			if int(state.tick) - _fell >= int(Daze.LANDS):
				cues.append(["knockdown", state.tick, Units.point(fighter.x, 0, fighter.z)])
				_dazed = -1
	if not playing:
		# Ended with much of it left: it was skipped.
		if _scene >= 0 and _left > 1:
			for entry: Array in LINE:
				cut.append(entry[1])
		_scene = -1
		return cut
	var now: int = int(rules.fighters[state.fighters[Scene.striker(state)].who].final_ticks) \
			- int(state.scene_left)
	for entry: Array in LINE:
		if int(entry[0]) > _scene and int(entry[0]) <= now:
			cues.append([entry[1], state.tick, Vector3.ZERO])
	_scene = now
	_left = state.scene_left
	return cut


func clear() -> void:
	cues = []
	_scene = -1
	_dazed = -1
	_fell = -1
