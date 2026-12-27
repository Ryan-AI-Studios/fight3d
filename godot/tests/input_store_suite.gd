# Rebinding, conflicts, refusal, saving and damaged files.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Events := preload("res://tests/input_events.gd")
const Profile := preload("res://input/profile.gd")
const Store := preload("res://input/store.gd")

var _folder: String


func run(t: Check) -> void:
	_folder = Events.clean_folder("store")
	_rebinding(t)
	_saving(t)
	_damaged(t)
	_user_folder(t)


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


# The game saves straight into user://. Never touches a save already there.
func _user_folder(t: Check) -> void:
	var file_path: String = Store.path("user://", 1)
	if FileAccess.file_exists(file_path):
		return
	t.ok(Store.save_profile("user://", Profile.new(1)), "saves into user://")
	t.equal(Store.load_profile("user://", 1)["message"], "", "and loads")
	DirAccess.remove_absolute(file_path)


# Takes text, or raw bytes for what text cannot say.
func _write(content: Variant) -> void:
	var file: FileAccess = FileAccess.open(Store.path(_folder, 0), FileAccess.WRITE)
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
