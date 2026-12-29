# The stone copy: standing as it was left, then striking with the move it took up.
# With the fighter's finished art it is that model in stone, see stone_copy.gd;
# without, the stand-in in grey with jade in its cracks. It is posed from the
# state alone, so a rewound match draws it again without remembering.
extends Node3D

const Bodies := preload("res://view/bodies.gd")
const Shapes := preload("res://view/shapes.gd")
const Units := preload("res://view/units.gd")
const Attacks := preload("res://sim/attacks.gd")
const Arena := preload("res://view/effects/arena_mood.gd")
const AttackPose := preload("res://view/attack_pose.gd")
const StoneCopy := preload("res://view/monkey/stone_copy.gd")
const StoneRubble := preload("res://view/monkey/stone_rubble.gd")
const ModelFighter := preload("res://view/model/model_fighter.gd")
const Art := preload("res://view/model/art.gd")
const ViewMoves := preload("res://view/view_moves.gd")

const STONE := Color(0.36, 0.38, 0.37)
const JADE := Color(0.2, 0.85, 0.6)
## Ticks in which a finished copy rises from the pose he left it in, and in which
## a strike that comes early takes over.
const RISE: float = 18.0
const INTO_STRIKE: float = 4.0
## Ticks in which the body breaks away as its rubble takes its place.
const BREAK: float = 4.0
## Where the cracks are, up the trunk: [height, how far to a side, lean].
const CRACKS: Array = [[0.5, 0.05, 0.5], [0.58, -0.04, -0.7], [0.68, 0.02, 1.1]]

## Per fighter: its copy's body, built when first needed.
var _copies: Array[Node3D] = [null, null]
## And its finished model, or null where the fighter has none.
var _models: Array[StoneCopy] = [null, null]
## The state's tick as each finished copy was last seen to go, or -1.
var _gone: Array[int] = [-1, -1]
var _rubble: Array[StoneRubble] = [null, null]
var _warming: bool = false


## into is how far past the state's own tick the picture is, as the bodies take it,
## and models are the fighters' finished ones, null where they have none.
func draw(state: Dictionary, rules: Dictionary, into: float, models: Array) -> void:
	if _warming:
		return
	for i: int in 2:
		var fighter: Dictionary = state.fighters[i]
		if int(fighter.echo) == 0:
			if _copies[i] != null:
				_copies[i].visible = false
				_crumble(i, state, into)
			continue
		_gone[i] = -1
		if _rubble[i] != null:
			_rubble[i].visible = false
		if _copies[i] == null:
			_copies[i] = _make(rules, i)
			if models[i] != null:
				_models[i] = _finish(rules, i)
		var body: Node3D = _copies[i]
		if not body.visible and _models[i] != null:
			_models[i].appear(models[i])
		body.visible = true
		body.position = Units.point(fighter.echo_x, 0, fighter.echo_z)
		body.rotation.y = -Units.radians(fighter.echo_facing)
		var striking: bool = int(fighter.echo_tick) > 0
		var shown: Dictionary = fighter.duplicate()
		shown.merge({"action": Attacks.ACTION if striking else "idle",
				"attack": fighter.echo_move if striking else "", "attack_tick": fighter.echo_tick,
				"long": fighter.echo_long, "perch": 0, "off_perch": 0, "y": 0,
				"facing": fighter.echo_facing, "x": fighter.echo_x, "z": fighter.echo_z}, true)
		var time: float = float(fighter.echo_tick) + into if striking else 1.0
		var other: Dictionary = state.fighters[1 - i]
		var chest: Vector3 = Units.point(other.x, other.y, other.z) + Vector3.UP \
				* AttackPose.CHEST * float(rules.fighters[1 - i].height) / Units.METER
		chest = body.transform.affine_inverse() * chest
		body.call("pose", shown, rules, time, time, {"chest": chest})
		if _models[i] != null:
			var model: StoneCopy = _models[i]
			model.visible = true
			model.transform = body.transform
			model.crumble(0.0)
			var move: Dictionary = Attacks.move_of(shown, rules) if striking else {}
			model.follow(body.call("joints"), shown,
					{} if move.is_empty() else ViewMoves.for_body(move), time, chest)
			var risen: float = (float(int(fighter.echo) - 1) + into) / RISE
			if striking:
				risen = maxf(risen, (float(fighter.echo_tick) + into) / INTO_STRIKE)
			model.rise(risen)


## Builds the finished copy and its rubble of each who can cast it, and puts them
## at a place for the picture to draw, so that neither is first built in a fight.
## put_away() takes them down again.
func make_ready(rules: Dictionary, models: Array, at: Vector3) -> void:
	_warming = true
	for i: int in 2:
		if models[i] == null or not (rules.fighters[i] as Dictionary).has("stone_echo"):
			continue
		if _copies[i] == null:
			_copies[i] = _make(rules, i)
			_models[i] = _finish(rules, i)
		var model: StoneCopy = _models[i]
		if model == null:
			continue
		model.position = at * Vector3(1.0, 0.0, 1.0)
		model.appear(models[i])
		model.rise(1.0)
		model.visible = true
		if _rubble[i] == null:
			_rubble[i] = StoneRubble.new()
			add_child(_rubble[i])
		_rubble[i].take(model.pieces(), model.global_position)
		_rubble[i].at(StoneRubble.TICKS * 0.5)
		_rubble[i].visible = true


func put_away() -> void:
	for i: int in 2:
		if _models[i] != null:
			_models[i].visible = false
		if _rubble[i] != null:
			_rubble[i].visible = false
	_warming = false


func _make(rules: Dictionary, i: int) -> Node3D:
	var height: float = float(rules.fighters[i].height) / Units.METER
	var body: Node3D = Bodies.make(rules.fighters[i].name, height, i)
	add_child(body)
	body.visible = false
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


# The stone breaks and falls where it stood. For looks only: a state taken back to
# before it went puts the copy up again.
func _crumble(i: int, state: Dictionary, into: float) -> void:
	var model: StoneCopy = _models[i]
	if model == null:
		return
	if _gone[i] < 0:
		if not model.visible:
			return
		_gone[i] = state.tick
		if _rubble[i] == null:
			_rubble[i] = StoneRubble.new()
			add_child(_rubble[i])
		_rubble[i].take(model.pieces(), model.global_position)
	# into is below 0: the tick drawn lies before the newest one.
	var age: float = maxf(float(int(state.tick) - _gone[i]) + into, 0.0)
	if age >= StoneRubble.TICKS or int(state.tick) < _gone[i]:
		model.visible = false
		_rubble[i].visible = false
		_gone[i] = -1
		return
	_rubble[i].visible = true
	_rubble[i].at(age)
	model.visible = age < BREAK
	if model.visible:
		model.crumble(age / BREAK)


# The fighter's model in stone, with the stand-in under it left to pose unseen.
func _finish(rules: Dictionary, i: int) -> StoneCopy:
	var art: Dictionary = Art.manifest(String(rules.fighters[i].name).to_lower())
	if art.is_empty() or not (art.weapon as Dictionary).has("held_left"):
		return null
	for shape: Node in _copies[i].find_children("*", "GeometryInstance3D", true, false):
		(shape as GeometryInstance3D).visible = false
	var model := StoneCopy.new()
	add_child(model)
	var mirrored: bool = rules.fighters[i].name == rules.fighters[1 - i].name
	var line: Color = StoneCopy.BONE_LINE if mirrored and i == 1 else StoneCopy.JADE_LINE
	model.build(art, float(rules.fighters[i].height) / Units.METER, i, line)
	return model
