# Lights whichever Ultimate's scene is playing, by looks.gd. It is itself the
# show of ultimate_show.gd, and holds the others beside it.
extends "res://view/energy/ultimate_show.gd"

const Looks := preload("res://view/energy/looks.gd")

## Script to node.
var _others: Dictionary = {}


func _init() -> void:
	super()
	for look: Dictionary in Looks.TABLE.values():
		if look.show != Looks.UltimateShow:
			_others[look.show] = (look.show as GDScript).new()
			add_child(_others[look.show])


func draw(state: Dictionary, rules: Dictionary, blend: float, effects: Effects) -> void:
	var look: Dictionary = Looks.playing(state, rules)
	var own: Variant = look.get("show")
	for script: GDScript in _others:
		if script == own:
			_others[script].draw(state, rules, blend, effects)
		else:
			_others[script].stop(effects)
	# Itsuki's show also ends itself once no scene plays.
	if own == Looks.UltimateShow or Scene.striker(state) < 0:
		super.draw(state, rules, blend, effects)
	elif _playing:
		# Only its own: clear() would take the other show's picture with it.
		super.clear()


func clear() -> void:
	super()
	for script: GDScript in _others:
		_others[script].clear()
