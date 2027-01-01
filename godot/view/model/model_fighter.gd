# A finished fighter's model, posed after its stand-in.
extends Node3D

const Art := preload("res://view/model/art.gd")
const Rig := preload("res://view/model/rig.gd")
const Retarget := preload("res://view/model/retarget.gd")
const Weapon := preload("res://view/model/weapon.gd")
const Team := preload("res://view/model/team.gd")
const Arena := preload("res://view/effects/arena_mood.gd")
const Helpers := preload("res://view/model/helpers.gd")
const Scabbard := preload("res://view/model/scabbard.gd")
const Cloth := preload("res://view/model/cloth.gd")
const Face := preload("res://view/model/face.gd")
const Gaze := preload("res://view/model/gaze.gd")
const StaffPose := preload("res://view/monkey/model_staff.gd")
const LieRest := preload("res://view/model/lie_rest.gd")
const Tail := preload("res://view/monkey/model_tail.gd")
const Sash := preload("res://view/monkey/model_sash.gd")
const Noto := preload("res://view/model/noto.gd")
const StrikeRoll := preload("res://view/model/strike_roll.gd")
const Dressing := preload("res://view/model/dressing.gd")
const BounceLayer := preload("res://view/model/bounce_layer.gd")

var rig: Rig
var retarget: Retarget
## The sword, or null for a fighter whose weapon is a staff.
var weapon: Weapon
var staff: MeshInstance3D
var tail: Tail
var bouncing: BounceLayer
var _joints: Dictionary = {}
var skeleton: Skeleton3D
var cloth: Cloth
var face: Face
## An expression to show in place of what the state calls for, or "".
var face_wanted: String = ""
## The names that suit this moment, for a head with its own table.
var moments: Array[String] = []
var _gaze: Gaze
## Toppled onto its side by a scene, and at rest there.
var toppled: bool = false
## The shiver on top of where this model stands, in the world: see view/shiver.gd.
var shaken := Transform3D.IDENTITY
var fell: Dictionary = {} ## how he went down: see view/fall_record.gd
var _lie: LieRest
var _lit: Array[ShaderMaterial] = []
## How bright painted jade is left at an empty bar.
const EMPTY_JADE: float = 0.04
## The staff fighter's skin and staff, whose jade follows his bar.
var _jade: Array[ShaderMaterial] = []
var _sheath: MeshInstance3D
var _size: float = 1.0
var _outlines: Array[Array] = []
var _turns: Dictionary = {}


## number is the player, from 0; tinted gives the second of two alike a lighter cloth.
func build(art: Dictionary, height: float, color: Color, number: int = 0,
		tinted: bool = false) -> void:
	var materials: Dictionary = Art.materials(art)
	_outlines = Team.dress(materials, color, number, tinted)
	# The cloth, then the sword; null where a model has no such material.
	_lit.assign([materials.get("Cloth"), materials.get("Weapon")])
	_jade.assign([materials.get("Fur"), materials.get("HeadFur"), materials.get("Staff")].filter(
			func(paint: Variant) -> bool: return paint != null))
	_size = height / float(art.height)
	_turns = art.get("scabbard", {}).get("turns_yxz", {})
	# What this fighter's art asks for over the game's own settings.
	for name: String in art.get("look", {}):
		Art.tune(materials[name], art.look[name])
	for name: String in art.get("mirror", {}) if tinted else {}:
		Art.tune(materials[name], art.mirror[name])
	var holder := Node3D.new()
	holder.transform = Transform3D(Rig.QUARTER.scaled(Vector3.ONE * _size), Vector3.ZERO)
	add_child(holder)
	for part: Dictionary in art.parts:
		var scene: Node3D = (load(art.folder + part.file) as PackedScene).instantiate()
		var found: Skeleton3D = scene.find_children("*", "Skeleton3D", true, false)[0]
		var meshes: Array = found.find_children("*", "MeshInstance3D", true, false)
		for mesh: MeshInstance3D in meshes:
			Dressing.paint(mesh, materials)
			mesh.visible = not (part.get("hide", []) as Array).has(String(mesh.name))
			var how: Dictionary = art.get("meshes", {}).get(String(mesh.name), {})
			if not how.get("shadow", true):
				mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if not (how.get("line", true) and how.get("shadow", true)):
				Team.copies(_outlines, mesh, not how.get("line", true), [_lit, _jade])
		if skeleton == null:
			skeleton = found
			holder.add_child(scene)
		else:
			for mesh: MeshInstance3D in meshes:
				Dressing.move(mesh, found, skeleton)
			scene.free()
	cloth = Cloth.new(skeleton)
	face = Face.new(skeleton.find_children("*", "MeshInstance3D", true, false),
			materials.get("Skin"), 97.0 * number, art.get("face", {}).get("table", {}))
	face.brow_lift = art.get("face", {}).get("brow_lift", Face.BROW_LIFT)
	# Only a head with its own table has eyes that move.
	if face.has_table():
		_gaze = Gaze.new()
		_gaze.fit(art, skeleton)
	cloth.limit(art.get("hair", {}))
	rig = Rig.new(skeleton, _size)
	bouncing = BounceLayer.new(rig)
	var fingers: Dictionary = {}
	for bone: String in art.fingers:
		var q: Array = art.fingers[bone]
		fingers[bone] = Quaternion(q[0], q[1], q[2], q[3])
	var held: Dictionary = art.weapon
	if held.has("held_left"):
		retarget = StaffPose.new(rig, height, Art.basis(held.held), fingers, Art.basis(held.held_left))
		staff = MeshInstance3D.new()
		staff.mesh = _mesh_of(art, held.file)
		staff.material_override = materials.Staff
		staff.extra_cull_margin = held.get("cull_margin", 0.0)
		add_child(staff)
	else:
		retarget = Retarget.new(rig, height, Art.basis(held.held), fingers)
		retarget.mind_elbows()
		weapon = Weapon.new()
		weapon.mesh = _mesh_of(art, held.file)
		weapon.material_override = materials.Weapon
		add_child(weapon)
	if art.has("scabbard"):
		var at := BoneAttachment3D.new()
		at.bone_name = "Scabbard"
		skeleton.add_child(at)
		var sheath := MeshInstance3D.new()
		sheath.mesh = _mesh_of(art, art.scabbard.file)
		sheath.material_override = materials.Weapon
		sheath.basis = Art.basis(art.scabbard.held)
		at.add_child(sheath)
		_sheath = sheath
	if skeleton.find_bone("Tail1") >= 0:
		tail = Tail.new(rig, number)
	retarget.arms.rise = deg_to_rad(float(art.get("shoulder_rise", 0.0)))
	if art.has("lie"):
		_lie = LieRest.new(art.lie)
	_light(self)


## Takes the stand-in's last pose. Set this node where the stand-in is first.
## move is the attack being made, or {}.
func follow(joints: Dictionary, fighter: Dictionary, move: Dictionary, time: float,
		attack_time: float, chest: Vector3 = Vector3.INF) -> void:
	retarget.wrist.plan.attack = "" if move.is_empty() else String(fighter.attack)
	retarget.state(fighter.action, float(fighter.action_tick), move, time, attack_time, chest)
	retarget.set("resting", toppled)
	# The staff fighter's hand, at the moment of a light blow.
	retarget.set("caught", fighter.action == "stagger" and fighter.get("reeled_by", "") == "" \
			and int(fighter.get("parried", 0)) == 0 and int(fighter.action_tick) <= 1)
	bouncing.off()
	retarget.apply(StrikeRoll.into(retarget, joints, fighter.get("attack", ""), move, attack_time), -position.y)
	# The front of the trousers lies over a knee that strikes, not under it.
	cloth.knee_over = move.get("close", "") == "knee"
	for paint: ShaderMaterial in _jade:
		var lit: float = joints.get("jade", 0.0)
		# A full bar shows the paint as it is; an empty one all but dark.
		paint.set_shader_parameter("jade_paint", lerpf(EMPTY_JADE, 1.0, clampf(lit / 0.4, 0.0, 1.0)))
		paint.set_shader_parameter("energy", lit * 1.5)
		paint.set_shader_parameter("hidden_cracks", 0.0)
	cloth.tucked = false
	Scabbard.turn(skeleton, _turns, Scabbard.pose_of(fighter, move))
	if _lie != null:
		_lie.apply(retarget, joints, "side" if toppled else ("back" if fighter.action == "lie" else ""),
				time, -position.y, fighter, fell, attack_time - float(fighter.attack_tick))
	var drawn: Dictionary = bouncing.on(joints, fighter, staff != null, move, time, attack_time)
	_joints = drawn if tail == null else tail.seen(drawn, fighter, time, move, transform)
	Helpers.drive(skeleton)
	if staff != null:
		staff.transform = bouncing.moved * (retarget as StaffPose).staff
		StaffPose.grow(staff, joints.get("grown", 0.0))
		staff.visible = not joints.get("rides", false)
	else:
		weapon.lie(bouncing.moved * retarget.grip, bouncing.moved * retarget.point,
				bouncing.moved.basis * retarget.blade_edge)
	var shown: String = face_wanted
	if shown == "":
		shown = face.first_of(moments) if face.has_table() \
				else Face.expression_of(fighter.action, move, attack_time)
	face.show(shown, time)


## Turns the eyes towards a point in the world. Call after follow().
func look(point: Vector3, time: float) -> void:
	if _gaze != null:
		_gaze.look(skeleton, skeleton.global_transform.affine_inverse() * point,
				face.showing, face.lids, time)


## The head's joint in the world.
func head_point() -> Vector3:
	return skeleton.global_transform \
			* skeleton.get_bone_global_pose(maxi(skeleton.find_bone("Head"), 0)).origin


## What swings after the pose: the tail, then the cloth, then the sash's long end
## laid on the floor. delta is in seconds.
func settle(delta: float) -> void:
	# What swings is worked out where he stands without the shiver, so none of it whips.
	var drawn: Transform3D = transform
	transform = shaken.affine_inverse() * drawn
	if tail != null and not _joints.is_empty():
		tail.settle(_joints, delta, -position.y)
	cloth.update(delta, 0.0, _joints.get("aloft", false), _joints.get("held", 0.0))
	Sash.lay(skeleton, -position.y / _size)
	transform = drawn


## Forgets how the last round left the hands, the tail and the cloth.
func reset() -> void:
	shaken = Transform3D.IDENTITY
	retarget.reset()
	if _lie != null:
		_lie.reset()
	bouncing.bounce.reset()
	cloth.reset()
	# The tail waits for the new round's first pose.
	_joints = {}
	if tail != null:
		tail.reset()


## Switches the outline, which shows only while the fighter uses Energy.
func outline(on: bool) -> void:
	Team.outline(_outlines, on)


## How much of the glow round a body an Ultimate's near camera takes: all of it
## counted as flashes there.
const SCENE_GLOW: float = 0.5


## How strongly Energy shows, 0 to 1: the glow of cords, lining and blade, and the outline with it.
## blade false leaves the sword dark, for a throw from the hand. show is how much of
## the glow outside the body is drawn.
func energy(amount: float, blade: bool = true, show: float = 1.0) -> void:
	for i: int in _lit.size():
		if _lit[i] != null:
			# The sword is the second; the cloth is first, and any copies of it last.
			_lit[i].set_shader_parameter("energy", amount if blade or i != 1 else 0.0)
	outline(amount > 0.0)
	if amount > 0.0 and not _outlines.is_empty():
		Team.hand(_outlines, palm(), not blade, show)


## The middle of the left palm in the world.
func palm() -> Vector3:
	return global_transform * rig.at("WeaponL")


## Where the scabbard opens, in this node's space: the point, and along the way
## out of it. Call after follow().
func sheath_mouth() -> Array[Vector3]:
	var opening: Transform3D = scabbard()
	return [opening.origin, opening.basis.z]


## Puts the sword away: since is the ticks since it started home, and click those
## it takes; hands false only stows it. Call after follow(), which lays it in the
## hand again.
func sheathe(since: float = 1000.0, click: float = 54.0, hands: bool = true) -> void:
	if weapon != null and _sheath != null:
		Noto.pose(self, since, click, hands)


## Where the stand-in last held its sword, the blade along x.
func stand_in_sword() -> Transform3D:
	return _joints.sword

## The scabbard as the bones are now, its mouth opening along z, in this node's space.
func scabbard() -> Transform3D:
	var bone: int = skeleton.find_bone("Scabbard")
	var to_skeleton: Transform3D = global_transform.affine_inverse() * skeleton.global_transform
	return (to_skeleton * skeleton.get_bone_global_pose(maxi(bone, 0)) \
			* _sheath.transform).orthonormalized()


# After the frame's pose is set.
func _process(delta: float) -> void:
	settle(delta)


static func _mesh_of(art: Dictionary, file: String) -> Mesh:
	var scene: Node = (load(art.folder + file) as PackedScene).instantiate()
	var found: Array = scene.find_children("*", "MeshInstance3D", true, false)
	var mesh: Mesh = ((found[0] if not found.is_empty() else scene) as MeshInstance3D).mesh
	scene.free()
	return mesh


static func _light(node: Node) -> void:
	for mesh: Node in node.find_children("*", "MeshInstance3D", true, false):
		(mesh as MeshInstance3D).set_layer_mask_value(Arena.MODEL_LAYER, true)
