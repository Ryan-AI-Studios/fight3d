# A head that brings its own table of expressions, eye turns and hair limits:
# the lids of each side, when which face shows, how far eyes and locks turn. Every
# number here is made up for the test. No art is needed.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Team := preload("res://view/model/team.gd")
const Face := preload("res://view/model/face.gd")
const Cloth := preload("res://view/model/cloth.gd")
const HairLimits := preload("res://view/model/hair_limits.gd")
const Art := preload("res://view/model/art.gd")

const TABLE: Dictionary = {
	"neutral": {"CornerL": 0.3},
	"wink": {"BlinkL": 1.0, "SquintL": 1.0, "BlinkR": 0.2, "SquintR": 0.4},
	"wide": {"BrowUpL": 1.3, "WideL": 1.1, "StretchL": -1.2},
	"blink": {"BlinkL": 1.0, "BlinkR": 1.0, "BrowUpL": 0.2},
	"smirk": {"CornerL": 1.0},
	"grin": {"CornerL": 1.2},
}
const LIMIT: Dictionary = {"in": 2.0, "out": 10.0, "back": 3.0, "front": 5.0}


func run(t: Check) -> void:
	_lids(t)
	_names(t)
	_moments(t)
	_locks(t)
	_unlined(t)
	_built(t)
	_tail(t)
	_missing(t)
	await (Engine.get_main_loop() as SceneTree).process_frame


static func _shown(name: String) -> Face:
	var face := Face.new([], null, 0.0, TABLE)
	# A tick at which player 1 does not blink.
	face.show(name, _open(0))
	return face


static func _open(player: int) -> float:
	var time: float = 0.0
	while Face.uneven_blink(time, player) > 0.0:
		time += 1.0
	return time


func _lids(t: Check) -> void:
	var out: Dictionary = _shown("wink").shapes(0.0)
	t.ok(out.BlinkL == 1.0 and out.SquintL == 1.0 and out.BlinkR == 0.2 and out.SquintR == 0.4,
			"a row is shown as the table has it while no blink is on")
	for shut: float in [0.1, 0.5, 0.9, 1.0]:
		out = _shown("wink").shapes(shut)
		t.ok(out.BlinkL == 1.0 and out.SquintL == 1.0, "a blink leaves a shut eye alone")
		t.ok(out.BlinkR == maxf(0.2, shut) and out.BlinkR + out.SquintR * 0.25 <= 1.0001,
				"and closes the other one without the lids crossing: %s" % shut)
	out = _shown("wide").shapes(0.0)
	t.ok(out.BrowUpL == 1.3 and out.WideL == 1.1 and out.StretchL == -1.2,
			"values below 0 and above 1 are kept")
	out = _shown("wide").shapes(1.0)
	t.ok(is_equal_approx(out.BlinkL, 1.0 + 1.3 * Face.BROW_LIFT) and out.BlinkR == 1.0
			and out.WideL == 0.0, "wide eyes shut all the same, further under a raised brow")
	var raised := Face.new([], null, 0.0, {"neutral": {},
			"up": {"BrowUp": 1.0, "Squint": 0.5, "BlinkR": 0.4}})
	raised.show("up", _open(0))
	out = raised.shapes(0.0)
	t.ok(out.BlinkL == 0.0 and out.BlinkR == 0.4, "a raised brow alone moves no lid")
	out = raised.shapes(0.5)
	t.ok(is_equal_approx(out.BlinkL, 0.5 + 0.5 * Face.BROW_LIFT)
			and is_equal_approx(out.BlinkR, 0.5 + 0.5 * Face.BROW_LIFT) and out.SquintL >= 0.0
			and raised.lids == 0.5, "in a blink it closes more, by a brow without a side too")
	var calm: Face = _shown("neutral")
	t.ok(calm.shapes(1.0).BrowUpL == 0.2 and calm.shapes(0.0).get("BrowUpL", 0.0) == 0.0,
			"the head's own blink may lift its brows")


func _names(t: Check) -> void:
	t.equal(_shown("shout").now.get("CornerL"), 0.3, "a name the table lacks shows its neutral")
	var bare := Face.new()
	t.ok(not bare.has_table(), "a head without a table keeps the game's own")
	bare.show("pain", 50.0)
	t.ok(bare.shapes(0.0).Blink == 0.8 and bare.shapes(0.0).Squint == 0.75,
			"with the same values as before")
	bare.show("shock", 100.0)
	t.ok(bare.shapes(0.0).Blink == 0.8, "and pain where a scene asks for shock")
	bare.show("serene", 150.0)
	var at_ease: Dictionary = bare.shapes(0.0)
	bare.show("neutral", 150.0)
	t.ok(at_ease == bare.shapes(0.0), "and its neutral where one asks for serene")
	var together: int = 0
	var starts: Array[float] = []
	for tick: int in 7200:
		var first: float = Face.uneven_blink(tick, 0)
		if first > 0.0 and Face.uneven_blink(tick, 1) > 0.0:
			together += 1
		if first > 0.0 and Face.uneven_blink(tick - 1, 0) == 0.0:
			starts.append(tick)
	t.equal(together, 0, "the two never blink at once")
	var gaps: Dictionary = {}
	for k: int in starts.size() - 1:
		gaps[starts[k + 1] - starts[k]] = true
	t.ok(starts.size() > 20 and gaps.size() > 5, "and each at uneven times")


static func _state(action: String, phase: String = "fight", other: String = "idle") -> Dictionary:
	return {"phase": phase, "winner": 0, "fighters": [{"action": action, "hit": 1},
			{"action": other, "hit": 0}]}


func _moments(t: Check) -> void:
	var jab: Dictionary = {"name": "Scratch", "start": 10, "live": 3, "damage": 30, "on_hit": "stagger"}
	t.equal(Face.moments(_state("guard"), 0, {}, 0.0, false)[0], "angry", "angry on guard")
	t.equal(Face.moments(_state("dazed"), 0, {}, 0.0, false)[0], "dazed", "dazed before a stroke")
	t.equal(Face.moments(_state("stagger"), 0, {}, 0.0, false)[0], "pain", "pain when hit")
	var won: Array[String] = Face.moments(_state("idle", "over"), 0, {}, 0.0, false)
	t.equal(_shown("neutral").first_of(won), "grin", "a head with a grin grins when it wins")
	t.equal(Face.new([], null, 0.0, {"smirk": {}}).first_of(won), "smirk", "one without smirks")
	t.equal(Face.moments(_state("idle", "over"), 1, {}, 0.0, false)[0], "neutral", "the other not")
	t.equal(Face.moments(_state("attack", "fight", "stagger"), 0, jab, 11.0, false)[0], "grin",
			"a grin when a mocking blow lands")
	t.equal(Face.moments(_state("attack", "fight", "blockstun"), 0, jab, 11.0, false)[0], "angry",
			"not when it is blocked")
	var cast: Dictionary = {"name": "Spat Pebble", "start": 10, "live": 3, "damage": 40,
			"on_hit": "stagger", "energy": 1}
	t.equal(Face.moments(_state("attack"), 0, cast, 11.0, false)[0], "shout", "Energy is shouted")
	t.equal(Face.moments(_state("idle"), 0, {}, 0.0, true)[0], "serene", "serene on the staff")
	t.equal(_shown("neutral").first_of(["serene", "wink"]), "wink",
			"the first the head has")
	t.equal(_shown("neutral").first_of(["serene"]), "neutral", "or its neutral")


static func _lock() -> Skeleton3D:
	var skeleton := Skeleton3D.new()
	for bone: Array in [["Hips", -1, Vector3(0.0, 1.0, 0.0)], ["Head", 0, Vector3(0.0, 0.5, 0.0)],
			["LeftFrontLock1", 1, Vector3(0.08, 0.2, 0.1)], ["LeftFrontLock2", 2, Vector3(0.0, -0.08, 0.0)],
			["LeftFrontLock3", 3, Vector3(0.0, -0.08, 0.0)]]:
		var index: int = skeleton.add_bone(bone[0])
		skeleton.set_bone_parent(index, bone[1])
		skeleton.set_bone_rest(index, Transform3D(Basis.IDENTITY, bone[2]))
		skeleton.set_bone_pose_position(index, bone[2])
	return skeleton


# The angles of a direction from straight down: out to the left side, and forward.
static func _angles(way: Vector3) -> Vector2:
	return Vector2(rad_to_deg(atan2(way.x, -way.y)), rad_to_deg(atan2(way.z, -way.y)))


func _locks(t: Check) -> void:
	var rest := Vector3.DOWN
	for way: Vector3 in [Vector3(1.0, -1.0, 1.0), Vector3(-1.0, -1.0, -1.0), Vector3(0.0, 1.0, 0.2)]:
		var held: Vector2 = _angles(HairLimits.held(way.normalized(), rest, LIMIT, true))
		t.ok(held.x >= -2.01 and held.x <= 10.01 and held.y >= -3.01 and held.y <= 5.01,
				"a lock is held within its limits: %s" % held)
		var other: Vector3 = HairLimits.held((way * Vector3(-1.0, 1.0, 1.0)).normalized(), rest,
				LIMIT, false)
		t.ok(_angles(other * Vector3(-1.0, 1.0, 1.0)).distance_to(held) < 0.01, "mirrored on the right")
	# A lock that lies level, swept back, stays so and is held all the same.
	for level: Vector3 in [Vector3(0.7, 0.0, -0.7), Vector3(-0.6, 0.05, -0.8).normalized()]:
		level = level.normalized()
		t.ok(HairLimits.held(level, level, LIMIT, true).distance_to(level) < 0.001,
				"a level lock rests as modelled")
		for axis: Vector3 in [Vector3.RIGHT, Vector3.UP, Vector3.BACK]:
			var thrown: Vector3 = Basis(axis, 1.2) * level
			var back: Vector3 = HairLimits.held(thrown, level, LIMIT, true)
			t.ok(rad_to_deg(back.angle_to(level)) <= 10.01, "and turns no further than it may")
	# An angled lock, swung towards the nose where it may not go.
	var angled := Vector3(0.0, -0.8, 0.6)
	var narrow: Dictionary = {"in": 0.0, "out": 20.0, "back": 0.0, "front": 20.0}
	var inward: Vector3 = HairLimits.held(Vector3(-0.5, -0.6928, 0.5196).normalized(), angled,
			narrow, true)
	t.ok(inward.x > -0.001, "an angled lock does not swing in by turning about itself: %s" % inward)
	var skeleton: Skeleton3D = _lock()
	(Engine.get_main_loop() as SceneTree).root.add_child(skeleton)
	var cloth := Cloth.new(skeleton)
	cloth.limit({"LeftFrontLock": {"stiffness": 0.2, "bones": [LIMIT, LIMIT, LIMIT]}})
	t.equal(cloth.chains[0].held.size(), 3, "the limits go to the chain they name")
	var worst: float = 0.0
	# The head is thrown about, at 20 frames a second.
	for frame: int in 60:
		var turn := Vector3(0.9 * sin(frame * 0.7), 1.2 * sin(frame * 1.1), 0.8 * cos(frame * 0.9))
		skeleton.set_bone_pose_rotation(1, Quaternion.from_euler(turn))
		skeleton.global_position = Vector3(0.3 * sin(frame * 1.3), 0.0, 0.0)
		cloth.update(1.0 / 20.0, -5.0)
		for bone: int in [2, 3, 4]:
			var turned: Vector3 = skeleton.get_bone_pose_rotation(bone) * Vector3.DOWN
			var angles: Vector2 = _angles(turned)
			worst = maxf(worst, maxf(maxf(angles.x - 10.0, -2.0 - angles.x),
					maxf(angles.y - 5.0, -3.0 - angles.y)))
	t.ok(worst < 0.5, "no bone passes its limit while the head is thrown about: %.2f" % worst)
	skeleton.set_bone_pose_rotation(1, Quaternion.IDENTITY)
	skeleton.global_position = Vector3(3.0, 0.0, 0.0)
	cloth.update(1.0 / 20.0, -5.0)
	t.ok((skeleton.get_bone_pose_rotation(2) * Vector3.DOWN).distance_to(Vector3.DOWN) < 0.02,
			"a jump starts the lock again as modelled")
	skeleton.free()


# A mesh of hair cards has no line drawn round it, and keeps its mark.
func _unlined(t: Check) -> void:
	var fur := ShaderMaterial.new()
	var lines: Array[Array] = Team.dress({"HeadFur": fur}, Color.RED, 0, false)
	var hair: ShaderMaterial = Team.unlined(lines, fur)
	Team.outline(lines, true)
	t.ok(hair != fur and hair.next_pass == lines[1][1], "hair is drawn with its own material")
	t.ok((hair.next_pass as ShaderMaterial).next_pass == null, "marked, with no line round it")
	t.ok((fur.next_pass as ShaderMaterial).next_pass != null, "and the rest keeps its line")


# The blink's other shapes go back, and a name without a side moves both.
func _built(t: Check) -> void:
	var face := Face.new([], null, 0.0,
			{"neutral": {}, "narrow": {"Squint": 0.6, "Wide": 0.8}, "blink": {"BrowDownL": 0.3}})
	face.show("neutral", _open(0))
	t.ok(face.shapes(1.0).BrowDownL == 0.3 and face.shapes(0.0).get("BrowDownL") == 0.0,
			"the blink's own shapes are set back to 0")
	face.show("narrow", _open(0) + 100.0)
	var out: Dictionary = face.shapes(0.0)
	t.ok(out.SquintL == 0.6 and out.SquintR == 0.6 and out.WideL == 0.8 and out.WideR == 0.8,
			"a name without a side moves both")
	# Out of the outline and casting no shadow: one copy, marked and still lit.
	var fur := ShaderMaterial.new()
	var lines: Array[Array] = Team.dress({"HeadFur": fur}, Color.RED, 0, false)
	var mesh := MeshInstance3D.new()
	mesh.mesh = BoxMesh.new()
	var lit: Array[ShaderMaterial] = [fur]
	mesh.set_surface_override_material(0, fur)
	Team.copies(lines, mesh, true, [lit])
	mesh.set_surface_override_material(0, null)
	Team.copies(lines, mesh, true, [lit])
	t.ok(lit.size() == 2 and lines.size() == 2 and lines[1][0] == lit[1],
			"one copy, which is lit and marked; a bare surface is passed over")
	mesh.free()


# The angle a tail has swung back from hanging straight down.
static func _swung(way: Vector3) -> float:
	var angle: float = rad_to_deg(atan2(-way.z, -way.y))
	return angle + 360.0 if angle < HairLimits.OVER else angle


# A tail stays behind the head, and is slowed on its way to the end of its swing.
func _tail(t: Check) -> void:
	var rest := Vector3(0.0, -1.0, -0.1).normalized()
	var last: float = 0.0
	var steady: bool = true
	for degrees: int in range(0, 181, 5):
		var back := Vector3(0.0, -cos(deg_to_rad(degrees)), -sin(deg_to_rad(degrees)))
		var swung: float = _swung(HairLimits.trailed(back, rest, true))
		steady = steady and swung >= last - 0.001 and swung - last <= 5.001 and swung < 100.0
		last = swung
	t.ok(steady and last > 95.0, "slowed to the end, never stopped short: %.1f" % last)
	t.ok(HairLimits.trailed(rest, rest, true).distance_to(rest) < 0.001, "it hangs as modelled")
	var over: float = _swung(HairLimits.trailed(Vector3(0.0, 0.3, 0.95).normalized(), rest, true))
	t.ok(over >= -20.0 and over <= 0.0, "it does not come to the front: %.1f" % over)
	var side: Vector3 = HairLimits.trailed(Vector3.RIGHT, rest, true)
	t.ok(side.distance_to(Vector3.RIGHT) < 0.001, "it swings out to a side")
	# With no art asking for anything: the head is thrown about.
	var skeleton := Skeleton3D.new()
	for k: int in 7:
		var bone: int = skeleton.add_bone(["Hips", "Head"][k] if k < 2 else "Ponytail%d" % (k - 1))
		var at: Vector3 = [Vector3(0.0, 1.0, 0.0), Vector3(0.0, 0.5, 0.0),
				Vector3(0.0, 0.18, -0.05)][k] if k < 3 else Vector3(0.0, -0.12, -0.012)
		skeleton.set_bone_parent(bone, k - 1)
		skeleton.set_bone_rest(bone, Transform3D(Basis.IDENTITY, at))
		skeleton.set_bone_pose_position(bone, at)
	(Engine.get_main_loop() as SceneTree).root.add_child(skeleton)
	var cloth := Cloth.new(skeleton)
	var lowest: float = 0.0
	var highest: float = 0.0
	for frame: int in 90:
		skeleton.set_bone_pose_rotation(1, Quaternion.from_euler(Vector3(1.4 * sin(frame * 0.5),
				sin(frame * 0.3), 0.6 * cos(frame * 0.4))))
		skeleton.global_position = Vector3(0.0, 0.0, 0.4 * sin(frame * 0.9))
		cloth.update(1.0 / 20.0, -5.0)
		var turned := Basis.IDENTITY
		for bone: int in range(2, 7):
			turned = turned * Basis(skeleton.get_bone_pose_rotation(bone))
			var swung: float = _swung(turned * Vector3(0.0, -0.12, -0.012).normalized())
			lowest = minf(lowest, swung)
			highest = maxf(highest, swung)
	t.ok(cloth.chains.size() == 1 and lowest >= -20.1 and highest <= 100.1 and highest > 60.0,
			"thrown about, the tail stays behind: %.1f to %.1f" % [lowest, highest])
	skeleton.free()


func _missing(t: Check) -> void:
	var folder: String = "user://head_test/"
	DirAccess.make_dir_recursive_absolute(folder + "gone")
	var file: FileAccess = FileAccess.open(folder + "gone/fighter.json", FileAccess.WRITE)
	file.store_string(JSON.stringify({"parts": [{"file": "head.glb"}], "weapon": {"file": "a.glb"},
			"materials": {}}))
	file.close()
	# The sword is there, so only the head is missing.
	FileAccess.open(folder + "gone/a.glb", FileAccess.WRITE).close()
	t.ok(Art.manifest("gone", folder).is_empty(), "art with a missing head file is left alone")
