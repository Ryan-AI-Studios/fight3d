# Rebinding, conflicts, refusal, saving and damaged files.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Events := preload("res://tests/input_events.gd")
const Presets := preload("res://input/presets.gd")
const Profile := preload("res://input/profile.gd")
const Upgrade := preload("res://input/upgrade.gd")
const Codes := preload("res://input/codes.gd")
const Hub := preload("res://input/hub.gd")
const Store := preload("res://input/store.gd")

var _folder: String


func run(t: Check) -> void:
	_folder = Events.clean_folder("store")
	_rebinding(t)
	_saving(t)
	_damaged(t)
	_from_before_jump(t)
	_two_old_saves(t)
	_others_keys(t)
	_nothing_lost(t)
	_user_folder(t)
	Events.clean_folder("store")


func _rebinding(t: Check) -> void:
	var profile := Profile.new()
	t.ok(not profile.is_changed(), "a preset is unchanged")
	t.equal(profile.conflicts("pad", "horizontal", ["btn:3"]), PackedStringArray(["vertical"]), "conflict")
	t.equal(profile.conflicts("pad", "horizontal", ["btn:2"]), PackedStringArray(), "own input")
	t.equal(profile.conflicts("pad", "kick", ["btn:9"]), PackedStringArray(["ultimate"]), "half a pair")
	t.equal(profile.assign("pad", "horizontal", ["btn:3"], true, true), PackedStringArray(["vertical"]),
			"taking the only input of a required action is refused")
	t.ok(not profile.is_changed(), "and changes nothing")
	t.equal(profile.remove_last("pad", "guard"), PackedStringArray(["guard"]), "removing the only input")
	t.equal(profile.assign("pad", "horizontal", ["btn:3"], true, false), PackedStringArray(), "keep both")
	t.equal(profile.layouts["pad"]["vertical"], [["btn:3"]], "the other keeps it")
	t.equal(profile.assign("pad", "up", ["btn:4"], false, false), PackedStringArray(), "second binding")
	var before: Dictionary = profile.layouts.duplicate(true)
	for bad: Array in [["pad", ["key:65"]], ["kb_solo", ["btn:3"]], ["pad", ["nonsense"]]]:
		t.equal(profile.assign(bad[0], "up", bad[1], false, false), PackedStringArray(["up"]),
				"refused for %s: %s" % bad)
	t.equal(profile.layouts, before, "and nothing changed")
	t.equal((profile.layouts["pad"]["up"] as Array).size(), 4, "added")
	t.equal(profile.assign("pad", "kick", ["ls:up"], true, true), PackedStringArray(),
			"taking one of several is allowed")
	t.equal(profile.layouts["pad"]["up"], [["btn:11"], ["rs:up"], ["btn:4"]], "only that one removed")
	t.equal(profile.remove_last("pad", "toward"), PackedStringArray(), "toward is optional")
	profile.remove_last("pad", "up")
	t.equal(profile.layouts["pad"]["up"], [["btn:11"], ["rs:up"]], "Remove takes the last one only")
	t.ok(profile.is_changed(), "changed")
	profile.use_preset("standard")
	t.ok(not profile.is_changed(), "reset")


func _saving(t: Check) -> void:
	var profile := Profile.new(1, "weapon")
	profile.assign("kb_solo", "kick", ["key:%d" % KEY_M], true, false)
	t.ok(Store.save_profile(_folder, profile), "saved")
	var loaded: Dictionary = Store.load_profile(_folder, 1)
	var again: Profile = loaded["profile"]
	t.equal(loaded["message"], "", "no warning")
	t.equal(again.preset, "weapon", "preset kept")
	t.equal(again.layouts, profile.layouts, "bindings kept")
	t.ok(again.is_changed(), "still marked changed")
	var other: Profile = Store.load_profile(_folder, 0)["profile"]
	t.equal(other.preset, "standard", "the other player has their own file")


# A save made before Jump had a button keeps what its owner chose.
func _from_before_jump(t: Check) -> void:
	for preset: String in Presets.NAMES:
		_write_old(preset, Presets.build_before_jump(preset, 0))
		var loaded: Dictionary = Store.load_profile(_folder, 0)
		var profile: Profile = loaded.profile
		t.equal([profile.preset, profile.is_changed()], [preset, false], "%s gets the new preset" % preset)
		t.ok((loaded.message as String).contains("Jump"), "and is told")
		t.equal(Store.load_profile(_folder, 0).message, "", "once")
	# Written out, as the old Standard really was, not as the code now remembers it.
	var was: Dictionary = Presets.build("standard", 0)
	for layout: String in was:
		was[layout].erase("jump")
	was["pad"]["energy"] = [["btn:0"]]
	was["pad"]["ultimate"] = [["btn:9", "btn:10"]]
	was["kb_solo"] = Presets.build_before_jump("standard", 0)["kb_solo"]
	was["kb_shared"] = Presets.build_before_jump("standard", 0)["kb_shared"]
	DirAccess.remove_absolute(Store.path(_folder, 0) + ".before-jump")
	_write_old("standard", was)
	var upgraded: Profile = Store.load_profile(_folder, 0).profile
	t.equal([upgraded.layouts["pad"]["jump"], upgraded.layouts["pad"]["energy"]],
			[[["btn:0"]], [["btn:10"]]], "an untouched old Standard gets Jump on A")
	t.ok(not (JSON.parse_string(FileAccess.get_file_as_string(
			Store.path(_folder, 0) + ".before-jump"))["layouts"]["pad"] as Dictionary).has("jump"),
			"and the file as it was is kept")
	# Their own binding sits on the button the preset would give Jump.
	var own: Dictionary = Presets.build_before_jump("standard", 0)
	own["pad"]["energy"] = [["btn:4"]]
	own["pad"]["throw"] = [["btn:0"]]
	own["kb_solo"]["guard"] = [["key:%d" % KEY_SPACE]]
	_write_old("standard", own)
	var loaded: Dictionary = Store.load_profile(_folder, 0)
	var layouts: Dictionary = (loaded.profile as Profile).layouts
	for layout: String in own:
		for action: String in own[layout]:
			t.equal(layouts[layout][action], own[layout][action], "%s %s is kept" % [layout, action])
	t.equal(layouts["pad"]["jump"], [["trig:4"]], "Jump takes a free button")
	t.equal(layouts["kb_solo"]["jump"], [["key:%d" % KEY_V]], "and a free key")
	t.ok((loaded.message as String).contains("LT") and (loaded.message as String).contains("unchanged"),
			"the message says which: %s" % loaded.message)


# Two players whose old saves both sit on the button Jump would get share the
# keyboard: neither is given a key the other holds.
func _two_old_saves(t: Check) -> void:
	for slot: int in 2:
		var own: Dictionary = Presets.build_before_jump("standard", slot)
		own["kb_shared"]["guard"] = [[Presets.build("standard", slot)["kb_shared"]["jump"][0][0]]]
		_write(JSON.stringify({"version": 1, "preset": "standard", "layouts": own}), slot)
		DirAccess.remove_absolute(Store.path(_folder, slot) + ".before-jump")
	var both: Array = []
	for slot: int in 2:
		var loaded: Dictionary = Store.load_profile(_folder, slot)
		var shared: Dictionary = loaded.profile.layouts["kb_shared"]
		t.ok((loaded.message as String).contains("Jump button"), "player %d is upgraded" % (slot + 1))
		t.equal([shared["jump"].size(), shared["guard"]],
				[1, [[Presets.build("standard", slot)["kb_shared"]["jump"][0][0]]]],
				"with a Jump key, and the key it had taken kept")
		both.append(loaded.profile)
	var first: Array = Upgrade.inputs(both[0].layouts["kb_shared"])
	for id: String in Upgrade.inputs(both[1].layouts["kb_shared"]):
		t.ok(not first.has(id), "the two players share no key, %s" % id)
	# Every key the list of spares names is taken, and the preset's own.
	var full: Dictionary = Presets.build_before_jump("standard", 0)
	var taken: Array = Upgrade.SPARE["kb"].map(func(id: int) -> Array: return [Codes.key(id)])
	taken.append([Codes.key(KEY_J)])
	for action: String in ["guard", "throw", "ultimate", "energy"]:
		full["kb_solo"][action] = taken.slice(0, Profile.MAX_BINDINGS)
		taken = taken.slice(Profile.MAX_BINDINGS)
	t.ok(taken.is_empty(), "every spare is held")
	var data: Dictionary = {"version": 1, "preset": "standard", "layouts": full}
	var next: Dictionary = Upgrade.add_jump(data, 0).data
	var jump: Array = next.layouts["kb_solo"]["jump"]
	t.ok(jump.size() == 1 and not Upgrade.inputs(full["kb_solo"]).has(jump[0][0]),
			"Jump still gets a free key, %s" % [jump])
	t.ok(Profile.new(0).from_data(next), "and the file stays good")
	# A profile with no Jump binding at all can still be named in the help line.
	var hub := Hub.new(Events.clean_folder("store"))
	hub.profiles[0].layouts["pad"]["jump"] = []
	t.ok(hub.jump_keys().begins_with("P1 none"), hub.jump_keys())


# The other player's Jump key is theirs too, saved or not, and a file that
# would be refused says nothing about what they hold.
func _others_keys(t: Check) -> void:
	var theirs: String = Presets.build("standard", 1)["kb_shared"]["jump"][0][0]
	DirAccess.remove_absolute(Store.path(_folder, 1))
	t.ok(Store._other_keys(_folder, 1).has(theirs), "their Standard Jump key is taken")
	var bad: Dictionary = Profile.new(1).to_data()
	bad["layouts"]["kb_shared"]["guard"] = [["key:%d" % KEY_F9]]
	bad["preset"] = "none"
	_write(JSON.stringify(bad), 1)
	var taken: Array = Store._other_keys(_folder, 1)
	t.ok(taken.has(theirs) and not taken.has("key:%d" % KEY_F9), "a refused file is not believed")
	DirAccess.remove_absolute(Store.path(_folder, 1))


# The old save is left alone when no copy of it can be made.
func _nothing_lost(t: Check) -> void:
	var file_path: String = Store.path(_folder, 0)
	var old: String = JSON.stringify({"version": 1, "preset": "standard",
			"layouts": Presets.build_before_jump("standard", 0)})
	_write(old)
	DirAccess.remove_absolute(file_path + ".before-jump")
	DirAccess.make_dir_absolute(file_path + ".before-jump")
	Store.load_profile(_folder, 0)
	t.equal(FileAccess.get_file_as_string(file_path), old, "an old save with no copy stays as it was")
	DirAccess.remove_absolute(file_path + ".before-jump")


func _write_old(preset: String, layouts: Dictionary) -> void:
	_write(JSON.stringify({"version": 1, "preset": preset, "layouts": layouts}))


# The game saves straight into user://. Never touches a save already there.
func _user_folder(t: Check) -> void:
	var file_path: String = Store.path("user://", 1)
	if FileAccess.file_exists(file_path):
		return
	t.ok(Store.save_profile("user://", Profile.new(1)), "saves into user://")
	t.equal(Store.load_profile("user://", 1)["message"], "", "and loads")
	DirAccess.remove_absolute(file_path)


# Takes text, or raw bytes for what text cannot say.
func _write(content: Variant, slot: int = 0) -> void:
	var file: FileAccess = FileAccess.open(Store.path(_folder, slot), FileAccess.WRITE)
	file.store_buffer(content if content is PackedByteArray else (content as String).to_utf8_buffer())
	file.close()


func _damaged(t: Check) -> void:
	var good: Dictionary = Profile.new(0, "arcade").to_data()
	var older: Dictionary = good.duplicate(true)
	older["version"] = 0
	var missing: Dictionary = good.duplicate(true)
	missing["layouts"]["pad"]["guard"] = []
	var foreign: Dictionary = good.duplicate(true)
	foreign["layouts"]["pad"]["guard"] = [["key:65"]]
	var reserved: Dictionary = good.duplicate(true)
	reserved["layouts"]["pad"]["guard"] = [["btn:6"]]
	var texts: Array = ["", "{not json", "[1, 2]", PackedByteArray([0xff, 0xfe, 0x01]), JSON.stringify(older),
			JSON.stringify(missing), JSON.stringify(foreign), JSON.stringify(reserved),
			JSON.stringify({"version": 1, "preset": "none", "layouts": {}}),
			JSON.stringify(good) + " ".repeat(Store.MAX_BYTES)]
	# The same damage in files from before Jump, and lists that are not lists.
	for bad: Variant in [null, 1000000000, "btn:0", {}]:
		var broken: Dictionary = good.duplicate(true)
		broken["layouts"]["pad"]["guard"] = bad
		texts.append(JSON.stringify(broken))
	for damaged: Dictionary in [older, missing, foreign, reserved] + Array(texts.slice(-4)).map(
			func(text: String) -> Dictionary: return JSON.parse_string(text)):
		var before_jump: Dictionary = damaged.duplicate(true)
		for layout: String in before_jump["layouts"]:
			before_jump["layouts"][layout].erase("jump")
		texts.append(JSON.stringify(before_jump))
	for i: int in texts.size():
		_write(texts[i])
		var loaded: Dictionary = Store.load_profile(_folder, 0)
		t.equal((loaded["profile"] as Profile).preset, "standard", "bad file %d gives Standard" % i)
		t.ok(not (loaded["profile"] as Profile).is_changed(), "untouched Standard %d" % i)
		t.ok((loaded["message"] as String).contains("Standard"), "bad file %d is reported" % i)
		var kept: String = Store.path(_folder, 0) + ".bad-%d" % (i + 1)
		t.ok(FileAccess.file_exists(kept), "bad file %d is kept aside" % i)
		t.ok(not FileAccess.file_exists(Store.path(_folder, 0)), "and moved %d" % i)
	_write(JSON.stringify(good))
	t.equal((Store.load_profile(_folder, 0)["profile"] as Profile).preset, "arcade", "a good file loads")
