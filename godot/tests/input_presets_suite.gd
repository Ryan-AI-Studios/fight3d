# Every action, in every preset, from a controller and from each keyboard layout.
extends RefCounted

const Actions := preload("res://input/actions.gd")
const Bits := preload("res://input/bits.gd")
const Check := preload("res://tests/check.gd")
const Events := preload("res://tests/input_events.gd")
const Hub := preload("res://input/hub.gd")
const Presets := preload("res://input/presets.gd")
const Profile := preload("res://input/profile.gd")

const PAD: int = 0


func run(t: Check) -> void:
	_bits(t)
	_every_binding(t)
	_tables(t)


func _bits(t: Check) -> void:
	var values: Array = [Bits.UP, Bits.DOWN, Bits.LEFT, Bits.RIGHT, Bits.HORIZONTAL, Bits.VERTICAL,
			Bits.KICK, Bits.ENERGY, Bits.GUARD, Bits.THROW, Bits.ULTIMATE,
			Bits.JUMP]
	t.equal(values, [1, 2, 4, 8, 16, 32, 64, 128, 256, 512, 1024, 2048], "input word bits")


# layout name, device per player
func _cases() -> Array:
	return [["pad", [PAD, -2]], ["pad", [-2, 3]], ["kb_solo", [-1, -2]], ["kb_solo", [-2, -1]],
			["kb_shared", [-1, -1]]]


func _every_binding(t: Check) -> void:
	var folder: String = Events.clean_folder("presets")
	for preset: String in Presets.NAMES:
		for case: Array in _cases():
			var layout: String = case[0]
			var hub := Hub.new(folder)
			hub.router.devices.assign(case[1])
			for slot: int in 2:
				hub.profiles[slot].use_preset(preset)
			for slot: int in 2:
				var device: int = hub.router.devices[slot]
				if device != -2:
					t.equal(hub.router.layout_for(slot), layout, "layout of %s" % [case])
					_player(t, hub, slot, layout, maxi(device, 0), "%s %s P%d" % [preset, layout, slot + 1])


func _player(t: Check, hub: Hub, slot: int, layout: String, device: int, name: String) -> void:
	var profile: Profile = hub.profiles[slot]
	for action: String in Actions.REQUIRED:
		var list: Array = profile.layouts[layout][action]
		t.ok(not list.is_empty(), "%s %s is bound" % [name, action])
		for binding: Array in list:
			for id: String in binding:
				_feed(hub, id, true, device)
			var expected: Array[int] = [0, 0]
			expected[slot] = Actions.BIT[action]
			t.equal(hub.sample(), expected, "%s %s by %s" % [name, action, binding])
			for id: String in binding:
				_feed(hub, id, false, device)
			t.equal(hub.sample(), [0, 0] as Array[int], "%s %s released" % [name, action])
			if binding.size() == 2:
				for id: String in binding:
					_feed(hub, id, true, device)
					t.equal(hub.sample(), [0, 0] as Array[int], "%s half of %s does nothing" % [name, binding])
					_feed(hub, id, false, device)
					hub.sample()


func _feed(hub: Hub, id: String, pressed: bool, device: int) -> void:
	for event: InputEvent in Events.input(id, pressed, device):
		hub.handle(event)


# The presets match the agreed buttons: A0 B1 X2 Y3 LB9 RB10, triggers 4 and 5.
func _tables(t: Check) -> void:
	var expected: Dictionary = {
		"standard": [["btn:2"], ["btn:3"], ["btn:1"], ["btn:10"], ["trig:5"], ["trig:4"], ["btn:9"],
				["btn:0"]],
		"weapon": [["btn:2"], ["btn:3"], ["btn:1"], ["trig:5"], ["btn:0"], ["btn:10"], ["trig:4"],
				["btn:9"]],
		"classic3d": [["btn:2"], ["btn:3"], ["btn:0"], ["btn:1"], ["btn:10"], ["btn:9"], ["trig:5"],
				["trig:4"]],
		"arcade": [["btn:2"], ["btn:3"], ["btn:10"], ["btn:9"], ["btn:0"], ["btn:1"], ["trig:5"],
				["trig:4"]],
	}
	var order: Array = ["horizontal", "vertical", "kick", "energy", "guard", "throw", "ultimate", "jump"]
	for preset: String in expected:
		var layouts: Dictionary = Presets.build(preset, 0)
		for i: int in order.size():
			t.equal(layouts["pad"][order[i]], [expected[preset][i]], "%s %s button" % [preset, order[i]])
		for layout: String in ["kb_solo", "kb_shared"]:
			t.equal((layouts[layout]["ultimate"][0] as Array).size(), 1, preset + " ultimate keys")
		t.equal(layouts["kb_solo"]["jump"].back(), ["key:%d" % KEY_SPACE], preset + " Space jumps alone")
	# Two players on one keyboard never share a key.
	for preset: String in Presets.NAMES:
		var left: Array = _ids(Presets.build(preset, 0)["kb_shared"])
		var right: Array = _ids(Presets.build(preset, 1)["kb_shared"])
		t.ok(not left.any(func(id: String) -> bool: return right.has(id)), preset + " halves are apart")
		for slot: int in 2:
			for layout: String in Presets.LAYOUTS:
				var ids: Array = _ids(Presets.build(preset, slot)[layout])
				var seen: Dictionary = {}
				for id: String in ids:
					seen[id] = true
				t.equal(seen.size(), ids.size(), "%s %s P%d uses no input twice" % [preset, layout, slot + 1])


func _ids(layout: Dictionary) -> Array:
	var result: Array = []
	for list: Array in layout.values():
		for binding: Array in list:
			result.append_array(binding)
	return result
