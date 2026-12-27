# The playable scene and camera survive the states they are not built for.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Versus := preload("res://modes/versus.gd")
const FightCamera := preload("res://view/fight_camera.gd")


func run(t: Check) -> void:
	# As after a failed load: there is no view to show the debug drawing in.
	var scene := Versus.new()
	var key := InputEventKey.new()
	key.physical_keycode = KEY_F1
	key.pressed = true
	scene._unhandled_input(key)
	t.ok(scene.session == null, "F1 does nothing without a match")
	scene.free()
	var camera := FightCamera.new()
	for size: Vector2 in [Vector2.ZERO, Vector2(0, 720), Vector2(1280, 0)]:
		camera.place(Vector3.LEFT, Vector3.RIGHT, 0.0, size)
		t.equal(camera.position, Vector3.ZERO, "no window size, no move: %s" % size)
	camera.free()
