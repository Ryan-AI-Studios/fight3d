# A finished model follows its stand-in, and a fighter without art keeps the
# stand-in. The skeleton here is made up: no art is needed. The real models in a
# match are not checked by verify: run the measure_*.gd scripts with the art.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Strike := preload("res://tests/strike_kit.gd")
const SwordElbowChecks := preload("res://tests/sword_elbow_checks.gd")
const Art := preload("res://view/model/art.gd")
const Rig := preload("res://view/model/rig.gd")
const Wrist := preload("res://view/model/wrist.gd")
const Arena := preload("res://view/effects/arena_mood.gd")
const Face := preload("res://view/model/face.gd")
const Team := preload("res://view/model/team.gd")
const Retarget := preload("res://view/model/retarget.gd")
const Reach := preload("res://view/model/reach.gd")
const StandIn := preload("res://view/stand_in.gd")
const Cloth := preload("res://view/model/cloth.gd")
const SwordElbow := preload("res://view/model/sword_elbow.gd")
const TurnPlan := preload("res://view/model/turn_plan.gd")
const Units := preload("res://view/units.gd")

## The ticks either side of the first live one where a swing may turn as it likes,
## and the least turn a tick that is seen as shaking, in degrees.
const SWING: int = 3
const SHAKE: float = 4.0
## Bone, parent, where it rests: front +z, the left side +x.
const BONES: Array = [
	["Hips", "", 0.0, 0.96, 0.0], ["Spine", "Hips", 0.0, 1.07, 0.0], ["Chest", "Spine", 0.0, 1.19, 0.0],
	["UpperChest", "Chest", 0.0, 1.31, 0.0], ["Neck", "UpperChest", 0.0, 1.48, 0.0],
	["Head", "Neck", 0.0, 1.58, 0.0], ["Shoulder", "UpperChest", 0.03, 1.43, 0.0],
	["UpperArm", "Shoulder", 0.16, 1.43, 0.0], ["LowerArm", "UpperArm", 0.26, 1.2, -0.01],
	["Hand", "LowerArm", 0.35, 0.98, 0.02], ["Weapon", "Hand", 0.34, 0.91, 0.03],
	["UpperLeg", "Hips", 0.09, 0.91, 0.0], ["LowerLeg", "UpperLeg", 0.13, 0.5, 0.01],
	["Foot", "LowerLeg", 0.17, 0.08, -0.02], ["Toes", "Foot", 0.17, 0.02, 0.1],
	["Ponytail1", "Head", 0.0, 1.72, -0.08], ["Ponytail2", "Ponytail1", 0.0, 1.58, -0.1],
	["Ponytail3", "Ponytail2", 0.0, 1.44, -0.11],
	["HakamaFront1", "UpperLeg", 0.1, 0.91, 0.08], ["HakamaFront2", "HakamaFront1", 0.11, 0.68, 0.09],
	["HakamaFront3", "HakamaFront2", 0.13, 0.45, 0.09],
]


func run(t: Check) -> void:
	_turns(t)
	t.ok(Art.manifest("nobody").is_empty(), "a fighter without art keeps its stand-in")
	var strike := Strike.new()
	var height: float = 1.75
	var stand := StandIn.new()
	stand.build(height, Color.WHITE)
	# A skeleton only works out its bones once it is in the tree.
	var tree := Engine.get_main_loop() as SceneTree
	await tree.process_frame
	var made: Skeleton3D = _skeleton()
	tree.root.add_child(made)
	var rig := Rig.new(made, 1.0)
	# The hilt crosses the palm, as in a real grip.
	var model := Retarget.new(rig, height, Basis(Vector3.RIGHT, -PI * 0.5), {})
	stand.pose(strike.k.fighter(0), strike.k.rules, 0.0, 0.0)
	var joints: Dictionary = stand.joints()
	model.apply(joints, 0.0)
	var sword: Transform3D = joints.sword
	t.ok((model.grip as Vector3).distance_to(sword.origin) < 0.03, "the main hand is on the sword")
	t.ok((model.point as Vector3).distance_to(sword.origin + sword.basis.x.normalized()
			* float(joints.tip)) < 0.08, "the point is by the stand-in's")
	t.ok(not model.off_hand.free and model.off_hand.gap < 0.02, "in guard the other hand holds the hilt")
	for i: int in 2:
		var side: String = "Left" if i == 0 else "Right"
		var ankle: Vector3 = rig.at(side + "Foot")
		t.ok(absf((ankle.y - 0.08) - ((joints.ankles[i] as Vector3).y - 0.031)) < 0.03,
				side + " sole is where the stand-in's is")
		var line: Vector3 = (ankle + rig.at(side + "UpperLeg")) * 0.5
		t.ok(rig.at(side + "LowerLeg").x > line.x, side + " knee bends forward")
		t.ok((rig.at(side + "Foot").z < 0.0) == (i == 0), side + " is on the stand-in's " + side)
	_gentle(t, rig)
	model.apply(joints, 0.0)
	var loose_hands: int = 0
	var hovering: int = 0
	var jumps: int = 0
	var strayed: int = 0
	var time: float = 0.0
	for name: String in strike.moves:
		strike.begin(name, 16000)
		for tick: int in int(strike.moves[name].total):
			strike.k.hold(0, 0)
			var fighter: Dictionary = strike.k.fighter(0)
			stand.pose(fighter, strike.k.rules, float(fighter.action_tick), float(fighter.attack_tick))
			time += 1.0
			model.state("attack", float(fighter.action_tick), strike.moves[name], time, float(fighter.attack_tick))
			var was := Vector2(model.wrist.roll, model.wrist.swing)
			var leant: Vector3 = model.wrist.lean
			var on: int = int(fighter.attack_tick)
			model.apply(stand.joints(), -100.0)
			if tick > 0 and (absf(wrapf(model.wrist.roll - was.x, -180.0, 180.0)) > Wrist.PER_TICK + 0.1
					or absf(model.wrist.swing - was.y) > Wrist.PER_TICK + 0.1):
				jumps += 1
			if leant.distance_to(model.wrist.lean) > deg_to_rad(Wrist.LEAN_TICK) + 0.001 and tick > 0:
				jumps += 1
			var move: Dictionary = strike.moves[name]
			if on >= int(move.start) and on < int(move.start) + int(move.live) \
					and not move.get("close", "") in ["elbow", "knee"] \
					and (model.wrist.lean != Vector3.ZERO or model.wrist.pull != Vector3.ZERO):
				strayed += 1
			loose_hands += 1 if model.off_hand.free else 0
			hovering += 1 if not model.off_hand.free and model.off_hand.gap > 0.02 else 0
		t.ok(rig.at("Head").is_finite() and rig.at("RightHand").is_finite(), name + " gives a pose")
	t.ok(jumps == 0, "the sword hand, elbow and blade never turn suddenly")
	t.ok(strayed == 0, "on live ticks the sword is exactly where the move asks")
	# The blade's line and the point are asked for; only the hand and elbow give way.
	stand.pose(strike.k.fighter(0), strike.k.rules, 0.0, 0.0)
	strike.k.reset()
	stand.pose(strike.k.fighter(0), strike.k.rules, 0.0, 0.0)
	model.reset()
	model.apply(stand.joints(), 0.0)
	t.ok(Wrist.bend(rig) <= 70.0, "the wrist in guard is one a wrist can bend to")
	t.ok(loose_hands > 0 and hovering == 0, "the other hand is on the hilt or clearly free")
	strike.k.reset()
	for tick: int in 8:
		time += 1.0
		model.state("stagger", float(tick), {}, time)
		stand.pose(strike.k.fighter(0), strike.k.rules, 0.0, 0.0)
		model.apply(stand.joints(), -100.0)
	t.ok(model.off_hand.free, "a fighter who is hit lets go with one hand")
	SwordElbowChecks.arms(t, strike, stand, model, rig)
	SwordElbowChecks.turns(t, strike)
	_kneel(t, strike, stand, model, rig)
	_face(t)
	_team(t)
	_fill(t)
	_hair(t, made)
	stand.free()
	rig.skeleton.free()


# Root Splitter drops him on to his back knee. Hips that went lower than the
# knee can once folded it the other way, the knee up behind him.
func _kneel(t: Check, strike: Strike, stand: StandIn, model: Retarget, rig: Rig) -> void:
	var move: Dictionary = strike.moves["Root Splitter"]
	strike.begin("Root Splitter", 16000)
	model.reset()
	var behind: int = 0
	var heel: float = 0.0
	for tick: int in int(move.total):
		strike.k.hold(0, 0)
		var fighter: Dictionary = strike.k.fighter(0)
		stand.pose(fighter, strike.k.rules, float(fighter.action_tick), float(fighter.attack_tick))
		model.state("attack", float(fighter.action_tick), move, float(tick), float(fighter.attack_tick))
		model.apply(stand.joints(), 0.0)
		behind += 1 if rig.at("RightLowerLeg").x < rig.at("RightFoot").x else 0
		heel = maxf(heel, rig.at("RightFoot").y - rig.rest("RightFoot").y)
	t.ok(behind == 0, "a kneeling knee stays in front of its foot")
	t.ok(heel > 0.04, "its heel comes up, standing on the toes: %.3f" % heel)


# Gentle, the chest does not jump round as the hand comes just out of reach.
func _gentle(t: Check, rig: Rig) -> void:
	var shoulder: Vector3 = rig.at("RightUpperArm")
	var out: Vector3 = Vector3(-1.0, 0.2, -0.3).normalized() * (Reach.arm(rig, "Right") * 0.985 + 0.002)
	var turns: Array[float] = []
	for gentle: float in [0.0, 1.0]:
		var lean: Basis = Reach.lean(rig, shoulder + out, gentle)
		turns.append(lean.get_rotation_quaternion().angle_to(Quaternion.IDENTITY))
	t.ok(turns[0] > 0.3 and turns[1] < 0.02,
			"a hand just out of reach: %.2f at once, %.2f gently" % [turns[0], turns[1]])


# Outside the swing itself the sword hand never goes to a turn and straight back:
# two answers equally easy, taken in turn, shake the whole body through a hold.
func _turns(t: Check) -> void:
	var back: Array[String] = []
	for name: String in TurnPlan.TURNS:
		var rows: Array = TurnPlan.TURNS[name][1]
		var held: Array = []
		for i: int in range(0, rows.size(), TurnPlan.WIDE):
			held.append(Quaternion(rows[i + 1], rows[i + 2], rows[i + 3], rows[i + 4]).normalized())
		for i: int in range(1, held.size() - 1):
			var tick: int = rows[i * TurnPlan.WIDE]
			var first: float = rad_to_deg((held[i - 1] as Quaternion).angle_to(held[i]))
			var next: float = rad_to_deg((held[i] as Quaternion).angle_to(held[i + 1]))
			var apart: float = rad_to_deg((held[i - 1] as Quaternion).angle_to(held[i + 1]))
			if absi(tick) > SWING and minf(first, next) > SHAKE and apart < 0.4 * maxf(first, next):
				back.append("%s %d" % [name, tick])
	t.ok(back.is_empty(), "no sword hand turns back and forth: %s" % ", ".join(back))


func _face(t: Check) -> void:
	var cut: Dictionary = {"start": 10, "live": 3, "damage": 50, "on_hit": "stagger"}
	t.equal(Face.expression_of("guard", {}, 0.0), "neutral", "a calm face in guard")
	t.equal(Face.expression_of("stagger", {}, 0.0), "pain", "pain when hit")
	t.equal(Face.expression_of("attack", cut, 11.0), "angry", "angry in an attack")
	cut.on_hit = "knockdown"
	t.equal(Face.expression_of("attack", cut, 11.0), "shout", "a shout in a heavy one")
	t.equal(Face.expression_of("held", {}, 0.0), "pain", "pain when held")
	t.equal(Face.expression_of("holding", {}, 0.0), "angry", "angry when holding")
	var face := Face.new()
	face.show("angry", 100.0)
	face.show("pain", 100.4)
	t.ok(face.frown > 0.85 and face.frown < 1.0, "one expression blends into the next")
	var shut: Dictionary = face.shapes(1.0)
	t.ok(shut.Blink == 1.0 and shut.Squint == 0.0, "the lids never cross")
	t.ok(Face.blink(Face.BLINK * 0.5) == 1.0 and Face.blink(Face.BLINK_EVERY * 0.5) == 0.0,
			"the eyes shut now and then")


# Two copies of one model are told apart by their player's color and cloth.
func _team(t: Check) -> void:
	var cloth := ShaderMaterial.new()
	var second := ShaderMaterial.new()
	var lines: Array[Array] = Team.dress({"Cloth": cloth}, Color.BLUE, 0, false)
	Team.dress({"Cloth": second}, Color.CYAN, 1, true)
	t.equal(cloth.get_shader_parameter("team_color"), Color.BLUE, "the player's color is set")
	t.ok(cloth.get_shader_parameter("cloth_tint_amount") == 0.0
			and second.get_shader_parameter("cloth_tint_amount") > 0.5, "the second wears lighter cloth")
	t.ok(cloth.next_pass == null, "no outline in normal play")
	Team.outline(lines, true)
	var mask := cloth.next_pass as ShaderMaterial
	t.ok(mask.shader.code.contains("compare_always, 1;")
			and (mask.next_pass as ShaderMaterial).shader.code.contains("compare_not_equal, 1;"),
			"each outline keeps outside its own fighter only")


# Whoever stands with their back to the sun is lit more from the camera's side.
func _fill(t: Check) -> void:
	var arena := Arena.new()
	arena.build()
	var sun_way: Vector3 = -arena.sun.basis.z
	var along := Vector3(sun_way.x, 0.0, sun_way.z).normalized()
	arena.face(Transform3D.IDENTITY.looking_at(along))
	var with_sun: float = arena.fill.light_energy
	arena.face(Transform3D.IDENTITY.looking_at(-along))
	t.ok(arena.fill.light_energy > with_sun + 0.5, "the fill is strong where the sun is behind them")
	t.ok(arena.fill.light_cull_mask == 1 << (Arena.MODEL_LAYER - 1), "and lights finished models only")
	arena.free()


# Hair swings for looks only: it must hang, keep its length and never fly off.
func _hair(t: Check, skeleton: Skeleton3D) -> void:
	skeleton.reset_bone_poses()
	var cloth := Cloth.new(skeleton)
	t.equal(cloth.chains.size(), 3, "the swinging bones are found")
	var chain: Cloth.Chain = cloth.chains.filter(func(c: Cloth.Chain) -> bool: return c.side == 0)[0]
	var highest: float = -1.0
	for frame: int in 120:
		skeleton.position.x = sin(frame * 0.2) * 0.3
		cloth.update(1.0 / 60.0 if frame % 40 != 39 else 2.0, 0.0)
		for k: int in range(1, chain.seg.size()):
			highest = maxf(highest, (chain.points[k + 1] - chain.points[k]).normalized().y)
	t.ok(highest <= -Cloth.DROOP + 0.02, "hair never stands out level")
	t.ok(chain.points[-1].distance_to(chain.points[0]) <= 0.14 + 0.14 + 0.13 + 0.001,
			"it keeps its length through a long frame")
	t.ok(chain.points[-1].y < chain.points[0].y and chain.points[-1].y > 0.0, "it hangs")
	# A raised knee, swung about: the front hem still hangs under it.
	var thigh: int = skeleton.find_bone("LeftUpperLeg")
	skeleton.set_bone_pose_rotation(thigh, Quaternion(Vector3.RIGHT, -1.4))
	var front: Cloth.Chain = cloth.chains.filter(func(c: Cloth.Chain) -> bool: return c.side > 0)[0]
	var over: int = 0
	for frame: int in 90:
		skeleton.position.z = sin(frame * 0.3) * 0.3
		cloth.update(1.0 / 60.0, -1.0)
		var knee: Vector3 = skeleton.global_transform * skeleton.get_bone_global_pose(front.knee).origin
		over += 1 if frame > 10 and front.points[-1].y > knee.y else 0
	t.equal(over, 0, "the front hem never flies above the knee")
	skeleton.position = Vector3.ZERO
	skeleton.reset_bone_poses()
	# Thrown head over heels.
	skeleton.set_bone_pose_rotation(skeleton.find_bone("Hips"), Quaternion(Vector3.RIGHT, PI))
	for frame: int in 90:
		cloth.update(1.0 / 60.0, -1.0)
	t.ok(front.points[-1].y < front.points[0].y, "upside down, a trouser leg falls with its weight")
	skeleton.reset_bone_poses()
	skeleton.position.x = 20.0
	cloth.update(1.0 / 60.0, 0.0)
	t.ok(absf(chain.points[-1].x - 20.0) < 0.2, "put somewhere else, it starts again there")
	skeleton.position = Vector3.ZERO


static func _skeleton() -> Skeleton3D:
	var skeleton := Skeleton3D.new()
	var rests: Dictionary = {}
	for side: String in ["", "Left", "Right"]:
		for bone: Array in BONES:
			var paired: bool = ["Shoulder", "UpperArm", "LowerArm", "Hand", "Weapon", "UpperLeg",
					"LowerLeg", "Foot", "Toes",
					"HakamaFront1", "HakamaFront2", "HakamaFront3"].has(bone[0])
			if paired == (side == ""):
				continue
			var name: String = side + bone[0] if bone[0] != "Weapon" else "Weapon" + side.left(1)
			var parent: String = bone[1]
			if parent != "" and not rests.has(parent):
				parent = side + parent
			var at := Vector3(bone[2] * (-1.0 if side == "Right" else 1.0), bone[3], bone[4])
			var index: int = skeleton.add_bone(name)
			var above: Vector3 = Vector3.ZERO
			if parent != "":
				skeleton.set_bone_parent(index, skeleton.find_bone(parent))
				above = rests[parent]
			skeleton.set_bone_rest(index, Transform3D(Basis.IDENTITY, at - above))
			skeleton.set_bone_pose_position(index, at - above)
			rests[name] = at
	return skeleton
