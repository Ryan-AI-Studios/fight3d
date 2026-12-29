# The stone copy, as a stand-in in grey stone with jade in its cracks: standing
# as it was left, then striking with the move it took up. Drawn from the state
# alone, so a rewound match draws it again without remembering.
extends Node3D

const Bodies := preload("res://view/bodies.gd")
const Shapes := preload("res://view/shapes.gd")
const Units := preload("res://view/units.gd")
const Attacks := preload("res://sim/attacks.gd")
const Arena := preload("res://view/effects/arena_mood.gd")
const AttackPose := preload("res://view/attack_pose.gd")

const STONE := Color(0.36, 0.38, 0.37)
const JADE := Color(0.2, 0.85, 0.6)
## Ticks before the first live one at which a held wind-up waits.
const WIND_UP: int = 6
## Where the cracks are, up the trunk: [height, how far to a side, lean].
const CRACKS: Array = [[0.5, 0.05, 0.5], [0.58, -0.04, -0.7], [0.68, 0.02, 1.1]]

## Per fighter: its copy's body, built when first needed.
var _copies: Array[Node3D] = [null, null]


## into is how far past the state's own tick the picture is, as the bodies take it.
func draw(state: Dictionary, rules: Dictionary, into: float) -> void:
	for i: int in 2:
		var fighter: Dictionary = state.fighters[i]
		if int(fighter.echo) == 0:
			if _copies[i] != null:
				_copies[i].visible = false
			continue
		if _copies[i] == null:
			_copies[i] = _make(rules, i)
		var body: Node3D = _copies[i]
		body.visible = true
		body.position = Units.point(fighter.echo_x, 0, fighter.echo_z)
		body.rotation.y = -Units.radians(fighter.echo_facing)
		var striking: bool = int(fighter.echo_tick) > 0
		var shown: Dictionary = fighter.duplicate()
		shown.merge({"action": Attacks.ACTION if striking else "idle",
				"attack": fighter.echo_move if striking else "", "attack_tick": fighter.echo_tick,
				"long": 0, "perch": 0, "off_perch": 0, "y": 0,
				"facing": fighter.echo_facing, "x": fighter.echo_x, "z": fighter.echo_z}, true)
		var time: float = 1.0
		if striking:
			var tick: int = fighter.echo_tick
			# His strike was drawn out: the copy holds the wind-up for as long.
			var move: Dictionary = rules.fighters[i].moves[fighter.echo_move]
			var more: int = int(move.long.start) - int(move.start) \
					if int(fighter.echo_long) != 0 else 0
			var hold: int = maxi(int(move.start) - WIND_UP, 1)
			var shown_tick: int = tick if tick <= hold else maxi(hold, tick - more)
			time = float(shown_tick) + (into if more == 0 or tick <= hold or tick - more > hold else 0.0)
			shown.attack_tick = shown_tick
		var other: Dictionary = state.fighters[1 - i]
		var chest: Vector3 = Units.point(other.x, other.y, other.z) + Vector3.UP \
				* AttackPose.CHEST * float(rules.fighters[1 - i].height) / Units.METER
		body.call("pose", shown, rules, time, time, {"chest": body.transform.affine_inverse() * chest})


func _make(rules: Dictionary, i: int) -> Node3D:
	var height: float = float(rules.fighters[i].height) / Units.METER
	var body: Node3D = Bodies.make(rules.fighters[i].name, height, i)
	add_child(body)
	var stone: Material = Shapes.material(STONE)
	for shape: Node in body.find_children("*", "GeometryInstance3D", true, false):
		(shape as GeometryInstance3D).material_override = stone
	var jade: Material = Shapes.material(JADE, 0.6)
	for crack: Array in CRACKS:
		var line: MeshInstance3D = Shapes.box(body, Vector3(0.012, height * 0.11, 0.012), jade,
				Vector3(height * 0.09, height * float(crack[0]), height * float(crack[1])))
		line.rotation.x = crack[2]
	for shape: Node in body.find_children("*", "GeometryInstance3D", true, false):
		(shape as GeometryInstance3D).set_layer_mask_value(Arena.MODEL_LAYER, true)
	return body
