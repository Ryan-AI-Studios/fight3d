# Draws each fighter's projectile and beam as looks.gd has them: those with their
# own node by it, the rest as energy_show.gd does.
extends "res://view/energy/energy_show.gd"

const Looks := preload("res://view/energy/looks.gd")

## Per fighter: its own node, or null.
var _own: Array[Node3D] = [null, null]


func draw(state: Dictionary, rules: Dictionary, view: Node3D, heat: float) -> void:
	beams.calm = heat < 1.0
	for i: int in 2:
		var script: Variant = Looks.of(int(state.fighters[i].who), rules).get("thrown")
		# What another fighter's node had drawn goes with it.
		if _own[i] != null and _own[i].get_script() != script:
			_own[i].clear()
			remove_child(_own[i])
			_own[i].queue_free()
			_own[i] = null
		if script == null:
			_beam(i, state, rules, view, heat)
			_slash(i, state, rules, view, heat)
			continue
		if _own[i] == null:
			_own[i] = (script as GDScript).new()
			add_child(_own[i])
		_own[i].draw(i, state, rules, view, heat, self)


func clear() -> void:
	super()
	for node: Node3D in _own:
		if node != null:
			node.clear()
