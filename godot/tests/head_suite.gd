# A head that brings its own table of expressions, eye turns and hair limits:
# the lids of each side and when which face shows. Every
# number here is made up for the test. No art is needed.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Team := preload("res://view/model/team.gd")
const Face := preload("res://view/model/face.gd")
const Art := preload("res://view/model/art.gd")

const TABLE: Dictionary = {
	"neutral": {"CornerL": 0.3},
	"wink": {"BlinkL": 1.0, "SquintL": 1.0, "BlinkR": 0.2, "SquintR": 0.4},
	"wide": {"BrowUpL": 1.3, "WideL": 1.1, "StretchL": -1.2},
	"blink": {"BlinkL": 1.0, "BlinkR": 1.0, "BrowUpL": 0.2},
	"smirk": {"CornerL": 1.0},
	"grin": {"CornerL": 1.2},
}


func run(t: Check) -> void:
	_lids(t)
	_names(t)
	_moments(t)
	_unlined(t)
	_built(t)
	_gives_way(t)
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
		t.ok(out.BlinkR == maxf(0.2, shut) and out.SquintR >= 0.0
				and out.BlinkR + out.SquintR * 0.25 <= 1.0001,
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
	raised.brow_lift = 0.0
	t.ok(raised.shapes(0.5).BlinkL == 0.5, "not on a head whose art asks for none")
	var calm: Face = _shown("neutral")
	t.ok(calm.shapes(1.0).BrowUpL == 0.2 and calm.shapes(0.0).get("BrowUpL") == 0.0,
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
	var others: Array[float] = []
	for tick: int in 7200:
		var first: float = Face.uneven_blink(tick, 0)
		if first > 0.0 and Face.uneven_blink(tick, 1) > 0.0:
			together += 1
		if first > 0.0 and Face.uneven_blink(tick - 1, 0) == 0.0:
			starts.append(tick)
		if Face.uneven_blink(tick, 1) > 0.0 and Face.uneven_blink(tick - 1, 1) == 0.0:
			others.append(tick)
	t.equal(together, 0, "the two never blink at once")
	var gaps: Dictionary = {}
	for k: int in starts.size() - 1:
		gaps[starts[k + 1] - starts[k]] = true
	t.ok(starts.size() > 20 and gaps.size() > 5, "and each at uneven times")
	var other_gaps: Dictionary = {}
	for k: int in others.size() - 1:
		other_gaps[others[k + 1] - others[k]] = true
	t.ok(others.size() > 20 and other_gaps.size() > 5, "the second player too")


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


# A mesh of hair cards has no line drawn round it, and keeps its mark.
func _unlined(t: Check) -> void:
	var fur := ShaderMaterial.new()
	var lines: Array[Array] = Team.dress({"HeadFur": fur}, Color.RED, 0, false)
	var hair: ShaderMaterial = Team.unlined(lines, fur)
	Team.outline(lines, true)
	t.ok(hair != fur and hair.next_pass == lines[1][1], "hair is drawn with its own material")
	t.ok((hair.next_pass as ShaderMaterial).next_pass == null, "marked, with no line round it")
	t.ok((fur.next_pass as ShaderMaterial).next_pass != null, "and the rest keeps its line")


# A blink takes squinting and widening away bit by bit; a head without a table
# does it as the game always has.
func _gives_way(t: Check) -> void:
	var face := Face.new([], null, 0.0,
			{"neutral": {"Blink": 0.8, "Squint": 0.75, "Wide": 0.5}})
	face.show("neutral", _open(0))
	var last: Dictionary = face.shapes(0.0)
	var most: float = 0.0
	for hundredth: int in range(1, 101):
		var out: Dictionary = face.shapes(hundredth * 0.01)
		most = maxf(most, maxf(absf(out.SquintL - last.SquintL), absf(out.WideL - last.WideL)))
		last = out
	t.ok(most < 0.05 and last.SquintL == 0.0 and last.WideL == 0.0,
			"no jump on the way: %.3f" % most)
	var bare := Face.new()
	bare.show("pain", 50.0)
	var shut: Dictionary = bare.shapes(0.5)
	t.ok(is_equal_approx(shut.Squint, minf(0.75 * 0.5, 0.2 * 4.0)) and shut.Blink == 0.8,
			"the game's own face as before")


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
	Team.outline(lines, true)
	var line := lines[1][1] as ShaderMaterial
	t.ok(mesh.get_surface_override_material(0) == lit[1] and lit[1].next_pass == line,
			"the mesh wears the copy, with the mask that marks it")
	t.ok(line != null and line.next_pass == null, "and draws no outline after the mask")
	mesh.set_surface_override_material(0, null)
	Team.copies(lines, mesh, true, [lit])
	t.ok(lit.size() == 2 and lines.size() == 2 and lines[1][0] == lit[1],
			"one copy, which is lit and marked; a bare surface is passed over")
	mesh.free()


func _missing(t: Check) -> void:
	var folder: String = "user://head_test/"
	DirAccess.make_dir_recursive_absolute(folder + "gone")
	var file: FileAccess = FileAccess.open(folder + "gone/fighter.json", FileAccess.WRITE)
	file.store_string(JSON.stringify({"parts": [{"file": "head.res"}], "weapon": {"file": "a.res"},
			"materials": {}}))
	file.close()
	# The sword is there, so only the head is missing.
	ResourceSaver.save(Resource.new(), folder + "gone/a.res")
	DirAccess.remove_absolute(folder + "gone/head.res")
	t.ok(Art.manifest("gone", folder).is_empty(), "art with a missing head file is left alone")
	ResourceSaver.save(Resource.new(), folder + "gone/head.res")
	t.ok(not Art.manifest("gone", folder).is_empty(), "and with it there, the same art is taken")
