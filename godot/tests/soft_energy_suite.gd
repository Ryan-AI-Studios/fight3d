# Energy shapes have soft edges and no border: a stroke and the beam's lane thin
# to nothing at their sides, the lane stays inside the width that hits, and no
# beam, ball or flash draws a dark line round itself.
extends RefCounted

const Flat := preload("res://view/energy/flat.gd")

const SHADERS: Array[String] = ["beam", "orb", "flash"]


func run(t: RefCounted) -> void:
	var shape := Flat.new()
	shape.stroke(Vector3.LEFT, Vector3.RIGHT, 0.2, Vector3.BACK)
	var reach: float = 0.0
	var edge: float = 0.0
	for i: int in shape._points.size():
		reach = maxf(reach, absf(shape._points[i].y))
		if absf(shape._points[i].y) > 0.1:
			edge = maxf(edge, shape._amounts[i])
	t.ok(reach > 0.1 and edge == 0.0, "a stroke is gone at its sides")
	shape.flush()
	shape.lane(Vector3.ZERO, Vector3.RIGHT * 3.0, Vector3.BACK * 0.5, 0.09)
	var widest: float = 0.0
	var at_edge: float = 0.0
	for i: int in shape._points.size():
		widest = maxf(widest, absf(shape._points[i].z))
		if absf(shape._points[i].z) > 0.49:
			at_edge = maxf(at_edge, shape._amounts[i])
	t.ok(is_equal_approx(widest, 0.5) and at_edge == 0.0, "a lane ends soft at the width that hits")
	shape.free()
	for name: String in SHADERS:
		var code: String = (load("res://view/effects/shaders/%s.gdshader" % name) as Shader).code
		t.ok(not code.contains("vec3(0.00"), "%s draws no dark line" % name)
