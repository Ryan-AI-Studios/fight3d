# The sword going home in the scene that ends a match, tick by tick, with the
# finished models, where their art is present.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Noto := preload("res://view/model/noto.gd")
const FinalScene := preload("res://view/final/final_scene.gd")
const SwordElbow := preload("res://view/model/sword_elbow.gd")
const UltimateScene := preload("res://view/energy/ultimate_scene.gd")
const InputWord := preload("res://sim/input_word.gd")
const Units := preload("res://view/units.gd")

const BONES: Array[String] = ["WeaponL", "WeaponR", "LeftLowerArm", "RightLowerArm"]
## The most a hand or an elbow goes in a tick while the sword goes home, and how near the scabbard's centre
## a blade must run where it is inside it or going through it, in meters.
const JUMP: float = 0.085
## From this tick of the blade's way home the elbows stay in a person's range.
const SETTLED: int = 6
const NEAR: float = 0.06
## No forearm goes further than this into the trunk, at any tick.
const TRUNK: float = 0.03
## The sword wrist's most on the way, and from half the blade to the click, and
## the second wrist's once it holds, in degrees.
const WRIST_WAY: float = 35.0
const WRIST_HOME: float = 20.0
const WRIST_LEFT: float = 25.0
## The most a finger's joint turns in a tick, in degrees.
const FINGER: float = 15.0
## The sword hand's bones stay this far from the middle of the hilt, which runs
## from the guard to its end, in the sword's space along z.
const HILT: float = 0.012
const GRIP_FROM := Vector2(-0.045, 0.245)
## And the middle of his forearm and wrist, bracer and all, from that line.
const BRACER: float = 0.062
## The scabbard stays this far above the floor and from the middle of a leg.
const FLOOR: float = 0.05
const LEG: float = 0.07
## Till this tick on the way the sword arm stays low: the most it lifts
## sideways from the trunk, in degrees.
const LOW_TILL: int = -4
const LOW: float = 30.0
## The second hand's way there: the most its elbow moves in a tick, a
## tick on it, and how much further its middle finger reaches then than in the grip.
const STEP: float = 0.06
const PART_WAY: int = -8
const LOOSER: float = 0.01
const INSIDE: float = 0.015
## What a scene that runs to its end has looked at.
const SEEN: Array[String] = ["drawn", "jump", "step", "change", "end", "loop", "blade",
		"range", "settled", "abduct", "wrist", "sword", "home", "palm", "mouth", "elbow", "trunk",
		"finger", "floor", "leg", "through"]


func run(t: Check, g: RefCounted) -> void:
	g.begin()
	g.frames()
	var view: Node = g.game.view
	var model: Node3D = view._models[0]
	if model != null:
		model.retarget.arms.rise = deg_to_rad(20.0)
		var sheath: Transform3D = model.scabbard()
		model.sheathe()
		t.ok(model.weapon.transform.origin.distance_to(sheath * Vector3(0, 0, Noto.HOME)) < 0.001,
				"at ease the hilt is at the scabbard's mouth")
		_inside(t, model)
		model.sheathe(0.0, 1.0, false)
		t.ok(model.weapon.transform.is_equal_approx(Noto.along_bend(model.scabbard(), 0.0)),
				"a sword only stowed away is home")
		_scene(t, g, model, "final", InputWord.HORIZONTAL, FinalScene.SHEATHE, FinalScene.CLICK)
		await g.leave()
		g.begin()
		g.frames()
		model = g.game.view._models[0]
		model.retarget.arms.rise = deg_to_rad(20.0)
		_scene(t, g, model, "ultimate", InputWord.ULTIMATE, UltimateScene.SHEATHE, UltimateScene.CLICK)
	await g.leave()


# A scene that ends in the sword going home, a tick at a time from its first: the
# match's last blow, or an Ultimate in the middle of a round.
func _scene(t: Check, g: RefCounted, model: Node3D, scene: String, word: int, sheathe: int,
		click: int) -> void:
	var game: Node = g.game
	var state: Dictionary = game.session.state
	state.phase = "fight"
	game.session.rules.combat.endless = 0 if scene == "final" else 1
	if scene == "final":
		state.wins[0] = int(game.session.rules.combat.rounds_to_win) - 1
		state.fighters[1].health = 1
	state.fighters[0].x = int(Units.METER * -0.7)
	state.fighters[1].x = int(Units.METER * 0.7)
	state.fighters[0].energy = 300
	var older: Dictionary = state.duplicate(true)
	var full: int = 0
	var was: Array = []
	var hips := Vector3.ZERO
	var long: float = 1.0
	var worst: Dictionary = {"jump": 0.0, "thumb": 1.0, "wrist": 0.0, "palm": 0.0, "sword": 0.0,
			"blade": 0.0, "elbow": -1.0, "mouth": 0.0,
			"before": 0.0, "drawn": 0.0, "range": 0.0, "settled": 0.0, "abduct": 0.0, "left": 0.0, "trunk": 0.0, "home": 0.0, "finger": 0.0, "floor": -9.0, "leg": -9.0, "through": -9.0, "loose": 0.0, "grip": 0.0, "step": 0.0, "change": 0.0, "short": 1.0, "end": 0.0, "loop": 0.0}
	var at: Dictionary = {}
	var home := Vector3.INF
	var over: bool = false
	var fingers: Dictionary = {}
	for tick: int in range(-30, 700):
		var pressed: int = word if tick == 1 else 0
		if scene == "final" and tick in [90, 91]:
			pressed = InputWord.DOWN
		elif scene == "final" and tick in [93, 94, 95]:
			pressed = InputWord.RIGHT | InputWord.ENERGY
		game.step([pressed, 0])
		game.view.draw_between(older, game.session.state, 1.0)
		older = game.session.state.duplicate(true)
		var left: int = int(game.session.state.get("scene_left", 0))
		full = maxi(full, left)
		if full > 0 and left == 0:
			over = true
			break
		var since: int = full - left - sheathe
		if full == 0:
			continue
		var rig: RefCounted = model.retarget.rig
		var now: Array = BONES.map(func(name: String) -> Vector3: return rig.at(name))
		# His own rise from a crouch carries the arm with it: that is no step of its own.
		var rose: Vector3 = rig.at("Hips") - hips
		hips += rose
		# Before the sword starts home the scene's own cuts and dashes move him.
		for i: int in was.size():
			if i == 2 and since > int(Noto.TAKE.x):
				_note(worst, at, "step", (now[i] as Vector3).distance_to((was[i] as Vector3) + rose), since)
			_note(worst, at, "jump" if since > int(Noto.TAKE.x) else "before",
					(now[i] as Vector3).distance_to(was[i]), since)
		was = now
		if since == PART_WAY or since == 1:
			worst["loose" if since < 0 else "grip"] = rig.at("LeftMiddleDistal").distance_to(rig.at("LeftHand"))
		var length: float = model.weapon.transform.basis.z.length()
		_note(worst, at, "change", absf(length - long), since)
		long = length
		worst.short = minf(worst.short, length)
		if since >= click - sheathe:
			_note(worst, at, "end", absf(length - 1.0), since)
		var sheath: Transform3D = model.scabbard()
		if since <= int(Noto.TAKE.x):
			_note(worst, at, "drawn", (now[1] as Vector3).distance_to(model.weapon.transform.origin), since)
			continue
		var loop: Vector3 = sheath * Vector3(0.0, 0.0, -Noto.LOOP)
		if home == Vector3.INF:
			home = loop - rig.at("Hips")
		# The loop stays at his hip; the scabbard runs through it.
		var off: Vector3 = rig.at("Hips") + home - sheath.origin
		_note(worst, at, "loop", (off - sheath.basis.z * off.dot(sheath.basis.z)).length(), since)
		_note(worst, at, "blade", _astray(model, sheath), since)
		var elbows: RefCounted = model.retarget.arms.minded
		var chest: Basis = rig.turned("UpperChest")
		var trunk: Array = elbows.posed(rig)
		for side: String in ["Left", "Right"]:
			var shoulder: Vector3 = rig.at(side + "UpperArm")
			var elbow: Vector3 = rig.at(side + "LowerArm")
			var hand: Vector3 = rig.at(side + "Hand")
			var outward: float = -1.0 if side == "Left" else 1.0
			var angle: float = SwordElbow.angle(shoulder, elbow, hand, chest, outward)
			if not is_nan(angle):
				var held: Vector3 = SwordElbow.limits(shoulder, hand, chest, outward)
				_note(worst, at, "settled" if since >= SETTLED else "range",
						maxf(held.x - angle, angle - held.z), since)
			for k: int in 9:
				_note(worst, at, "trunk", elbows.depth(trunk, elbow.lerp(hand, k / 8.0)), since)
			# Seen from behind, an arm lifted sideways is a hand on the hip.
			if side == "Right" and since > int(Noto.TAKE.x) and since <= LOW_TILL:
				_note(worst, at, "abduct", rad_to_deg(asin(clampf((elbow - shoulder).normalized().dot(chest.z),
						-1.0, 1.0))), since)

		for bone: String in model.retarget.arms.curl:
			var turned: Quaternion = rig.skeleton.get_bone_pose_rotation(rig.id(bone))
			if fingers.has(bone):
				_note(worst, at, "finger", rad_to_deg((fingers[bone] as Quaternion).angle_to(turned)), since)
			fingers[bone] = turned
		if since >= 0:
			_note(worst, at, "through", HILT - _off_hilt(model, rig), since)
		# How far under the limits the scabbard comes: to the floor, and to a leg.
		for k: int in 12:
			var along: Vector3 = sheath * Vector3(0.0, 0.0, -k / 11.0)
			_note(worst, at, "floor", FLOOR - along.y, since)
			for side: String in ["Left", "Right"]:
				for part: Array in [["UpperLeg", "LowerLeg"], ["LowerLeg", "Foot"]]:
					_note(worst, at, "leg", LEG - along.distance_to(Geometry3D.get_closest_point_to_segment(along,
							rig.at(side + part[0]), rig.at(side + part[1]))), since)
		if since < int(Noto.TAKE.y):
			continue
		var thumb: Vector3 = rig.turned("LeftHand") * (rig.rest("LeftThumbMetacarpal") - rig.rest("LeftHand"))
		if thumb.dot(sheath.basis.z) < 0.0:
			worst.thumb = -1.0
		_note(worst, at, "wrist", _bent(rig, "Left"), since)
		if since <= click - sheathe:
			var in_way: bool = (model.weapon.transform.origin as Vector3).distance_to(sheath * Vector3(0, 0, Noto.HOME)) > 0.5
			_note(worst, at, "sword" if in_way else "home", _bent(rig, "Right"), since)
		if since >= int(Noto.TILT.y) and since <= click - sheathe:
			_note(worst, at, "palm", _palm(rig, sheath.basis.z), since)
		_note(worst, at, "mouth", (now[0] as Vector3).distance_to(sheath.origin), since)
		_note(worst, at, "elbow", rig.at("RightLowerArm").y - rig.at("RightUpperArm").y, since)
	print("NOTO %s %s at %s" % [scene, worst, at])
	var missed: Array = SEEN.filter(func(name: String) -> bool: return not at.has("seen " + name))
	t.ok(over and missed.is_empty() and worst.loose > 0.0 and worst.grip > 0.0,
			"the %s scene played to its end and was all looked at: %s" % [scene, ", ".join(missed)])
	t.ok(worst.settled <= 1.0, "no elbow past a person's range once the blade is brought round: %.0f at %s"
			% [worst.settled, at.get("settled")])
	t.ok(worst.drawn < 0.02, "until then the sword is in his hand: %.3f at %s" % [worst.drawn, at.get("drawn")])
	t.ok(worst.range <= 1.0, "no elbow past a person's range on the way: %.0f at %s" % [worst.range,
			at.get("range")])
	t.ok(worst.abduct <= LOW, "the sword elbow low and close: %.0f at %s" % [worst.abduct, at.get("abduct")])
	t.ok(worst.trunk <= TRUNK, "both forearms go round the trunk: %.3f at %s" % [worst.trunk, at.get("trunk")])
	t.ok(worst.step <= STEP, "and in small steps: %.3f at %s" % [worst.step, at.get("step")])
	t.ok(worst.loose >= worst.grip + LOOSER, "loose until it takes hold: %.3f against %.3f in the grip"
			% [worst.loose, worst.grip])
	t.ok(worst.jump <= JUMP, "no hand or elbow jumps: %.3f at %s" % [worst.jump, at.get("jump")])
	t.ok(worst.thumb > 0.0, "the second thumb stays on the mouth's side")
	t.ok(worst.wrist <= WRIST_LEFT, "the second wrist nearly straight: %.0f at %s" % [worst.wrist, at.get("wrist")])
	t.ok(worst.palm <= 60.0, "it lies over the mouth, palm down: %.0f at %s" % [worst.palm, at.get("palm")])
	t.ok(worst.mouth < 0.12, "it stays at the mouth: %.3f at %s" % [worst.mouth, at.get("mouth")])
	t.ok(worst.sword <= WRIST_WAY and worst.home <= WRIST_HOME, "the sword wrist nearly straight: %.0f at %s, %.0f at %s"
			% [worst.sword, at.get("sword"), worst.home, at.get("home")])
	t.ok(worst.through <= 0.0, "no finger, palm or forearm through the hilt: %.3f at %s" % [worst.through + HILT,
			at.get("through")])
	t.ok(worst.finger <= FINGER, "no finger jumps: %.0f at %s" % [worst.finger, at.get("finger")])
	t.ok(worst.floor <= 0.0 and worst.leg <= 0.0, "the scabbard clear of floor and legs: %.3f, %.3f"
			% [worst.floor, worst.leg])
	t.ok(worst.elbow < 0.0, "the sword elbow below its shoulder: %.3f at %s" % [worst.elbow, at.get("elbow")])
	t.ok(worst.short >= 0.6 and worst.change <= 0.02,
			"the blade shortens little and slowly: to %.2f, %.3f a tick at %s" % [worst.short,
			worst.change, at.get("change")])
	t.ok(worst.end < 0.001, "and is whole again when the hilt is home: %.3f" % worst.end)
	t.ok(worst.loop < 0.015, "the scabbard stays in the sash's loop: %.3f at %s" % [worst.loop, at.get("loop")])
	t.ok(worst.blade <= INSIDE, "no blade through the scabbard's side: %.3f at %s" % [worst.blade, at.get("blade")])


# The blade as its own mesh has it, against the scabbard's: what the numbers
# above work out from Noto's may not be what was modelled.
func _inside(t: Check, model: Node3D) -> void:
	var blade: AABB = model.weapon.mesh.get_aabb()
	var box: AABB = model._sheath.mesh.get_aabb()
	var tip: Vector3 = (model.scabbard() as Transform3D).affine_inverse() * model.weapon.transform \
			* Vector3(0.0, 0.0, blade.position.z)
	var room := Vector3(0.01, 0.01, 0.0)
	t.ok(AABB(box.position - room, box.size + room * 2.0).has_point(tip), "no blade out of the scabbard: %s in %s" % [tip, box])


func _note(worst: Dictionary, at: Dictionary, name: String, value: float, since: int) -> void:
	at["seen " + name] = true
	if value > float(worst[name]):
		worst[name] = value
		at[name] = since


func _bent(rig: RefCounted, side: String) -> float:
	var fingers: Vector3 = rig.turned(side + "Hand") * (rig.rest(side + "MiddleProximal") - rig.rest(side + "Hand"))
	return rad_to_deg(fingers.angle_to(rig.at(side + "Hand") - rig.at(side + "LowerArm")))


# How far the second palm looks from down, round the scabbard: degrees.
func _palm(rig: RefCounted, rod: Vector3) -> float:
	var hand: Vector3 = rig.rest("LeftHand")
	var facing: Vector3 = (rig.rest("LeftMiddleProximal") - hand).cross(
			rig.rest("LeftThumbMetacarpal") - hand)
	if facing.dot(rig.rest("WeaponL") - hand) < 0.0:
		facing = -facing
	var now: Vector3 = rig.turned("LeftHand") * facing
	return rad_to_deg((now - rod * now.dot(rod)).angle_to(Vector3.DOWN - rod * Vector3.DOWN.dot(rod)))


# How close the sword hand's palm and fingers come to the middle of the hilt, its
# forearm counted as much closer as it is thicker.
func _off_hilt(model: Node3D, rig: RefCounted) -> float:
	var sword: Transform3D = model.weapon.transform
	var from: Vector3 = sword * Vector3(0.0, 0.0, GRIP_FROM.x)
	var to: Vector3 = sword * Vector3(0.0, 0.0, GRIP_FROM.y)
	var least: float = 9.0
	for finger: String in ["Index", "Middle", "Ring", "Little", "Thumb"]:
		var chain: Array = ["Hand", finger + ("Metacarpal" if finger == "Thumb" else "Proximal"),
				finger + ("Proximal" if finger == "Thumb" else "Intermediate"), finger + "Distal"]
		for i: int in chain.size() - 1:
			var near: PackedVector3Array = Geometry3D.get_closest_points_between_segments(from, to,
					rig.at("Right" + chain[i]), rig.at("Right" + chain[i + 1]))
			least = minf(least, near[0].distance_to(near[1]))
	var arm: PackedVector3Array = Geometry3D.get_closest_points_between_segments(from, to,
			rig.at("RightLowerArm"), rig.at("RightHand"))
	return minf(least, arm[0].distance_to(arm[1]) - BRACER + HILT)


# How far off the scabbard's centre the blade is, where it is by the scabbard.
func _astray(model: Node3D, sheath: Transform3D) -> float:
	var most: float = 0.0
	var to_sheath: Transform3D = sheath.affine_inverse() * model.weapon.transform
	for step: int in 45:
		var far: float = 0.06 + step * 0.023
		var point: Vector3 = to_sheath * Vector3(0.0, -far * far / (2.0 * Noto.BEND), -far)
		var along: float = Noto.MOUTH - point.z
		if along <= 0.01 or point.z < -1.03:
			continue
		var off: float = Vector2(point.x, point.y + along * along / (2.0 * Noto.BEND)).length()
		if off < NEAR:
			most = maxf(most, off)
	return most
